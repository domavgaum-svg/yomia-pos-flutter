import 'barcode_normalizer.dart';

/// EAN-13 and EAN-8 check digit calculations and validations according to GS1 specifications.
class EanChecksum {
  const EanChecksum._();

  /// Computes the check digit for a 12-digit string to form a valid EAN-13.
  ///
  /// Throws [ArgumentError] if [twelveDigits] does not contain exactly 12 numeric digits.
  static int computeEan13CheckDigit(String twelveDigits) {
    final cleaned = BarcodeNormalizer.normalize(twelveDigits);
    if (cleaned.length != 12 || !RegExp(r'^\d{12}$').hasMatch(cleaned)) {
      throw ArgumentError('Input must be exactly 12 numeric digits');
    }

    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final digit = cleaned.codeUnitAt(i) - 48; // '0' is ASCII 48
      // 1-indexed: odd positions (index 0, 2, 4...) weight 1; even positions (index 1, 3, 5...) weight 3
      sum += (i % 2 == 0) ? digit : digit * 3;
    }

    final remainder = sum % 10;
    return (10 - remainder) % 10;
  }

  /// Validates a 13-digit EAN-13 barcode checksum.
  ///
  /// Returns `true` if valid EAN-13, `false` otherwise.
  static bool validateEan13(String barcode) {
    final cleaned = BarcodeNormalizer.normalize(barcode);
    if (cleaned.length != 13 || !RegExp(r'^\d{13}$').hasMatch(cleaned)) {
      return false;
    }

    final expectedCheckDigit = computeEan13CheckDigit(cleaned.substring(0, 12));
    final actualCheckDigit = cleaned.codeUnitAt(12) - 48;
    return expectedCheckDigit == actualCheckDigit;
  }

  /// Computes the check digit for a 7-digit string to form a valid EAN-8.
  ///
  /// Throws [ArgumentError] if [sevenDigits] does not contain exactly 7 numeric digits.
  static int computeEan8CheckDigit(String sevenDigits) {
    final cleaned = BarcodeNormalizer.normalize(sevenDigits);
    if (cleaned.length != 7 || !RegExp(r'^\d{7}$').hasMatch(cleaned)) {
      throw ArgumentError('Input must be exactly 7 numeric digits');
    }

    var sum = 0;
    for (var i = 0; i < 7; i++) {
      final digit = cleaned.codeUnitAt(i) - 48;
      // 1-indexed: pos 1, 3, 5, 7 (index 0, 2, 4, 6) weight 3; pos 2, 4, 6 weight 1
      sum += (i % 2 == 0) ? digit * 3 : digit;
    }

    final remainder = sum % 10;
    return (10 - remainder) % 10;
  }

  /// Validates an 8-digit EAN-8 barcode checksum.
  static bool validateEan8(String barcode) {
    final cleaned = BarcodeNormalizer.normalize(barcode);
    if (cleaned.length != 8 || !RegExp(r'^\d{8}$').hasMatch(cleaned)) {
      return false;
    }

    final expectedCheckDigit = computeEan8CheckDigit(cleaned.substring(0, 7));
    final actualCheckDigit = cleaned.codeUnitAt(7) - 48;
    return expectedCheckDigit == actualCheckDigit;
  }
}
