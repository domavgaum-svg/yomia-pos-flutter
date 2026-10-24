import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/catalog/presentation/products_list_screen.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/product_form_sheet.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/quick_add_product_sheet.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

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
  late User ownerUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    final userId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'owner-uuid',
            name: 'أحمد التاجر',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3]),
            pinSalt: Uint8List.fromList([4, 5, 6]),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(userId))).getSingle();
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  Widget buildTestApp({required Widget child, EdgeInsets viewInsets = EdgeInsets.zero}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(ownerUser)),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: MediaQuery(
          data: MediaQueryData(viewInsets: viewInsets),
          child: Scaffold(body: child),
        ),
      ),
    );
  }

  group('Barcode Addition & Sheet Inset Fix Tests', () {
    testWidgets('ProductFormSheet pre-fills initialBarcode and displays camera scan buttons', (tester) async {
      const testBarcode = '6221234567890';

      await tester.pumpWidget(
        buildTestApp(
          child: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => ProductFormSheet.show(ctx, initialBarcode: testBarcode),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Check form sheet opened
      expect(find.byType(ProductFormSheet), findsOneWidget);

      // Verify the pre-filled barcode chip is present and selected as primary
      expect(find.text(testBarcode), findsOneWidget);

      // Verify camera scanning button exists
      expect(find.byIcon(Icons.qr_code_scanner), findsWidgets);

      // Dismiss sheet
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('QuickAddProductSheet renders without overflow when virtual keyboard is active', (tester) async {
      // Simulate virtual keyboard open with 320dp height inset
      await tester.pumpWidget(
        buildTestApp(
          viewInsets: const EdgeInsets.only(bottom: 320),
          child: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => QuickAddProductSheet.show(ctx, barcode: '8720182002518'),
              child: const Text('Open Quick Add'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Quick Add'));
      await tester.pumpAndSettle();

      // Verify QuickAddProductSheet is mounted
      expect(find.byType(QuickAddProductSheet), findsOneWidget);
      expect(find.text('إضافة سريعة لمنتج'), findsOneWidget);
      expect(find.text('8720182002518'), findsOneWidget);

      // Must have zero rendering exceptions / overflows!
      expect(tester.takeException(), isNull);

      // Dismiss sheet
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('ProductsListScreen has barcode scanner actions in AppBar and Search bar', (tester) async {
      await tester.pumpWidget(buildTestApp(child: const ProductsListScreen()));
      await tester.pumpAndSettle();

      // Scan barcode icon in AppBar and Search Bar
      final scannerIcons = find.byIcon(Icons.qr_code_scanner);
      expect(scannerIcons, findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });
}
