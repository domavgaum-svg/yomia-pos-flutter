import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/domain/models/catalog_models.dart';
import 'package:kashir_pos/features/sales/data/sales_providers.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/quick_add_product_sheet.dart';

import '../../helpers/test_db.dart';

class FakeCurrentUserNotifier extends CurrentUserNotifier {
  FakeCurrentUserNotifier(this._user);
  final User? _user;
  @override
  User? build() => _user;
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late User cashierUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.allowCashierQuickAdd, true);

    final userId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-quick-1',
            name: 'كاشير المحل',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 100,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(userId))).getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  group('QuickAddProductSheet Widget Tests', () {
    testWidgets('Displays prefilled barcode and validates required fields', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            categoriesWithCountStreamProvider.overrideWith(
              (ref) => Stream.value(<CategoryWithCount>[]),
            ),
            currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(cashierUser)),
          ],
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Cairo'),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    QuickAddProductSheet.show(context, barcode: '6221000111222');
                  },
                  child: const Text('Open Quick Add'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open sheet
      await tester.tap(find.text('Open Quick Add'));
      await tester.pumpAndSettle();

      // Header and prefilled barcode visible
      expect(find.text('إضافة سريعة لمنتج'), findsOneWidget);
      expect(find.text('6221000111222'), findsOneWidget);

      // Attempt to submit with empty inputs
      await tester.tap(find.text('إضافة وسحب للسلة'));
      await tester.pumpAndSettle();

      // Validations should trigger
      expect(find.text('يرجى كتابة اسم المنتج'), findsOneWidget);
      expect(find.text('يرجى إدخال سعر البيع'), findsOneWidget);
    });

    testWidgets('Successfully creates product and adds to cart', (tester) async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock),
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
          categoriesWithCountStreamProvider.overrideWith(
            (ref) => Stream.value(<CategoryWithCount>[]),
          ),
          currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(cashierUser)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Cairo'),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    QuickAddProductSheet.show(context, barcode: '622999888777');
                  },
                  child: const Text('Open Quick Add'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open sheet
      await tester.tap(find.text('Open Quick Add'));
      await tester.pumpAndSettle();

      // Fill in Name
      await tester.enterText(find.byType(TextFormField).at(0), 'عصير مانجو فريش');

      // Fill in Sell Price
      await tester.enterText(find.byType(TextFormField).at(1), '25.00');

      // Submit
      await tester.tap(find.text('إضافة وسحب للسلة'));
      await tester.pumpAndSettle();

      // Sheet should be popped
      expect(find.text('إضافة سريعة لمنتج'), findsNothing);

      // CartNotifier should now have 1 line with the new product
      final cart = container.read(cartNotifierProvider).cart;
      expect(cart.lines.length, 1);
      expect(cart.lines.first.productName, 'عصير مانجو فريش');
      expect(cart.lines.first.unitPrice.piasters, 2500);
      expect(cart.lines.first.barcode, '622999888777');
    });

    testWidgets('Shows permission error when cashier quick add is disabled', (tester) async {
      await settingsRepo.setBool(SettingsKeys.allowCashierQuickAdd, false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            categoriesWithCountStreamProvider.overrideWith(
              (ref) => Stream.value(<CategoryWithCount>[]),
            ),
            currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(cashierUser)),
          ],
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Cairo'),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    QuickAddProductSheet.show(context);
                  },
                  child: const Text('Open Quick Add'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open sheet
      await tester.tap(find.text('Open Quick Add'));
      await tester.pumpAndSettle();

      // Fill in inputs
      await tester.enterText(find.byType(TextFormField).at(0), 'منتج ممنوع');
      await tester.enterText(find.byType(TextFormField).at(1), '10.00');

      // Submit
      await tester.tap(find.text('إضافة وسحب للسلة'));
      await tester.pumpAndSettle();

      // Error message should appear in sheet
      expect(find.textContaining('خاصية الإضافة السريعة للكاشير غير مفعّلة'), findsOneWidget);
    });
  });
}
