import 'package:meta/meta.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';

/// Aggregated financial and volume totals calculated for a cart.
@immutable
class CartTotals {
  const CartTotals({
    required this.subtotal,
    required this.discountAmount,
    required this.taxAmount,
    required this.total,
    required this.itemCount,
    required this.linesCount,
    required this.discountPercent,
    required this.isCashierDiscountCapped,
  });

  /// Sum of all line totals before invoice-level discount.
  final Money subtotal;

  /// Effective invoice-level discount in piasters (clamped <= subtotal).
  final Money discountAmount;

  /// Tax amount (0 in v1 per business rules).
  final Money taxAmount;

  /// Final invoice total = max(0, subtotal - discountAmount + taxAmount).
  final Money total;

  /// Total units / quantity sum across all lines.
  final Qty itemCount;

  /// Number of distinct line items.
  final int linesCount;

  /// Effective discount percentage relative to subtotal (0.0 to 100.0).
  final double discountPercent;

  /// True if effective discount percentage exceeds the cashier allowance threshold.
  final bool isCashierDiscountCapped;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartTotals &&
          other.subtotal == subtotal &&
          other.discountAmount == discountAmount &&
          other.taxAmount == taxAmount &&
          other.total == total &&
          other.itemCount == itemCount &&
          other.linesCount == linesCount &&
          other.discountPercent == discountPercent &&
          other.isCashierDiscountCapped == isCashierDiscountCapped;

  @override
  int get hashCode => Object.hash(
        subtotal,
        discountAmount,
        taxAmount,
        total,
        itemCount,
        linesCount,
        discountPercent,
        isCashierDiscountCapped,
      );

  @override
  String toString() =>
      'CartTotals(subtotal: $subtotal, discount: $discountAmount, total: $total, items: ${itemCount.units})';
}
