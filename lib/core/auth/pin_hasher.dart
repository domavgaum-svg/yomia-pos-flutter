import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

class PinHasher {
  PinHasher({
    this.iterations = 10000,
    this.bits = 256,
  });

  final int iterations;
  final int bits;

  late final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: bits,
  );

  /// Generates cryptographically secure random salt of [length] bytes.
  Uint8List generateSalt({int length = 16}) {
    final rnd = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => rnd.nextInt(256)),
    );
  }

  /// Derives a key using PBKDF2-HMAC-SHA256 from [pin] and [salt].
  Future<Uint8List> hashPin(String pin, Uint8List salt) async {
    final secretKey = SecretKey(utf8.encode(pin));
    final derivedKey = await _pbkdf2.deriveKey(
      secretKey: secretKey,
      nonce: salt,
    );
    final bytes = await derivedKey.extractBytes();
    return Uint8List.fromList(bytes);
  }

  /// Verifies [pin] against [salt] and [expectedHash] in constant time.
  Future<bool> verifyPin(
    String pin,
    Uint8List salt,
    Uint8List expectedHash,
  ) async {
    final hash = await hashPin(pin, salt);
    if (hash.length != expectedHash.length) return false;
    var result = 0;
    for (var i = 0; i < hash.length; i++) {
      result |= hash[i] ^ expectedHash[i];
    }
    return result == 0;
  }

  /// Generates a human-friendly recovery code: e.g. 'KSHR-7482-9134'
  String generateRecoveryCode() {
    final rnd = Random.secure();
    final p1 = (1000 + rnd.nextInt(9000)).toString();
    final p2 = (1000 + rnd.nextInt(9000)).toString();
    return 'KSHR-$p1-$p2';
  }

  /// Checks if a PIN is trivial (e.g. 0000, 1111, 1234, 4321).
  static bool isTrivialPin(String pin) {
    if (pin.length < 4 || pin.length > 6) return true;
    if (!RegExp(r'^\d+$').hasMatch(pin)) return true;
    // All identical digits
    if (pin.split('').every((c) => c == pin[0])) return true;
    // Sequential ascending
    const asc = '0123456789';
    if (asc.contains(pin)) return true;
    // Sequential descending
    const desc = '9876543210';
    if (desc.contains(pin)) return true;
    return false;
  }
}
