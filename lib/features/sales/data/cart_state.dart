import 'package:meta/meta.dart';
import '../domain/models/cart.dart';
import '../domain/models/cart_line.dart';
import '../domain/models/cart_totals.dart';

@immutable
class CartState {
  const CartState({
    required this.cart,
    required this.totals,
    this.lastRemovedLine,
    this.unknownBarcode,
    this.priceTier = 'retail',
  });

  final Cart cart;
  final CartTotals totals;
  final CartLine? lastRemovedLine;
  final String? unknownBarcode;
  final String priceTier;

  bool get isEmpty => cart.isEmpty;
  bool get isNotEmpty => cart.isNotEmpty;

  CartState copyWith({
    Cart? cart,
    CartTotals? totals,
    CartLine? lastRemovedLine,
    bool clearLastRemovedLine = false,
    String? unknownBarcode,
    bool clearUnknownBarcode = false,
    String? priceTier,
  }) {
    return CartState(
      cart: cart ?? this.cart,
      totals: totals ?? this.totals,
      lastRemovedLine: clearLastRemovedLine ? null : (lastRemovedLine ?? this.lastRemovedLine),
      unknownBarcode: clearUnknownBarcode ? null : (unknownBarcode ?? this.unknownBarcode),
      priceTier: priceTier ?? this.priceTier,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartState &&
          other.cart == cart &&
          other.totals == totals &&
          other.lastRemovedLine == lastRemovedLine &&
          other.unknownBarcode == unknownBarcode &&
          other.priceTier == priceTier;

  @override
  int get hashCode => Object.hash(cart, totals, lastRemovedLine, unknownBarcode, priceTier);
}
