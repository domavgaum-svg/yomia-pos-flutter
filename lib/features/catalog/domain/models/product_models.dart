import 'package:meta/meta.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';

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
    this.stockMilli = 0,
  });

  final Product product;
  final Unit unit;
  final Category? category;
  final List<ProductBarcode> barcodes;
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
