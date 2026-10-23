import 'package:meta/meta.dart';
import '../errors/app_exception.dart';
import '../quantity/qty.dart';
import '../text/arabic_normalizer.dart';

@immutable
class Money implements Comparable<Money> {
  const Money(this.piasters);

  const Money.zero() : this(0);

  factory Money.fromPounds(int pounds, [int piasters = 0]) {
    final isNeg = pounds < 0;
    final total = pounds.abs() * 100 + piasters;
    return Money(isNeg ? -total : total);
  }

  /// Maximum allowed price: 1,000,000 EGP = 100,000,000 piasters.
  static const int maxPiasters = 100000000;

  final int piasters;

  int get pounds => piasters ~/ 100;
  int get remainingPiasters => piasters.abs() % 100;

  bool get isZero => piasters == 0;
  bool get isPositive => piasters > 0;
  bool get isNegative => piasters < 0;

  Money abs() => Money(piasters.abs());

  /// Half-up rounding division: (n + d/2) ~/ d for non-negative values.
  /// Symmetric for negative values: -roundDiv(-numerator, denominator).
  static int roundDiv(int numerator, int denominator) {
    if (denominator == 0) {
      throw ArgumentError.value(denominator, 'denominator', 'Cannot divide by zero');
    }
    if (denominator < 0) {
      return roundDiv(-numerator, -denominator);
    }
    if (numerator >= 0) {
      return (numerator + (denominator ~/ 2)) ~/ denominator;
    }
    return -((-numerator + (denominator ~/ 2)) ~/ denominator);
  }

  Money operator +(Money other) => Money(piasters + other.piasters);
  Money operator -(Money other) => Money(piasters - other.piasters);
  Money operator -() => Money(-piasters);
  Money operator *(int scalar) => Money(piasters * scalar);

  @override
  int compareTo(Money other) => piasters.compareTo(other.piasters);

  bool operator <(Money other) => piasters < other.piasters;
  bool operator <=(Money other) => piasters <= other.piasters;
  bool operator >(Money other) => piasters > other.piasters;
  bool operator >=(Money other) => piasters >= other.piasters;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Money && other.piasters == piasters);

  @override
  int get hashCode => piasters.hashCode;

  /// Calculates an integer percent discount (0-100) using half-up rounding.
  Money percentOf(int percent) {
    if (percent < 0 || percent > 100) {
      throw ArgumentError.value(percent, 'percent', 'Percent must be between 0 and 100');
    }
    return Money(roundDiv(piasters * percent, 100));
  }

  /// Multiplies this money value by a milli-units quantity using half-up rounding.
  Money mulQty(Qty qty) {
    return Money(roundDiv(qty.milli * piasters, 1000));
  }

  /// Calculates line total = roundDiv(qty_milli * unit_price, 1000) - line_discount.
  /// Result must be >= 0 per rules §1.
  Money lineTotal(Qty qty, [Money discount = const Money.zero()]) {
    final subtotal = roundDiv(qty.milli * piasters, 1000);
    final total = subtotal - discount.piasters;
    return Money(total < 0 ? 0 : total);
  }

  /// Parses user numeric input, accepting Arabic-Indic digits (٠-٩) and
  /// Arabic decimal separator (٫) or dot (.).
  /// Throws [ValidationException] if invalid.
  static Money fromInput(String input) {
    final clean = ArabicNormalizer.normalizeNumberString(input);
    if (clean.isEmpty) {
      throw const ValidationException(
        field: 'money',
        key: 'empty_input',
        message: 'يجب إدخال المبلغ',
      );
    }

    final isNegative = clean.startsWith('-');
    final absClean = isNegative ? clean.substring(1) : clean;

    if (absClean.isEmpty) {
      throw const ValidationException(
        field: 'money',
        key: 'invalid_price_format',
        message: 'صيغة المبلغ غير صحيحة',
      );
    }

    final parts = absClean.split('.');
    if (parts.length > 2) {
      throw const ValidationException(
        field: 'money',
        key: 'invalid_price_format',
        message: 'صيغة المبلغ غير صحيحة',
      );
    }

    final poundsStr = parts[0];
    final piastersStr = parts.length == 2 ? parts[1] : '';

    if (piastersStr.length > 2) {
      throw const ValidationException(
        field: 'money',
        key: 'too_many_decimals',
        message: 'الحد الأقصى للكسور هو قرشان (رقمين بعد العلامة)',
      );
    }

    // Verify all characters are digits
    if (!RegExp(r'^\d*$').hasMatch(poundsStr) || !RegExp(r'^\d*$').hasMatch(piastersStr)) {
      throw const ValidationException(
        field: 'money',
        key: 'invalid_price_format',
        message: 'صيغة المبلغ غير صحيحة',
      );
    }

    final pounds = poundsStr.isEmpty ? 0 : int.tryParse(poundsStr);
    if (pounds == null) {
      throw const ValidationException(
        field: 'money',
        key: 'invalid_price_format',
        message: 'صيغة المبلغ غير صحيحة',
      );
    }

    final piasters = piastersStr.isEmpty
        ? 0
        : piastersStr.length == 1
            ? (int.tryParse(piastersStr) ?? 0) * 10
            : int.tryParse(piastersStr) ?? 0;

    final totalPiasters = pounds * 100 + piasters;
    if (totalPiasters > maxPiasters) {
      throw const ValidationException(
        field: 'money',
        key: 'price_exceeds_max',
        message: 'المبلغ يتجاوز الحد الأقصى المسموح (مليون جنيه)',
      );
    }

    return Money(isNegative ? -totalPiasters : totalPiasters);
  }

  static Money? tryFromInput(String input) {
    try {
      return fromInput(input);
    } catch (_) {
      return null;
    }
  }

  /// Formats money amount: e.g. "1,234.50 ج.م" or "1,234.50".
  String format([bool showCurrency = true]) {
    final formatted = formatPounds();
    return showCurrency ? '$formatted ج.م' : formatted;
  }

  /// Formats amount in pounds with exactly 2 decimal places and thousands separator: "1,234.50".
  String formatPounds() {
    final isNeg = isNegative;
    final absPiasters = piasters.abs();
    final p = absPiasters ~/ 100;
    final rem = absPiasters % 100;

    final str = p.toString();
    final buffer = StringBuffer();
    final len = str.length;
    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(str[i]);
    }

    final poundFormatted = buffer.toString();
    final piasterFormatted = rem.toString().padLeft(2, '0');
    return '${isNeg ? '-' : ''}$poundFormatted.$piasterFormatted';
  }

  @override
  String toString() => format();
}
