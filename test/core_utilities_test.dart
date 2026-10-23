import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/errors/error_presenter.dart';
import 'package:kashir_pos/core/logging/app_logger.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/debouncer.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/core/utils/uuid_generator.dart';

void main() {
  group('AppException & ErrorPresenter Tests', () {
    test('ValidationException has correct code and field', () {
      const ex = ValidationException(
        field: 'price',
        key: 'invalid_price',
        message: 'Price must be positive',
      );
      expect(ex.code, equals('VALIDATION_ERROR'));
      expect(ex.field, equals('price'));
      expect(ex.key, equals('invalid_price'));
      expect(ex.toString(), contains('price'));
    });

    test('BusinessRuleException has correct code and key', () {
      const ex = BusinessRuleException(
        key: 'no_open_shift',
        message: 'No open shift available',
      );
      expect(ex.code, equals('BUSINESS_RULE_ERROR'));
      expect(ex.key, equals('no_open_shift'));
    });

    test('NotFoundException has correct code and entity', () {
      const ex = NotFoundException(
        entity: 'Product',
        message: 'Product not found',
      );
      expect(ex.code, equals('NOT_FOUND'));
      expect(ex.entity, equals('Product'));
      expect(ex.key, equals('not_found'));
    });

    test('PermissionDeniedException has correct permission', () {
      const ex = PermissionDeniedException(
        permission: 'reports.view',
        message: 'Permission required',
      );
      expect(ex.code, equals('PERMISSION_DENIED'));
      expect(ex.permission, equals('reports.view'));
    });

    testWidgets('ErrorPresenter maps known AppException keys to Arabic text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                const shiftEx = BusinessRuleException(
                  key: 'no_open_shift',
                  message: 'Must open shift',
                );
                final msg = ErrorPresenter.toUserMessage(context, shiftEx);
                expect(msg, contains('لا توجد وردية مفتوحة'));

                const stockEx = BusinessRuleException(
                  key: 'insufficient_stock',
                  message: 'Not enough stock',
                );
                expect(
                  ErrorPresenter.toUserMessage(context, stockEx),
                  contains('غير متوفرة في المخزن'),
                );

                const creditEx = BusinessRuleException(
                  key: 'credit_limit_exceeded',
                  message: 'Limit exceeded',
                );
                expect(
                  ErrorPresenter.toUserMessage(context, creditEx),
                  contains('الحد الائتماني'),
                );

                final genericMsg = ErrorPresenter.toUserMessage(context, Exception('boom'));
                expect(genericMsg, contains('حدث خطأ غير متوقع'));

                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
    });

    testWidgets('ErrorPresenter shows SnackBar and Dialog without crash', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  ErrorPresenter.showErrorSnackBar(
                    context,
                    const BusinessRuleException(key: 'no_open_shift', message: 'No shift'),
                  );
                },
                child: const Text('Show Error'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Error'));
      await tester.pump();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('لا توجد وردية مفتوحة'), findsOneWidget);
    });
  });

  group('Clock Tests', () {
    test('SystemClock returns current UTC time', () {
      const clock = SystemClock();
      final now = clock.now();
      expect(now.isUtc, isTrue);
      expect(clock.nowEpochMs(), greaterThan(0));
    });

    test('FakeClock returns initial time and advances accurately', () {
      final initial = DateTime.utc(2026, 10, 23, 10, 0, 0);
      final fake = FakeClock(initial);

      expect(fake.now(), equals(initial));
      expect(fake.nowEpochMs(), equals(initial.millisecondsSinceEpoch));

      fake.advance(const Duration(minutes: 30));
      expect(fake.now(), equals(DateTime.utc(2026, 10, 23, 10, 30, 0)));

      fake.setNow(DateTime.utc(2026, 10, 24, 0, 0, 0));
      expect(fake.now(), equals(DateTime.utc(2026, 10, 24, 0, 0, 0)));
    });
  });

  group('UuidGenerator Tests', () {
    test('Generates valid unique v4 UUIDs', () {
      const gen = UuidGenerator();
      final id1 = gen.v4();
      final id2 = gen.v4();

      expect(id1, isNotEmpty);
      expect(id2, isNotEmpty);
      expect(id1, isNot(equals(id2)));
      // Standard UUID format: 8-4-4-4-12 hex characters
      final regex = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      expect(regex.hasMatch(id1), isTrue);
    });
  });

  group('Debouncer Tests', () {
    testWidgets('Debouncer debounces multiple rapid calls', (tester) async {
      final debouncer = Debouncer(duration: const Duration(milliseconds: 100));
      var callCount = 0;

      debouncer.run(() => callCount++);
      debouncer.run(() => callCount++);
      debouncer.run(() => callCount++);

      expect(callCount, equals(0));
      expect(debouncer.isActive, isTrue);

      await tester.pump(const Duration(milliseconds: 50));
      expect(callCount, equals(0));

      await tester.pump(const Duration(milliseconds: 60));
      expect(callCount, equals(1));
      expect(debouncer.isActive, isFalse);

      debouncer.dispose();
    });

    testWidgets('Debouncer cancels active timer on cancel()', (tester) async {
      final debouncer = Debouncer(duration: const Duration(milliseconds: 100));
      var callCount = 0;

      debouncer.run(() => callCount++);
      debouncer.cancel();
      expect(debouncer.isActive, isFalse);

      await tester.pump(const Duration(milliseconds: 150));
      expect(callCount, equals(0));
    });
  });

  group('Providers Tests', () {
    test('Providers can be consumed and overridden in ProviderContainer', () {
      final container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(FakeClock(DateTime.utc(2026, 1, 1))),
          loggerProvider.overrideWithValue(const AppLogger('Test')),
        ],
      );

      final clock = container.read(clockProvider);
      final logger = container.read(loggerProvider);
      final uuid = container.read(uuidProvider);

      expect(clock.now(), equals(DateTime.utc(2026, 1, 1)));
      expect(logger, isA<AppLogger>());
      expect(uuid.v4(), isNotEmpty);
    });
  });
}
