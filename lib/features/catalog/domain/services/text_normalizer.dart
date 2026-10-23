/// Normalizes Arabic and Latin text for search indexing and queries
/// according to docs/03_BUSINESS_RULES.md §2.
class TextNormalizer {
  const TextNormalizer._();

  // Arabic diacritics (Tashkeel) and Tatweel/Kashida regex
  static final RegExp _tashkeelRegex = RegExp(r'[\u064B-\u0655\u0670]');
  static final RegExp _tatweelRegex = RegExp(r'\u0640');
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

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

  /// Normalizes [input] for search indexing and querying.
  ///
  /// - Converts to lowercase (for Latin text)
  /// - Converts Arabic-Indic digits (٠-٩) to Western (0-9)
  /// - Removes Tashkeel (diacritics: Fatha, Damma, Kasra, Shadda, Sukun, Tanween)
  /// - Removes Tatweel (Kashida)
  /// - Unifies Alef variants: أ, إ, آ, ٱ -> ا
  /// - Unifies ى -> ي
  /// - Unifies ة -> ه
  /// - Unifies ؤ -> و
  /// - Unifies ئ -> ي
  /// - Collapses multiple whitespaces and trims
  static String normalize(String input) {
    if (input.isEmpty) return '';

    // 1. Lowercase Latin characters
    var result = input.toLowerCase();

    // 2. Convert Arabic-Indic digits to Western digits
    _arabicDigitsMap.forEach((arabicDigit, westernDigit) {
      result = result.replaceAll(arabicDigit, westernDigit);
    });

    // 3. Remove Tashkeel (diacritics) and Tatweel
    result = result.replaceAll(_tashkeelRegex, '');
    result = result.replaceAll(_tatweelRegex, '');

    // 4. Unify Arabic letter variants
    final buffer = StringBuffer();
    for (var i = 0; i < result.length; i++) {
      final char = result[i];
      switch (char) {
        case 'أ':
        case 'إ':
        case 'آ':
        case 'ٱ':
          buffer.write('ا');
          break;
        case 'ى':
          buffer.write('ي');
          break;
        case 'ة':
          buffer.write('ه');
          break;
        case 'ؤ':
          buffer.write('و');
          break;
        case 'ئ':
          buffer.write('ي');
          break;
        default:
          buffer.write(char);
      }
    }

    result = buffer.toString();

    // 5. Collapse inner whitespace and trim
    return result.replaceAll(_multiSpaceRegex, ' ').trim();
  }

  /// Splits [input] into normalized search tokens.
  static List<String> tokenize(String input) {
    final normalized = normalize(input);
    if (normalized.isEmpty) return const [];
    return normalized.split(' ').where((token) => token.isNotEmpty).toList();
  }

  /// Returns true if every token in [query] is a substring of [sourceText].
  static bool matches(String sourceText, String query) {
    final queryTokens = tokenize(query);
    if (queryTokens.isEmpty) return true;

    final normalizedSource = normalize(sourceText);
    for (final token in queryTokens) {
      if (!normalizedSource.contains(token)) {
        return false;
      }
    }
    return true;
  }
}
