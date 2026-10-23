class ArabicNormalizer {
  ArabicNormalizer._();

  static const _arabicIndicDigits = '٠١٢٣٤٥٦٧٨٩';
  static const _westernDigits = '0123456789';

  /// Converts Arabic-Indic digits (٠-٩) and Persian digits to Western digits (0-9).
  static String normalizeDigits(String input) {
    var result = input;
    for (var i = 0; i < 10; i++) {
      result = result.replaceAll(_arabicIndicDigits[i], _westernDigits[i]);
      // Persian digits (۰-۹)
      result = result.replaceAll(String.fromCharCode(0x06F0 + i), _westernDigits[i]);
    }
    return result;
  }

  /// Normalizes numeric input by converting digits, replacing Arabic decimal comma `٫` with `.`,
  /// and removing thousands separators (`,`, `٬`, space).
  static String normalizeNumberString(String input) {
    var text = normalizeDigits(input.trim());
    // Remove thousands separators and whitespace
    text = text.replaceAll(',', '').replaceAll('٬', '').replaceAll(' ', '');
    // Normalize decimal separator: Arabic comma '٫' or comma ',' -> '.'
    text = text.replaceAll('٫', '.');
    return text;
  }
}
