import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/settings/feature_flags.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository repository;
  late CounterService counterService;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 12, 0, 0));
    repository = SettingsRepository(db: db, clock: clock);
    counterService = CounterService(db);
    // Initialize DB & Repo
    await db.customSelect('SELECT 1;').get();
    await repository.init();
  });

  tearDown(() async {
    repository.dispose();
    await db.close();
  });

  group('SettingsRepository Typed Access & Persistence', () {
    test('returns default values when keys are not set', () {
      expect(repository.getString('unknown_key', defaultValue: 'default'),
          equals('default'));
      expect(repository.getInt('unknown_num', defaultValue: 42), equals(42));
      expect(repository.getBool('unknown_bool', defaultValue: true), isTrue);
      expect(repository.getBool('unknown_bool', defaultValue: false), isFalse);
    });

    test('stores and retrieves string, int, and bool values', () async {
      await repository.setString(SettingsKeys.businessName, 'سوبرماركت الأمل');
      await repository.setInt(SettingsKeys.autoLockMinutes, 10);
      await repository.setBool(SettingsKeys.scanSound, true);

      expect(repository.getString(SettingsKeys.businessName),
          equals('سوبرماركت الأمل'));
      expect(repository.getInt(SettingsKeys.autoLockMinutes), equals(10));
      expect(repository.getBool(SettingsKeys.scanSound), isTrue);

      // Verify persistent in SQLite
      final reloadedRepo = SettingsRepository(db: db, clock: clock);
      await reloadedRepo.init();
      expect(reloadedRepo.getString(SettingsKeys.businessName),
          equals('سوبرماركت الأمل'));
      expect(reloadedRepo.getInt(SettingsKeys.autoLockMinutes), equals(10));
      expect(reloadedRepo.getBool(SettingsKeys.scanSound), isTrue);
      reloadedRepo.dispose();
    });

    test('setBool writes "1" for true and "0" for false', () async {
      await repository.setBool('flag_on', true);
      await repository.setBool('flag_off', false);

      expect(repository.getString('flag_on'), equals('1'));
      expect(repository.getString('flag_off'), equals('0'));
      expect(repository.getBool('flag_on'), isTrue);
      expect(repository.getBool('flag_off'), isFalse);
    });

    test('watch emits updates when setting changes', () async {
      final stream = repository.watch(SettingsKeys.businessName);
      final expectation = expectLater(
        stream,
        emitsInOrder([
          null, // initial distinct before set
          'محل 1',
          'محل 2',
        ]),
      );

      await repository.setString(SettingsKeys.businessName, 'محل 1');
      await repository.setString(SettingsKeys.businessName, 'محل 2');
      await expectation;
    });
  });

  group('Mode Presets & FeatureFlags', () {
    test('Retail preset applies all retail rules correctly', () async {
      await repository.applyPreset(AppMode.retail);
      final flags = repository.getFeatureFlags();

      expect(flags.mode, equals(AppMode.retail));
      expect(flags.isRetail, isTrue);
      expect(flags.isWholesale, isFalse);
      expect(flags.customersEnabled, isFalse);
      expect(flags.creditSalesEnabled, isFalse);
      expect(flags.wholesalePriceEnabled, isFalse);
      expect(flags.packagesEnabled, isFalse);
      expect(flags.suppliersEnabled, isFalse);
      expect(flags.stockReceiptsEnabled, isFalse);
      expect(flags.priceEditAtSale, isFalse);
      expect(flags.allowNegativeStock, isTrue);
      expect(flags.receiptFormat, equals('thermal80'));
      expect(flags.allowCashierQuickAdd, isTrue);
      expect(flags.maxCashierDiscountPct, equals(5));
      expect(flags.shiftDifferenceAlert, equals(5000));
      expect(flags.scanSound, isTrue);
    });

    test('Wholesale preset applies all wholesale rules correctly', () async {
      await repository.applyPreset(AppMode.wholesale);
      final flags = repository.getFeatureFlags();

      expect(flags.mode, equals(AppMode.wholesale));
      expect(flags.isRetail, isFalse);
      expect(flags.isWholesale, isTrue);
      expect(flags.customersEnabled, isTrue);
      expect(flags.creditSalesEnabled, isTrue);
      expect(flags.wholesalePriceEnabled, isTrue);
      expect(flags.packagesEnabled, isTrue);
      expect(flags.suppliersEnabled, isTrue);
      expect(flags.stockReceiptsEnabled, isTrue);
      expect(flags.priceEditAtSale, isTrue);
      expect(flags.allowNegativeStock, isFalse);
      expect(flags.receiptFormat, equals('a4'));
      expect(flags.allowCashierQuickAdd, isFalse);
      expect(flags.maxCashierDiscountPct, equals(5));
      expect(flags.shiftDifferenceAlert, equals(5000));
      expect(flags.scanSound, isTrue);
    });

    test('Owner can toggle individual flags after applying preset', () async {
      await repository.applyPreset(AppMode.retail);
      expect(repository.getFeatureFlags().customersEnabled, isFalse);

      // Owner enables customers in retail mode
      await repository.setBool(SettingsKeys.customersEnabled, true);
      expect(repository.getFeatureFlags().customersEnabled, isTrue);
    });

    test('watchFeatureFlags emits new FeatureFlags when updated', () async {
      await repository.applyPreset(AppMode.retail);
      final stream = repository.watchFeatureFlags();

      final expectation = expectLater(
        stream,
        emitsThrough(
          predicate<FeatureFlags>((f) => f.customersEnabled == true),
        ),
      );

      await repository.setBool(SettingsKeys.customersEnabled, true);
      await expectation;
    });
  });

  group('requireFlag behavior helper', () {
    test('throws BusinessRuleException when flag is false', () {
      expect(
        () => requireFlag(
          false,
          SettingsKeys.creditSalesEnabled,
          () => 'proceed',
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.key,
            'key',
            equals('feature_disabled'),
          ),
        ),
      );
    });

    test('executes action when flag is true', () {
      final result = requireFlag(
        true,
        SettingsKeys.creditSalesEnabled,
        () => 'proceeded successfully',
      );
      expect(result, equals('proceeded successfully'));
    });

    test('requireFlagAsync executes future when true and throws when false',
        () async {
      expect(
        () => requireFlagAsync(
          false,
          SettingsKeys.creditSalesEnabled,
          () async => 42,
        ),
        throwsA(isA<BusinessRuleException>()),
      );

      final val = await requireFlagAsync(
        true,
        SettingsKeys.creditSalesEnabled,
        () async => 42,
      );
      expect(val, equals(42));
    });
  });

  group('CounterService Gap-Free Sequence & Formatting', () {
    test('increments counter sequentially on consecutive calls', () async {
      final seq1 = await counterService.next('invoice');
      final seq2 = await counterService.next('invoice');
      final seq3 = await counterService.next('invoice');

      expect(seq1, equals(1));
      expect(seq2, equals(2));
      expect(seq3, equals(3));
    });

    test('counter is gap-free under transaction rollback', () async {
      // Counter starts at 0
      final initialSeq = await counterService.next('invoice');
      expect(initialSeq, equals(1));

      // Attempt transaction that increments counter but rolls back
      try {
        await db.transaction(() async {
          final txSeq = await counterService.next('invoice', db);
          expect(txSeq, equals(2));
          // Deliberate error to trigger rollback
          throw Exception('Aborted transaction!');
        });
      } catch (_) {
        // Expected rollback
      }

      // Next call MUST receive sequence 2 because sequence 2 was rolled back (gap-free!)
      final nextSeq = await counterService.next('invoice');
      expect(nextSeq, equals(2));
    });

    test('creates new counter starting at 1 if not seeded', () async {
      final val = await counterService.next('custom_counter');
      expect(val, equals(1));
    });

    test('formatting helpers output human readable padded numbers', () {
      expect(
        counterService.formatInvoiceNumber(1),
        equals('000001'),
      );
      expect(
        counterService.formatInvoiceNumber(123, prefix: 'A-'),
        equals('A-000123'),
      );
      expect(
        counterService.formatReturnNumber(5),
        equals('R-000005'),
      );
      expect(
        counterService.formatReceiptNumber(10),
        equals('REC-000010'),
      );
      expect(
        counterService.formatCountNumber(42),
        equals('CNT-000042'),
      );
    });
  });

  group('Riverpod Providers integration', () {
    test('reads providers with container overrides', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(settingsRepositoryProvider);
      await repo.init();
      await repo.applyPreset(AppMode.retail);

      final flags = container.read(currentFeatureFlagsProvider);
      expect(flags.mode, equals(AppMode.retail));

      final service = container.read(counterServiceProvider);
      final count = await service.next('return');
      expect(count, equals(1));
    });
  });
}
