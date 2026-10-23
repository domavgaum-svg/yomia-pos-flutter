import 'package:meta/meta.dart';
import '../errors/app_exception.dart';
import '../text/arabic_normalizer.dart';

@immutable
class Qty implements Comparable<Qty> {
  const Qty(this.milli);

  const Qty.zero() : this(0);

  factory Qty.fromUnits(int units, [int milli = 0]) {
    final isNeg = units < 0;
    final total = units.abs() * 1000 + milli;
    return Qty(isNeg ? -total : total);
  }

  /// Maximum allowed quantity: 1,000,000 units = 1,000,000,000 milli.
  static const int maxMilli = 1000000000;

  final int milli;

  int get units => milli ~/ 1000;
  int get remainingMilli => milli.abs() % 1000;

  bool get isZero => milli == 0;
  bool get isPositive => milli > 0;
  bool get isNegative => milli < 0;
  bool get isWhole => milli % 1000 == 0;

  Qty abs() => Qty(milli.abs());

  Qty operator +(Qty other) => Qty(milli + other.milli);
  Qty operator -(Qty other) => Qty(milli - other.milli);
  Qty operator -() => Qty(-milli);
  Qty operator *(int scalar) => Qty(milli * scalar);

  @override
  int compareTo(Qty other) => milli.compareTo(other.milli);

  bool operator <(Qty other) => milli < other.milli;
  bool operator <=(Qty other) => milli <= other.milli;
  bool operator >(Qty other) => milli > other.milli;
  bool operator >=(Qty other) => milli >= other.milli;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Qty && other.milli == milli);

  @override
  int get hashCode => milli.hashCode;

  /// Parses user numeric input for quantities.
  /// If [allowFraction] is false, input with decimal parts will throw [ValidationException].
  static Qty fromInput(String input, {bool allowFraction = true}) {
    final clean = ArabicNormalizer.normalizeNumberString(input);
    if (clean.isEmpty) {
      throw const ValidationException(
        field: 'qty',
        key: 'empty_input',
        message: 'يجب إدخال الكمية',
      );
    }

    final isNegative = clean.startsWith('-');
    final absClean = isNegative ? clean.substring(1) : clean;

    if (absClean.isEmpty) {
      throw const ValidationException(
        field: 'qty',
        key: 'invalid_qty_format',
        message: 'صيغة الكمية غير صحيحة',
      );
    }

    final parts = absClean.split('.');
    if (parts.length > 2) {
      throw const ValidationException(
        field: 'qty',
        key: 'invalid_qty_format',
        message: 'صيغة الكمية غير صحيحة',
      );
    }

    final unitsStr = parts[0];
    final milliStr = parts.length == 2 ? parts[1] : '';

    if (milliStr.length > 3) {
      throw const ValidationException(
        field: 'qty',
        key: 'too_many_decimals',
        message: 'الحد الأقصى للكسور هو 3 أرقام بعد العلامة',
      );
    }

    if (!RegExp(r'^\d*$').hasMatch(unitsStr) || !RegExp(r'^\d*$').hasMatch(milliStr)) {
      throw const ValidationException(
        field: 'qty',
        key: 'invalid_qty_format',
        message: 'صيغة الكمية غير صحيحة',
      );
    }

    final units = unitsStr.isEmpty ? 0 : int.tryParse(unitsStr);
    if (units == null) {
      throw const ValidationException(
        field: 'qty',
        key: 'invalid_qty_format',
        message: 'صيغة الكمية غير صحيحة',
      );
    }

    final parsedMilli = milliStr.isEmpty
        ? 0
        : int.tryParse(milliStr.padRight(3, '0')) ?? 0;

    final totalMilli = units * 1000 + parsedMilli;

    if (!allowFraction && totalMilli % 1000 != 0) {
      throw const ValidationException(
        field: 'qty',
        key: 'fraction_not_allowed',
        message: 'الوحدة لا تقبل كسوراً (الكمية يجب أن تكون عدداً صحيحاً)',
      );
    }

    if (totalMilli > maxMilli) {
      throw const ValidationException(
        field: 'qty',
        key: 'qty_exceeds_max',
        message: 'الكمية تتجاوز الحد الأقصى المسموح (مليون وحدة)',
      );
    }

    return Qty(isNegative ? -totalMilli : totalMilli);
  }

  static Qty? tryFromInput(String input, {bool allowFraction = true}) {
    try {
      return fromInput(input, allowFraction: allowFraction);
    } catch (_) {
      return null;
    }
  }

  /// Formats quantity trimming trailing fractional zeros: "2", "2.5", "0.25", "0.255".
  String format([String? unitName]) {
    final isNeg = isNegative;
    final absMilli = milli.abs();
    final u = absMilli ~/ 1000;
    final rem = absMilli % 1000;

    final uStr = u.toString();
    final buffer = StringBuffer();
    final len = uStr.length;
    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(uStr[i]);
    }
    final unitsFormatted = buffer.toString();

    String result;
    if (rem == 0) {
      result = '${isNeg ? '-' : ''}$unitsFormatted';
    } else {
      var remStr = rem.toString().padLeft(3, '0');
      // Trim trailing zeros
      while (remStr.endsWith('0')) {
        remStr = remStr.substring(0, remStr.length - 1);
      }
      result = '${isNeg ? '-' : ''}$unitsFormatted.$remStr';
    }

    return unitName != null ? '$result $unitName' : result;
  }

  @override
  String toString() => format();
}
