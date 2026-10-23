import '../../../../core/db/app_database.dart';
import 'product_models.dart';

/// Sealed hierarchy representing the result of a barcode lookup.
sealed class BarcodeLookupResult {
  const BarcodeLookupResult({
    required this.rawBarcode,
    required this.normalizedBarcode,
  });

  /// The original raw input string.
  final String rawBarcode;

  /// The normalized string (cleaned, trimmed, western digits, leading zeros intact).
  final String normalizedBarcode;

  /// Whether a matching item was found.
  bool get isFound => this is BarcodeFoundProduct || this is BarcodeFoundPackage;

  /// Whether no matching item was found.
  bool get isNotFound => this is BarcodeNotFound;

  /// The resolved [ProductWithDetails], if found.
  ProductWithDetails? get productOrNull => switch (this) {
        BarcodeFoundProduct(:final product) => product,
        BarcodeFoundPackage(:final product) => product,
        BarcodeNotFound() => null,
      };

  /// The matched [ProductPackage], if a package barcode was scanned.
  ProductPackage? get packageOrNull => switch (this) {
        BarcodeFoundPackage(:final package) => package,
        _ => null,
      };
}

/// A product's individual barcode was matched.
final class BarcodeFoundProduct extends BarcodeLookupResult {
  const BarcodeFoundProduct({
    required super.rawBarcode,
    required super.normalizedBarcode,
    required this.product,
    required this.matchedBarcode,
  });

  final ProductWithDetails product;
  final String matchedBarcode;

  @override
  String toString() => 'BarcodeFoundProduct(${product.product.name}, barcode: $matchedBarcode)';
}

/// A product package's carton/wholesale barcode was matched.
final class BarcodeFoundPackage extends BarcodeLookupResult {
  const BarcodeFoundPackage({
    required super.rawBarcode,
    required super.normalizedBarcode,
    required this.package,
    required this.product,
    required this.matchedBarcode,
  });

  final ProductPackage package;
  final ProductWithDetails product;
  final String matchedBarcode;

  @override
  String toString() =>
      'BarcodeFoundPackage(${package.name} for ${product.product.name}, factor: ${package.factorMilli})';
}

/// No product or package matched the barcode.
final class BarcodeNotFound extends BarcodeLookupResult {
  const BarcodeNotFound({
    required super.rawBarcode,
    required super.normalizedBarcode,
  });

  @override
  String toString() => 'BarcodeNotFound($normalizedBarcode)';
}
