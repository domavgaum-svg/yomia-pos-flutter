import 'package:meta/meta.dart';
import '../../../../core/money/money.dart';

enum DiscountType {
  amount,
  percent,
}

/// Represents a discount applied to an entire cart or invoice.
@immutable
class CartDiscount {
  const CartDiscount.amount(
    this.amount, {
    this.reason,
    this.managerUserId,
  })  : type = DiscountType.amount,
        percent = null;

  const CartDiscount.percent(
    double percentValue, {
    this.reason,
    this.managerUserId,
  })  : type = DiscountType.percent,
        amount = null,
        percent = percentValue,
        assert(
          percentValue >= 0 && percentValue <= 100,
          'Discount percentage must be between 0 and 100',
        );

  const CartDiscount._({
    required this.type,
    this.amount,
    this.percent,
    this.reason,
    this.managerUserId,
  });

  final DiscountType type;
  final Money? amount;
  final double? percent; // e.g. 10.0 for 10%
  final String? reason;
  final int? managerUserId;

  bool get isPercent => type == DiscountType.percent;
  bool get isAmount => type == DiscountType.amount;

  CartDiscount copyWith({
    String? reason,
    int? managerUserId,
  }) {
    return CartDiscount._(
      type: type,
      amount: amount,
      percent: percent,
      reason: reason ?? this.reason,
      managerUserId: managerUserId ?? this.managerUserId,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        if (amount != null) 'amount_piasters': amount!.piasters,
        if (percent != null) 'percent': percent,
        if (reason != null) 'reason': reason,
        if (managerUserId != null) 'manager_user_id': managerUserId,
      };

  factory CartDiscount.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String;
    final type = DiscountType.values.byName(typeStr);
    return CartDiscount._(
      type: type,
      amount: json['amount_piasters'] != null
          ? Money(json['amount_piasters'] as int)
          : null,
      percent: (json['percent'] as num?)?.toDouble(),
      reason: json['reason'] as String?,
      managerUserId: json['manager_user_id'] as int?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartDiscount &&
          other.type == type &&
          other.amount == amount &&
          other.percent == percent &&
          other.reason == reason &&
          other.managerUserId == managerUserId;

  @override
  int get hashCode => Object.hash(type, amount, percent, reason, managerUserId);

  @override
  String toString() {
    if (isPercent) return 'CartDiscount.percent($percent%)';
    return 'CartDiscount.amount($amount)';
  }
}
