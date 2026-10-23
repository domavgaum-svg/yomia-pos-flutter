import '../../data/product_repository.dart';
import '../models/barcode_models.dart';
import 'barcode_normalizer.dart';

/// Domain service responsible for resolving scanned or entered barcodes
/// against products and product packages.
class BarcodeService {
  const BarcodeService({
    required ProductRepository productRepository,
  }) : _productRepo = productRepository;

  final ProductRepository _productRepo;

  /// Looks up a barcode across product barcodes and packages.
  ///
  /// Normalizes the barcode (converting Arabic digits to Western, stripping control
  /// characters, and preserving leading zeros) before performing the search.
  Future<BarcodeLookupResult> lookup(String rawBarcode) async {
    final normalized = BarcodeNormalizer.normalize(rawBarcode);

    if (normalized.isEmpty) {
      return BarcodeNotFound(
        rawBarcode: rawBarcode,
        normalizedBarcode: '',
      );
    }

    final match = await _productRepo.lookupBarcode(normalized);
    if (match == null) {
      return BarcodeNotFound(
        rawBarcode: rawBarcode,
        normalizedBarcode: normalized,
      );
    }

    if (match.package != null) {
      return BarcodeFoundPackage(
        rawBarcode: rawBarcode,
        normalizedBarcode: normalized,
        package: match.package!,
        product: match.product,
        matchedBarcode: match.matchedBarcode,
      );
    }

    return BarcodeFoundProduct(
      rawBarcode: rawBarcode,
      normalizedBarcode: normalized,
      product: match.product,
      matchedBarcode: match.matchedBarcode,
    );
  }
}
