import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../models/cart.dart';
import '../models/cart_discount.dart';
import '../models/cart_line.dart';
import '../models/cart_totals.dart';

/// Pure domain service for calculating cart line totals, discounts,
/// price tier resolutions, and invoice totals.
class CartCalculator {
  const CartCalculator();

  /// Calculates aggregated totals for a given list of [lines] and an optional cart-level [discount].
  ///
  /// Enforces:
  /// - Line total = `max(0, roundDiv(qty * price, 1000) - line_discount)`
  /// - Subtotal = `sum(line.lineTotal)`
  /// - Invoice discount converted to piasters and clamped `<= subtotal`
  /// - Invoice total = `subtotal - discountAmount + tax` (tax is always 0 in v1)
  /// - Flags `isCashierDiscountCapped` when effective discount % exceeds [maxCashierDiscountPct].
  CartTotals computeTotals({
    required List<CartLine> lines,
    CartDiscount? discount,
    int maxCashierDiscountPct = 5,
  }) {
    var subtotalPiasters = 0;
    var totalMilli = 0;

    for (final line in lines) {
      subtotalPiasters += line.lineTotal.piasters;
      totalMilli += line.qty.milli;
    }

    final subtotal = Money(subtotalPiasters);
    final discountAmount = _calculateDiscountAmount(subtotal, discount);
    const taxAmount = Money.zero();

    final totalPiasters = subtotal.piasters - discountAmount.piasters;
    final total = Money(totalPiasters < 0 ? 0 : totalPiasters);

    final discountPercent = subtotal.isZero
        ? 0.0
        : (discountAmount.piasters / subtotal.piasters) * 100.0;

    final isCashierDiscountCapped = discountPercent > maxCashierDiscountPct;

    return CartTotals(
      subtotal: subtotal,
      discountAmount: discountAmount,
      taxAmount: taxAmount,
      total: total,
      itemCount: Qty(totalMilli),
      linesCount: lines.length,
      discountPercent: discountPercent,
      isCashierDiscountCapped: isCashierDiscountCapped,
    );
  }

  /// Calculates cart totals directly from a [Cart] object.
  CartTotals computeCart(Cart cart, {int maxCashierDiscountPct = 5}) {
    return computeTotals(
      lines: cart.lines,
      discount: cart.discount,
      maxCashierDiscountPct: maxCashierDiscountPct,
    );
  }

  /// Resolves effective unit sell price per rules §5:
  /// - Package: wholesale package price or derived package wholesale if wholesale tier; else package `sellPrice` if defined, else `roundDiv(basePrice * factorMilli, 1000)`
  /// - Base product: wholesale price if tier is wholesale and `wholesalePrice` set, else `sellPrice`.
  Money resolveUnitPrice({
    required Product product,
    ProductPackage? package,
    String defaultPriceTier = 'retail',
  }) {
    if (package != null) {
      if (defaultPriceTier == 'wholesale') {
        if (package.wholesalePrice != null) {
          return Money(package.wholesalePrice!);
        }
        if (product.wholesalePrice != null) {
          return Money(
            Money.roundDiv(product.wholesalePrice! * package.factorMilli, 1000),
          );
        }
      }
      if (package.sellPrice != null) {
        return Money(package.sellPrice!);
      }
      return Money(
        Money.roundDiv(product.sellPrice * package.factorMilli, 1000),
      );
    }

    if (defaultPriceTier == 'wholesale' && product.wholesalePrice != null) {
      return Money(product.wholesalePrice!);
    }

    return Money(product.sellPrice);
  }

  /// Resolves effective unit cost for a product or package snapshot.
  Money resolveUnitCost({
    required Product product,
    ProductPackage? package,
  }) {
    final baseCost = product.costPrice;
    if (package != null) {
      return Money(
        Money.roundDiv(baseCost * package.factorMilli, 1000),
      );
    }

    return Money(baseCost);
  }

  /// Helper to calculate the effective discount amount in piasters, capped at subtotal.
  Money _calculateDiscountAmount(Money subtotal, CartDiscount? discount) {
    if (discount == null || subtotal.isZero) {
      return const Money.zero();
    }

    if (discount.isAmount) {
      final amount = discount.amount!;
      if (amount >= subtotal) {
        return subtotal;
      }
      return amount;
    }

    if (discount.isPercent) {
      final pct = discount.percent!;
      if (pct <= 0) return const Money.zero();
      if (pct >= 100) return subtotal;

      // Half-up rounding calculation: subtotal * (pct * 1000) / 100,000
      final basisPoints = (pct * 1000).round();
      final piasters = Money.roundDiv(subtotal.piasters * basisPoints, 100000);
      if (piasters >= subtotal.piasters) {
        return subtotal;
      }
      return Money(piasters);
    }

    return const Money.zero();
  }
}
