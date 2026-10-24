import 'package:meta/meta.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import 'cart_discount.dart';
import 'cart_line.dart';

/// An immutable representation of an active or held shopping cart.
@immutable
class Cart {
  const Cart({
    required this.id,
    this.name,
    this.lines = const [],
    this.discount,
    this.customerId,
    required this.createdAt,
    this.updatedAt,
  });

  /// Unique cart identifier (UUID).
  final String id;

  /// Optional name or table/customer tag (e.g. "طاولة 3").
  final String? name;

  /// List of items currently in the cart.
  final List<CartLine> lines;

  /// Optional cart-level discount.
  final CartDiscount? discount;

  /// Optional customer linked to this cart (for wholesale or credit).
  final int? customerId;

  /// Time when the cart was initiated.
  final DateTime createdAt;

  /// Time when the cart was last modified.
  final DateTime? updatedAt;

  bool get isEmpty => lines.isEmpty;
  bool get isNotEmpty => lines.isNotEmpty;

  /// Returns a new [Cart] with the given [line] added.
  /// If an identical line already exists (same product, package, unit price, and zero line discount),
  /// the quantities are summed.
  Cart addLine(CartLine line, {DateTime? modifiedAt}) {
    final existingIndex = lines.indexWhere(
      (l) =>
          l.productId == line.productId &&
          l.packageId == line.packageId &&
          l.unitPrice == line.unitPrice &&
          l.lineDiscount == const Money.zero() &&
          line.lineDiscount == const Money.zero(),
    );

    List<CartLine> updatedLines;
    if (existingIndex >= 0) {
      final existing = lines[existingIndex];
      final newQty = existing.qty + line.qty;
      final merged = existing.copyWith(qty: newQty);
      updatedLines = List<CartLine>.from(lines)..[existingIndex] = merged;
    } else {
      updatedLines = List<CartLine>.from(lines)..add(line);
    }

    return copyWith(
      lines: updatedLines,
      updatedAt: modifiedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Updates a line by its [lineId].
  Cart updateLine(
    String lineId,
    CartLine Function(CartLine) update, {
    DateTime? modifiedAt,
  }) {
    final index = lines.indexWhere((l) => l.id == lineId);
    if (index < 0) return this;

    final updated = update(lines[index]);
    final updatedLines = List<CartLine>.from(lines)..[index] = updated;

    return copyWith(
      lines: updatedLines,
      updatedAt: modifiedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Increments or decrements a line's quantity by [delta].
  /// If the resulting quantity is <= 0, the line is removed from the cart.
  Cart adjustLineQuantity(
    String lineId,
    Qty delta, {
    DateTime? modifiedAt,
  }) {
    final index = lines.indexWhere((l) => l.id == lineId);
    if (index < 0) return this;

    final line = lines[index];
    final newMilli = line.qty.milli + delta.milli;
    if (newMilli <= 0) {
      return removeLine(lineId, modifiedAt: modifiedAt);
    }

    final updated = line.copyWith(qty: Qty(newMilli));
    final updatedLines = List<CartLine>.from(lines)..[index] = updated;

    return copyWith(
      lines: updatedLines,
      updatedAt: modifiedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Removes a line item by its [lineId].
  Cart removeLine(String lineId, {DateTime? modifiedAt}) {
    final updatedLines = lines.where((l) => l.id != lineId).toList();
    return copyWith(
      lines: updatedLines,
      updatedAt: modifiedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Sets or clears the cart-level [discount].
  Cart setDiscount(CartDiscount? newDiscount, {DateTime? modifiedAt}) {
    return copyWith(
      discount: newDiscount,
      clearDiscount: newDiscount == null,
      updatedAt: modifiedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Associates or disassociates a [customerId].
  Cart setCustomer(int? newCustomerId, {DateTime? modifiedAt}) {
    return copyWith(
      customerId: newCustomerId,
      clearCustomer: newCustomerId == null,
      updatedAt: modifiedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Sets or updates the cart [name] (e.g. for parking).
  Cart setName(String? newName, {DateTime? modifiedAt}) {
    return copyWith(
      name: newName,
      clearName: newName == null,
      updatedAt: modifiedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Clears all lines and discounts from the cart.
  Cart clear({DateTime? modifiedAt}) {
    return Cart(
      id: id,
      name: name,
      lines: const [],
      discount: null,
      customerId: customerId,
      createdAt: createdAt,
      updatedAt: modifiedAt ?? DateTime.now().toUtc(),
    );
  }

  Cart copyWith({
    String? id,
    String? name,
    bool clearName = false,
    List<CartLine>? lines,
    CartDiscount? discount,
    bool clearDiscount = false,
    int? customerId,
    bool clearCustomer = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Cart(
      id: id ?? this.id,
      name: clearName ? null : (name ?? this.name),
      lines: lines ?? this.lines,
      discount: clearDiscount ? null : (discount ?? this.discount),
      customerId: clearCustomer ? null : (customerId ?? this.customerId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (name != null) 'name': name,
        'lines': lines.map((l) => l.toJson()).toList(),
        if (discount != null) 'discount': discount!.toJson(),
        if (customerId != null) 'customer_id': customerId,
        'created_at': createdAt.toIso8601String(),
        if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
      };

  factory Cart.fromJson(Map<String, dynamic> json) {
    return Cart(
      id: json['id'] as String,
      name: json['name'] as String?,
      lines: (json['lines'] as List<dynamic>?)
              ?.map((l) => CartLine.fromJson(l as Map<String, dynamic>))
              .toList() ??
          const [],
      discount: json['discount'] != null
          ? CartDiscount.fromJson(json['discount'] as Map<String, dynamic>)
          : null,
      customerId: json['customer_id'] as int?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Cart &&
          other.id == id &&
          other.name == name &&
          other.customerId == customerId &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt &&
          other.discount == discount &&
          _listEquals(other.lines, lines);

  @override
  int get hashCode => Object.hash(
        id,
        name,
        customerId,
        createdAt,
        updatedAt,
        discount,
        Object.hashAll(lines),
      );

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
