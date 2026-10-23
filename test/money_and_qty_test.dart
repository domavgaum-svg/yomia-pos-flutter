import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';

void main() {
  group('F1 Fixtures — Rounding & Line Totals', () {
    test('Case a: qty 2.500, price 33.33 -> line 83.33 (8332.5 -> 8333 piasters)', () {
      final qty = Qty.fromInput('2.500'); // 2500 milli
      final price = Money.fromInput('33.33'); // 3333 piasters
      final total = price.lineTotal(qty);

      expect(total.piasters, equals(8333));
      expect(total.formatPounds(), equals('83.33'));
    });

    test('Case b: qty 0.333, price 10.00 -> 3.33 (333 piasters)', () {
      final qty = Qty.fromInput('0.333'); // 333 milli
      final price = Money.fromInput('10.00'); // 1000 piasters
      final total = price.lineTotal(qty);

      expect(total.piasters, equals(333));
      expect(total.formatPounds(), equals('3.33'));
    });

    test('Case c: qty 3, price 9.99 -> 29.97 (2997 piasters)', () {
      final qty = Qty.fromInput('3'); // 3000 milli
      final price = Money.fromInput('9.99'); // 999 piasters
      final total = price.lineTotal(qty);

      expect(total.piasters, equals(2997));
      expect(total.formatPounds(), equals('29.97'));
    });

    test('Case d: 10% of 123.45 (12345) -> 1235 piasters = 12.35', () {
      final base = Money.fromInput('123.45'); // 12345 piasters
      final discount = base.percentOf(10);

      expect(discount.piasters, equals(1235));
      expect(discount.formatPounds(), equals('12.35'));
    });

    test('Case e: qty 0.250, price 15.50 -> 3.88 (387.5 -> 388 piasters)', () {
      final qty = Qty.fromInput('0.250'); // 250 milli
      final price = Money.fromInput('15.50'); // 1550 piasters
      final total = price.lineTotal(qty);

      expect(total.piasters, equals(388));
      expect(total.formatPounds(), equals('3.88'));
    });

    test('Case f: qty 1, price 0.00 -> 0.00 piasters', () {
      final qty = Qty.fromInput('1');
      final price = Money.fromInput('0.00');
      final total = price.lineTotal(qty);

      expect(total.piasters, equals(0));
      expect(total.formatPounds(), equals('0.00'));
    });

    test('Line total with line discount', () {
      final qty = Qty.fromInput('2'); // 2000 milli
      final price = Money.fromInput('50.00'); // 5000 piasters -> 10000 piasters
      final discount = Money.fromInput('15.00'); // 1500 piasters
      final total = price.lineTotal(qty, discount);

      expect(total.piasters, equals(8500));
      expect(total.formatPounds(), equals('85.00'));
    });

    test('Line total cannot be negative even if discount exceeds total', () {
      final qty = Qty.fromInput('1');
      final price = Money.fromInput('10.00');
      final discount = Money.fromInput('20.00');
      final total = price.lineTotal(qty, discount);

      expect(total.piasters, equals(0));
      expect(total.isZero, isTrue);
    });
  });

  group('Money Parsing & Formatting Tests', () {
    test('Parses Arabic-Indic digits correctly: ١٢٣٫٥٠ == 12350', () {
      final money = Money.fromInput('١٢٣٫٥٠');
      expect(money.piasters, equals(12350));
      expect(money.pounds, equals(123));
      expect(money.remainingPiasters, equals(50));
    });

    test('Parses thousands separators: 1,234.5 == 123450', () {
      final money = Money.fromInput('1,234.5');
      expect(money.piasters, equals(123450));
    });

    test('Rejects more than 2 decimals: 12.345 throws ValidationException', () {
      expect(
        () => Money.fromInput('12.345'),
        throwsA(isA<ValidationException>().having((e) => e.key, 'key', 'too_many_decimals')),
      );
    });

    test('Rejects non-numeric characters and empty inputs', () {
      expect(() => Money.fromInput('abc'), throwsA(isA<ValidationException>()));
      expect(() => Money.fromInput(''), throwsA(isA<ValidationException>()));
      expect(() => Money.fromInput('   '), throwsA(isA<ValidationException>()));
      expect(() => Money.fromInput('12.34.56'), throwsA(isA<ValidationException>()));
    });

    test('Rejects price exceeding 1M EGP (maxPiasters)', () {
      expect(
        () => Money.fromInput('1000000.01'),
        throwsA(isA<ValidationException>().having((e) => e.key, 'key', 'price_exceeds_max')),
      );
      // Exactly 1M EGP is allowed
      final maxMoney = Money.fromInput('1000000.00');
      expect(maxMoney.piasters, equals(Money.maxPiasters));
    });

    test('tryFromInput returns null on invalid input and Money on valid input', () {
      expect(Money.tryFromInput('invalid'), isNull);
      expect(Money.tryFromInput('50.25')?.piasters, equals(5025));
    });

    test('Formatting round trips: Money.fromInput(money.formatPounds()) == money', () {
      final testAmounts = [0, 5, 50, 99, 100, 150, 125000, 99999999];
      for (final p in testAmounts) {
        final original = Money(p);
        final formatted = original.formatPounds();
        final parsed = Money.fromInput(formatted);
        expect(parsed, equals(original), reason: 'Failed for piasters=$p, formatted=$formatted');
      }
    });

    test('Money format includes currency when requested', () {
      final money = const Money(125050);
      expect(money.format(true), equals('1,250.50 ج.م'));
      expect(money.format(false), equals('1,250.50'));
    });
  });

  group('Qty Parsing & Formatting Tests', () {
    test('Parses Arabic digits: ٢٫٥ == 2500 milli', () {
      final qty = Qty.fromInput('٢٫٥');
      expect(qty.milli, equals(2500));
      expect(qty.units, equals(2));
      expect(qty.remainingMilli, equals(500));
      expect(qty.isWhole, isFalse);
    });

    test('Whole-only unit rejects fractional input: 2.5 throws ValidationException', () {
      expect(
        () => Qty.fromInput('2.5', allowFraction: false),
        throwsA(isA<ValidationException>().having((e) => e.key, 'key', 'fraction_not_allowed')),
      );

      // Whole quantity is accepted
      final whole = Qty.fromInput('5', allowFraction: false);
      expect(whole.milli, equals(5000));
      expect(whole.isWhole, isTrue);
    });

    test('Rejects more than 3 decimal places for Qty', () {
      expect(
        () => Qty.fromInput('1.2345'),
        throwsA(isA<ValidationException>().having((e) => e.key, 'key', 'too_many_decimals')),
      );
    });

    test('Formatting trims trailing fractional zeros: 2, 2.5, 0.25, 0.255', () {
      expect(const Qty(2000).format(), equals('2'));
      expect(const Qty(2500).format(), equals('2.5'));
      expect(const Qty(250).format(), equals('0.25'));
      expect(const Qty(255).format(), equals('0.255'));
      expect(const Qty(2500).format('كجم'), equals('2.5 كجم'));
    });

    test('Formatting round trips: Qty.fromInput(qty.format()) == qty', () {
      final testQuantities = [0, 1, 10, 250, 500, 999, 1000, 2500, 1500255];
      for (final m in testQuantities) {
        final original = Qty(m);
        final formatted = original.format();
        final parsed = Qty.fromInput(formatted);
        expect(parsed, equals(original), reason: 'Failed for milli=$m, formatted=$formatted');
      }
    });

    test('Rejects quantity exceeding 1,000,000 units', () {
      expect(
        () => Qty.fromInput('1000000.001'),
        throwsA(isA<ValidationException>().having((e) => e.key, 'key', 'qty_exceeds_max')),
      );
      final maxQty = Qty.fromInput('1000000');
      expect(maxQty.milli, equals(Qty.maxMilli));
    });
  });

  group('Property Tests — roundDiv Symmetry & Monotonicity', () {
    test('roundDiv symmetry: roundDiv(-n, d) == -roundDiv(n, d)', () {
      final denominators = [10, 100, 1000, 3, 7];
      for (final d in denominators) {
        for (var n = 0; n <= 10000; n += 7) {
          final pos = Money.roundDiv(n, d);
          final neg = Money.roundDiv(-n, d);
          expect(neg, equals(-pos), reason: 'Failed symmetry for n=$n, d=$d');
        }
      }
    });

    test('roundDiv monotonicity: n1 <= n2 implies roundDiv(n1, d) <= roundDiv(n2, d)', () {
      const d = 1000;
      var previous = Money.roundDiv(-5000, d);
      for (var n = -4999; n <= 5000; n += 5) {
        final current = Money.roundDiv(n, d);
        expect(current, greaterThanOrEqualTo(previous), reason: 'Failed monotonicity at n=$n');
        previous = current;
      }
    });

    test('Division by zero throws ArgumentError', () {
      expect(() => Money.roundDiv(100, 0), throwsArgumentError);
    });
  });
}
