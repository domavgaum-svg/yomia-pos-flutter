import 'package:meta/meta.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';

/// Represents a single line item within a cart or invoice draft.
@immutable
class CartLine {
  const CartLine({
    required this.id,
    required this.productId,
    required this.productName,
    this.barcode,
    required this.unitName,
    required this.unitPrice,
    this.unitCost = const Money.zero(),
    required this.qty,
    this.packageId,
    this.packageFactorMilli = 1000,
    this.lineDiscount = const Money.zero(),
    this.note,
  })  : assert(productId > 0, 'Product ID must be greater than zero'),
        assert(packageFactorMilli > 0, 'Package factor must be greater than zero');

  /// Client-side unique identifier for this line (e.g. UUID).
  final String id;

  /// Product reference ID.
  final int productId;

  /// Product name snapshot.
  final String productName;

  /// Barcode snapshot (if any).
  final String? barcode;

  /// Display unit name snapshot (package name or base unit name).
  final String unitName;

  /// Price per sold unit.
  final Money unitPrice;

  /// Cost per sold unit (snapshot for profit & reports).
  final Money unitCost;

  /// Quantity in the sold unit.
  final Qty qty;

  /// Optional package ID (null for base unit).
  final int? packageId;

  /// Factor to convert sold unit to base units (1000 = 1.0 base unit).
  final int packageFactorMilli;

  /// Specific discount amount applied to this line in piasters.
  final Money lineDiscount;

  /// Optional line-level note.
  final String? note;

  /// Quantity converted to base units (milli-units).
  Qty get baseQty {
    final baseMilli = Money.roundDiv(qty.milli * packageFactorMilli, 1000);
    return Qty(baseMilli);
  }

  /// Total before line discount = roundDiv(qty.milli * unitPrice.piasters, 1000)
  Money get rawTotal => unitPrice.mulQty(qty);

  /// Total after line discount = max(0, rawTotal - lineDiscount)
  Money get lineTotal {
    final total = rawTotal - lineDiscount;
    return total < const Money.zero() ? const Money.zero() : total;
  }

  CartLine copyWith({
    String? id,
    int? productId,
    String? productName,
    String? barcode,
    String? unitName,
    Money? unitPrice,
    Money? unitCost,
    Qty? qty,
    int? packageId,
    bool clearPackage = false,
    int? packageFactorMilli,
    Money? lineDiscount,
    String? note,
  }) {
    return CartLine(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      barcode: barcode ?? this.barcode,
      unitName: unitName ?? this.unitName,
      unitPrice: unitPrice ?? this.unitPrice,
      unitCost: unitCost ?? this.unitCost,
      qty: qty ?? this.qty,
      packageId: clearPackage ? null : (packageId ?? this.packageId),
      packageFactorMilli: packageFactorMilli ?? this.packageFactorMilli,
      lineDiscount: lineDiscount ?? this.lineDiscount,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'product_id': productId,
        'product_name': productName,
        if (barcode != null) 'barcode': barcode,
        'unit_name': unitName,
        'unit_price_piasters': unitPrice.piasters,
        'unit_cost_piasters': unitCost.piasters,
        'qty_milli': qty.milli,
        if (packageId != null) 'package_id': packageId,
        'package_factor_milli': packageFactorMilli,
        'line_discount_piasters': lineDiscount.piasters,
        if (note != null) 'note': note,
      };

  factory CartLine.fromJson(Map<String, dynamic> json) {
    return CartLine(
      id: json['id'] as String,
      productId: json['product_id'] as int,
      productName: json['product_name'] as String,
      barcode: json['barcode'] as String?,
      unitName: json['unit_name'] as String,
      unitPrice: Money(json['unit_price_piasters'] as int),
      unitCost: Money((json['unit_cost_piasters'] as int?) ?? 0),
      qty: Qty(json['qty_milli'] as int),
      packageId: json['package_id'] as int?,
      packageFactorMilli: (json['package_factor_milli'] as int?) ?? 1000,
      lineDiscount: Money((json['line_discount_piasters'] as int?) ?? 0),
      note: json['note'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartLine &&
          other.id == id &&
          other.productId == productId &&
          other.productName == productName &&
          other.barcode == barcode &&
          other.unitName == unitName &&
          other.unitPrice == unitPrice &&
          other.unitCost == unitCost &&
          other.qty == qty &&
          other.packageId == packageId &&
          other.packageFactorMilli == packageFactorMilli &&
          other.lineDiscount == lineDiscount &&
          other.note == note;

  @override
  int get hashCode => Object.hash(
        id,
        productId,
        productName,
        barcode,
        unitName,
        unitPrice,
        unitCost,
        qty,
        packageId,
        packageFactorMilli,
        lineDiscount,
        note,
      );

  @override
  String toString() =>
      'CartLine(id: $id, product: $productName, qty: ${qty.units}, price: $unitPrice, total: $lineTotal)';
}
