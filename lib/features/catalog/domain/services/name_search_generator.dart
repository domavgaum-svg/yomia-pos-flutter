import 'text_normalizer.dart';

/// Helper for generating the indexed `name_search` column value for products
/// and entities from their display name.
abstract final class NameSearchGenerator {
  /// Generates the search-normalized representation of [name].
  static String generate(String name) {
    return TextNormalizer.normalize(name);
  }
}
