import 'dart:math';

import 'ean_checksum.dart';

/// Generates internal EAN-13 barcodes for products without existing vendor barcodes
/// according to docs/03_BUSINESS_RULES.md §2 (prefix '2' + 11 digits + EAN-13 check digit).
class InternalBarcodeGenerator {
  const InternalBarcodeGenerator([this._random]);

  final Random? _random;

  static const String prefix = '2';

  /// Generates a random internal 13-digit EAN-13 barcode starting with '2'.
  String generate() {
    final rand = _random ?? Random();
    // 11 digits after prefix '2':
    // Use timestamp modulo (last 8 digits) + 3 random digits to ensure collision resistance
    final nowMillis = DateTime.now().millisecondsSinceEpoch % 100000000;
    final randSuffix = rand.nextInt(1000);
    final elevenDigits = '${nowMillis.toString().padLeft(8, '0')}${randSuffix.toString().padLeft(3, '0')}';

    return fromBody(elevenDigits);
  }

  /// Generates an internal barcode given a specific 11-digit sequence/identifier.
  ///
  /// The [elevenDigits] will be padded or truncated to 11 digits, prefixed with '2',
  /// and appended with the calculated EAN-13 check digit.
  static String fromBody(String elevenDigits) {
    final cleanDigits = elevenDigits.replaceAll(RegExp(r'\D'), '');
    final padded = cleanDigits.padLeft(11, '0');
    final formatted11 = padded.length > 11 ? padded.substring(padded.length - 11) : padded;

    final first12 = '$prefix$formatted11';
    final checkDigit = EanChecksum.computeEan13CheckDigit(first12);
    return '$first12$checkDigit';
  }

  /// Generates a deterministic internal barcode from an integer sequence number.
  static String fromSequence(int sequenceNumber) {
    if (sequenceNumber < 0) {
      throw ArgumentError('Sequence number must be non-negative');
    }
    final elevenDigits = sequenceNumber.toString().padLeft(11, '0');
    return fromBody(elevenDigits);
  }

  /// Checks if [barcode] is an internal barcode (13 digits, starts with '2', valid EAN-13).
  static bool isInternalBarcode(String barcode) {
    if (barcode.length != 13 || !barcode.startsWith(prefix)) {
      return false;
    }
    return EanChecksum.validateEan13(barcode);
  }
}
