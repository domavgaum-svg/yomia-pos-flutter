import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/quantity/qty.dart';

/// Stock movement type enum mapping to docs/02 stock_movements.type constraints.
enum StockMovementType {
  opening('opening', 'رصيد افتتاحي'),
  purchase('purchase', 'استلام بضاعة / شراء'),
  sale('sale', 'بيع'),
  saleReturn('sale_return', 'مرتجع بيع'),
  purchaseReturn('purchase_return', 'مرتجع مورد'),
  countAdjustment('count_adjustment', 'تسوية جرد'),
  damage('damage', 'تالف / هالك'),
  manualAdjustment('manual_adjustment', 'تسوية يدوية'),
  voidReversal('void_reversal', 'إلغاء فاتورة');

  const StockMovementType(this.value, this.arabicName);

  final String value;
  final String arabicName;

  static StockMovementType fromValue(String value) {
    return StockMovementType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => StockMovementType.manualAdjustment,
    );
  }

  Color get badgeColor {
    switch (this) {
      case StockMovementType.opening:
        return BrandColors.info;
      case StockMovementType.purchase:
      case StockMovementType.saleReturn:
      case StockMovementType.voidReversal:
        return BrandColors.brandGreen;
      case StockMovementType.sale:
        return BrandColors.info;
      case StockMovementType.damage:
        return BrandColors.error;
      case StockMovementType.manualAdjustment:
      case StockMovementType.countAdjustment:
        return BrandColors.brandAmber;
      case StockMovementType.purchaseReturn:
        return BrandColors.warning;
    }
  }

  IconData get icon {
    switch (this) {
      case StockMovementType.opening:
        return Icons.start;
      case StockMovementType.purchase:
        return Icons.add_business;
      case StockMovementType.sale:
        return Icons.shopping_cart_outlined;
      case StockMovementType.saleReturn:
        return Icons.keyboard_return;
      case StockMovementType.purchaseReturn:
        return Icons.assignment_return;
      case StockMovementType.countAdjustment:
        return Icons.inventory_2_outlined;
      case StockMovementType.damage:
        return Icons.delete_outline;
      case StockMovementType.manualAdjustment:
        return Icons.tune;
      case StockMovementType.voidReversal:
        return Icons.undo;
    }
  }
}

/// Detailed movement record for display in stock movement history.
class StockMovementWithDetails {
  const StockMovementWithDetails({
    required this.movement,
    required this.userName,
    required this.unitName,
    this.productName,
    this.runningBalanceMilli,
  });

  final StockMovement movement;
  final String userName;
  final String unitName;
  final String? productName;
  final int? runningBalanceMilli;

  StockMovementType get type => StockMovementType.fromValue(movement.type);
  Qty get qty => Qty(movement.qtyMilli);
  bool get isPositive => movement.qtyMilli > 0;

  StockMovementWithDetails copyWith({
    StockMovement? movement,
    String? userName,
    String? unitName,
    String? productName,
    int? runningBalanceMilli,
  }) {
    return StockMovementWithDetails(
      movement: movement ?? this.movement,
      userName: userName ?? this.userName,
      unitName: unitName ?? this.unitName,
      productName: productName ?? this.productName,
      runningBalanceMilli: runningBalanceMilli ?? this.runningBalanceMilli,
    );
  }
}

/// Category stock valuation breakdown for Screen S9 and inventory analysis.
class CategoryStockValuation {
  const CategoryStockValuation({
    required this.categoryId,
    required this.categoryName,
    required this.productsCount,
    required this.totalStockMilli,
    required this.totalValuationPiasters,
  });

  final int? categoryId;
  final String categoryName;
  final int productsCount;
  final int totalStockMilli;
  final int totalValuationPiasters;
}

/// High-level inventory KPI summary for Screen S9.
class StockOverviewSummary {
  const StockOverviewSummary({
    required this.totalValuationPiasters,
    required this.totalTrackedProducts,
    required this.lowStockCount,
    required this.negativeStockCount,
    required this.productsWithoutCostCount,
  });

  final int totalValuationPiasters;
  final int totalTrackedProducts;
  final int lowStockCount;
  final int negativeStockCount;
  final int productsWithoutCostCount;
}

/// Detailed product item in inventory view.
class StockItemDetail {
  const StockItemDetail({
    required this.product,
    required this.unit,
    required this.category,
    required this.stockMilli,
    this.barcode,
  });

  final Product product;
  final Unit unit;
  final Category? category;
  final int stockMilli;
  final String? barcode;

  bool get isTracked => product.trackStock;
  bool get isNegativeStock => stockMilli < 0;
  bool get isLowStock =>
      isTracked &&
      stockMilli >= 0 &&
      product.minStockMilli > 0 &&
      stockMilli <= product.minStockMilli;

  /// Valuation in piasters = (stockMilli * costPrice) / 1000.
  int get valuationPiasters {
    if (stockMilli <= 0 || product.costPrice == 0) return 0;
    return (stockMilli * product.costPrice) ~/ 1000;
  }
}

/// Filter for stock overview screen.
enum StockOverviewFilter {
  all('الكل'),
  lowStock('نواقص المخزن'),
  negativeStock('رصيد بالسالب'),
  inStock('متوفر بالمخزن');

  const StockOverviewFilter(this.label);
  final String label;
}
