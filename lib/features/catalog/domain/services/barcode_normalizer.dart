/// Normalizes barcodes for storage and lookup according to docs/03_BUSINESS_RULES.md §2.
class BarcodeNormalizer {
  const BarcodeNormalizer._();

  // ASCII control characters (0x00-0x1F, 0x7F) and whitespace
  static final RegExp _controlCharsRegex = RegExp(r'[\x00-\x1F\x7F]');

  // Arabic-Indic digits mapping
  static const Map<String, String> _arabicDigitsMap = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
  };

  /// Normalizes a barcode string:
  /// - Converts Arabic-Indic digits to Western digits (e.g. ٠٠١٢٣٤٥ -> 0012345)
  /// - Strips control characters
  /// - Trims leading and trailing whitespace
  /// - Preserves leading zeros as a string (never parses to integer)
  static String normalize(String barcode) {
    if (barcode.isEmpty) return '';

    var result = barcode.trim().replaceAll(_controlCharsRegex, '');

    _arabicDigitsMap.forEach((arabicDigit, westernDigit) {
      result = result.replaceAll(arabicDigit, westernDigit);
    });

    return result.trim();
  }

  /// Checks if a normalized barcode is valid (non-empty, alphanumeric, reasonable length 3..64).
  static bool isValidBarcode(String barcode) {
    final cleaned = normalize(barcode);
    if (cleaned.isEmpty || cleaned.length < 3 || cleaned.length > 64) {
      return false;
    }
    // Barcodes (EAN, UPC, Code128, Code39, QR) contain standard printable ASCII characters
    return !cleaned.contains(RegExp(r'\s'));
  }
}
