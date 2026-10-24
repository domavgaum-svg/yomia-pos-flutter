import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';

/// Scope of a stock count per docs/03 §11:
/// - full: all active tracked products
/// - partial: counted items only
enum StockCountScope {
  full('full', 'جرد كلي شامل'),
  partial('partial', 'جرد جزئي');

  const StockCountScope(this.value, this.label);

  final String value;
  final String label;

  static StockCountScope fromValue(String value) {
    return StockCountScope.values.firstWhere(
      (e) => e.value == value,
      orElse: () => StockCountScope.partial,
    );
  }
}

/// Lifecycle status of a stock count.
enum StockCountStatus {
  draft('draft', 'مسودة قيد الجرد'),
  confirmed('confirmed', 'معتمد ومُرحل'),
  cancelled('cancelled', 'ملغي');

  const StockCountStatus(this.value, this.label);

  final String value;
  final String label;

  static StockCountStatus fromValue(String value) {
    return StockCountStatus.values.firstWhere(
      (e) => e.value == value,
      orElse: () => StockCountStatus.draft,
    );
  }

  Color get badgeColor {
    switch (this) {
      case StockCountStatus.draft:
        return BrandColors.brandAmber;
      case StockCountStatus.confirmed:
        return BrandColors.brandGreen;
      case StockCountStatus.cancelled:
        return BrandColors.error;
    }
  }
}

/// Policy for uncounted items when confirming a full stock count per docs/03 §11:
/// - keep: uncounted items are assumed unchanged (no movement).
/// - zero: uncounted items are adjusted to zero (counted as 0).
enum UncountedPolicy {
  keep('keep', 'اعتبارها كما هي بالمخزن (بدون تغيير)'),
  zero('zero', 'تصفير رصيدها (اعتبارها صفراً)');

  const UncountedPolicy(this.value, this.label);

  final String value;
  final String label;
}

/// Detailed counted item in a stock count.
class StockCountItemDetail {
  const StockCountItemDetail({
    required this.id,
    required this.countId,
    required this.productId,
    required this.productName,
    this.barcode,
    required this.unitName,
    required this.systemQtyMilli,
    required this.countedQtyMilli,
    required this.unitCost,
    required this.updatedAt,
  });

  final int id;
  final int countId;
  final int productId;
  final String productName;
  final String? barcode;
  final String unitName;
  final int systemQtyMilli;
  final int countedQtyMilli;
  final int unitCost; // piasters per base unit
  final DateTime updatedAt;

  int get diffMilli => countedQtyMilli - systemQtyMilli;

  Qty get systemQty => Qty(systemQtyMilli);
  Qty get countedQty => Qty(countedQtyMilli);
  Qty get diffQty => Qty(diffMilli);

  /// Difference value in piasters = (diffMilli * unitCost) / 1000
  Money get diffValue => Money((diffMilli * unitCost) ~/ 1000);

  bool get isShortage => diffMilli < 0;
  bool get isOverage => diffMilli > 0;
  bool get isMatched => diffMilli == 0;
}

/// Information about an uncounted tracked product for full counts.
class UncountedProductItem {
  const UncountedProductItem({
    required this.productId,
    required this.productName,
    this.barcode,
    required this.unitName,
    required this.currentStockMilli,
    required this.unitCost,
  });

  final int productId;
  final String productName;
  final String? barcode;
  final String unitName;
  final int currentStockMilli;
  final int unitCost; // piasters

  Qty get currentStock => Qty(currentStockMilli);
  Money get valuationCost => Money((currentStockMilli * unitCost) ~/ 1000);
}

/// Review data aggregated for the review screen (S11).
class StockCountReviewData {
  const StockCountReviewData({
    required this.count,
    required this.startedByName,
    this.confirmedByName,
    required this.countedItems,
    required this.uncountedProducts,
  });

  final StockCount count;
  final String startedByName;
  final String? confirmedByName;
  final List<StockCountItemDetail> countedItems;
  final List<UncountedProductItem> uncountedProducts;

  StockCountScope get scope => StockCountScope.fromValue(count.scope);
  StockCountStatus get status => StockCountStatus.fromValue(count.status);

  List<StockCountItemDetail> get shortages =>
      countedItems.where((i) => i.isShortage).toList();
  List<StockCountItemDetail> get overages =>
      countedItems.where((i) => i.isOverage).toList();
  List<StockCountItemDetail> get matched =>
      countedItems.where((i) => i.isMatched).toList();

  Money get totalShortageValue {
    int sum = 0;
    for (final item in shortages) {
      sum += item.diffValue.piasters.abs();
    }
    return Money(sum);
  }

  Money get totalOverageValue {
    int sum = 0;
    for (final item in overages) {
      sum += item.diffValue.piasters;
    }
    return Money(sum);
  }

  Money get netDiffValue => Money(totalOverageValue.piasters - totalShortageValue.piasters);
}

/// High-level summary of a stock count for the history list.
class StockCountSummary {
  const StockCountSummary({
    required this.count,
    required this.startedByName,
    this.confirmedByName,
    required this.totalItemsCount,
    required this.shortagesCount,
    required this.overagesCount,
    required this.totalShortageValue,
    required this.totalOverageValue,
  });

  final StockCount count;
  final String startedByName;
  final String? confirmedByName;
  final int totalItemsCount;
  final int shortagesCount;
  final int overagesCount;
  final Money totalShortageValue;
  final Money totalOverageValue;

  StockCountScope get scope => StockCountScope.fromValue(count.scope);
  StockCountStatus get status => StockCountStatus.fromValue(count.status);
}
