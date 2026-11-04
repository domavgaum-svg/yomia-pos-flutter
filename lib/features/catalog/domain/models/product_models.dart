import 'package:meta/meta.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';

enum StockFilter {
  all,
  lowStock,
  negativeStock,
  inactive,
}

@immutable
class ProductFilter {
  const ProductFilter({
    this.query,
    this.categoryId,
    this.stockFilter = StockFilter.all,
    this.limit = 50,
    this.offset = 0,
  });

  final String? query;
  final int? categoryId;
  final StockFilter stockFilter;
  final int limit;
  final int offset;

  ProductFilter copyWith({
    String? query,
    int? categoryId,
    bool clearCategory = false,
    StockFilter? stockFilter,
    int? limit,
    int? offset,
  }) {
    return ProductFilter(
      query: query ?? this.query,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      stockFilter: stockFilter ?? this.stockFilter,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProductFilter &&
          runtimeType == other.runtimeType &&
          query == other.query &&
          categoryId == other.categoryId &&
          stockFilter == other.stockFilter &&
          limit == other.limit &&
          offset == other.offset;

  @override
  int get hashCode => Object.hash(query, categoryId, stockFilter, limit, offset);
}

@immutable
class ProductWithDetails {
  const ProductWithDetails({
    required this.product,
    required this.unit,
    this.category,
    this.barcodes = const [],
    this.packages = const [],
    this.stockMilli = 0,
  });

  final Product product;
  final Unit unit;
  final Category? category;
  final List<ProductBarcode> barcodes;
  final List<ProductPackage> packages;
  final int stockMilli;

  int get id => product.id;
  String get uuid => product.uuid;
  String get name => product.name;
  String get nameSearch => product.nameSearch;
  int? get categoryId => product.categoryId;
  int get unitId => product.unitId;
  int get costPrice => product.costPrice;
  int get sellPrice => product.sellPrice;
  int? get wholesalePrice => product.wholesalePrice;
  int get minStockMilli => product.minStockMilli;
  bool get trackStock => product.trackStock;
  String? get notes => product.notes;
  bool get isActive => product.isActive;
  DateTime get createdAt => product.createdAt;
  DateTime get updatedAt => product.updatedAt;

  ProductBarcode? get primaryBarcode =>
      barcodes.where((b) => b.isPrimary).firstOrNull ?? barcodes.firstOrNull;

  String? get primaryBarcodeString => primaryBarcode?.barcode;

  List<ProductPackage> get activePackages =>
      packages.where((p) => p.isActive).toList();

  bool get isLowStock =>
      trackStock && minStockMilli > 0 && stockMilli <= minStockMilli && stockMilli >= 0;
  bool get isNegativeStock => trackStock && stockMilli < 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProductWithDetails &&
          runtimeType == other.runtimeType &&
          product == other.product &&
          unit == other.unit &&
          category == other.category &&
          stockMilli == other.stockMilli;

  @override
  int get hashCode => Object.hash(product, unit, category, stockMilli);
}

@immutable
class ProductPackageInput {
  const ProductPackageInput({
    this.id,
    required this.name,
    required this.factorMilli,
    this.sellPrice,
    this.wholesalePrice,
    this.barcode,
    this.isActive = true,
  }) : assert(factorMilli > 0, 'Package factor must be positive');

  final int? id;
  final String name;
  final int factorMilli; // e.g. 12000 for carton of 12
  final int? sellPrice; // null = derive from base product sellPrice
  final int? wholesalePrice; // null = derive from base product wholesalePrice
  final String? barcode;
  final bool isActive;

  ProductPackageInput copyWith({
    int? id,
    String? name,
    int? factorMilli,
    int? sellPrice,
    bool clearSellPrice = false,
    int? wholesalePrice,
    bool clearWholesalePrice = false,
    String? barcode,
    bool clearBarcode = false,
    bool? isActive,
  }) {
    return ProductPackageInput(
      id: id ?? this.id,
      name: name ?? this.name,
      factorMilli: factorMilli ?? this.factorMilli,
      sellPrice: clearSellPrice ? null : (sellPrice ?? this.sellPrice),
      wholesalePrice:
          clearWholesalePrice ? null : (wholesalePrice ?? this.wholesalePrice),
      barcode: clearBarcode ? null : (barcode ?? this.barcode),
      isActive: isActive ?? this.isActive,
    );
  }
}

extension ProductPackageX on ProductPackage {
  /// Resolves effective package sell price: explicit price if set, else base sell price * factor (half-up).
  int getEffectiveSellPrice(int baseSellPrice) {
    if (sellPrice != null) return sellPrice!;
    return Money.roundDiv(baseSellPrice * factorMilli, 1000);
  }

  /// Resolves effective package wholesale price: explicit price if set, else derived from base wholesale or sell price.
  int getEffectiveWholesalePrice(int? baseWholesalePrice, int baseSellPrice) {
    if (wholesalePrice != null) return wholesalePrice!;
    if (baseWholesalePrice != null && baseWholesalePrice > 0) {
      return Money.roundDiv(baseWholesalePrice * factorMilli, 1000);
    }
    return getEffectiveSellPrice(baseSellPrice);
  }

  /// Resolves effective package cost price: base cost price * factor (half-up).
  int getEffectiveCostPrice(int baseCostPrice) {
    return Money.roundDiv(baseCostPrice * factorMilli, 1000);
  }

  /// Converts quantity in packages to base unit milli-quantity.
  int toBaseQtyMilli(int packageQtyMilli) {
    return Money.roundDiv(packageQtyMilli * factorMilli, 1000);
  }
}

@immutable
class ProductInput {
  const ProductInput({
    required this.name,
    required this.unitId,
    required this.sellPrice,
    this.categoryId,
    this.costPrice = 0,
    this.wholesalePrice,
    this.minStockMilli = 0,
    this.trackStock = true,
    this.notes,
    this.isActive = true,
    this.barcodes = const [],
    this.primaryBarcode,
    this.openingStockMilli,
    this.packages = const [],
  });

  final String name;
  final int unitId;
  final int sellPrice;
  final int? categoryId;
  final int costPrice;
  final int? wholesalePrice;
  final int minStockMilli;
  final bool trackStock;
  final String? notes;
  final bool isActive;
  final List<String> barcodes;
  final String? primaryBarcode;
  final int? openingStockMilli;
  final List<ProductPackageInput> packages;
}

@immutable
class QuickProductInput {
  const QuickProductInput({
    required this.name,
    required this.sellPrice,
    this.barcode,
    this.costPrice = 0,
    this.openingStockMilli,
    this.categoryId,
    this.unitId,
    this.trackStock = true,
  });

  final String name;
  final int sellPrice;
  final String? barcode;
  final int costPrice;
  final int? openingStockMilli;
  final int? categoryId;
  final int? unitId;
  final bool trackStock;
}

class DuplicateBarcodeException extends AppException {
  const DuplicateBarcodeException({
    required this.barcode,
    required this.owningProductName,
  }) : super(
          key: 'duplicate_barcode',
          message: 'الباركود مسجل بالفعل للمنتج: $owningProductName',
          details: null,
        );

  final String barcode;
  final String owningProductName;
}
