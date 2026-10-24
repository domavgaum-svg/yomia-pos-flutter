import 'package:drift/drift.dart' hide isNull;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_providers.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/sales/data/sales_providers.dart';
import 'package:kashir_pos/features/sales/presentation/sale_screen.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/cart_item_tile.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/cart_totals_bar.dart';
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
  late AuditService auditService;
  late int unitId;
  late int productId1;
  late User testUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    auditService = AuditService(db: db, clock: clock);

    final userId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-sale-1',
            name: 'كاشير اختبار',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            role: 'cashier',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    testUser = await (db.select(db.users)..where((u) => u.id.equals(userId))).getSingle();

    final unit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();
    unitId = unit.id;

    productId1 = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-1',
            name: 'زيت ذرة 1 لتر',
            nameSearch: 'زيت ذرة 1 لتر',
            unitId: unitId,
            sellPrice: 7500, // 75.00 EGP
            costPrice: const Value(6000),
            minStockMilli: const Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    await db.into(db.productBarcodes).insert(
          ProductBarcodesCompanion.insert(
            productId: productId1,
            barcode: '6221111222233',
            createdAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        auditServiceProvider.overrideWithValue(auditService),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testUser)),
        heldCartsStreamProvider.overrideWith((ref) => Stream.value(<HeldCart>[])),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: [Locale('ar'), Locale('en')],
        home: SaleScreen(),
      ),
    );
  }

  group('SaleScreen Widget Tests', () {
    testWidgets('Renders empty state initially', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      expect(find.text('نقطة البيع'), findsOneWidget);
      expect(find.text('السلة فارغة'), findsOneWidget);
      expect(find.text('امسح باركود المنتج أو اضغط للبحث والإضافة'), findsOneWidget);
      expect(find.byType(CartTotalsBar), findsOneWidget);
    });

    testWidgets('Scanning item displays CartItemTile and updates totals', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      // Scan barcode through notifier
      final element = tester.element(find.byType(SaleScreen));
      final container = ProviderScope.containerOf(element);
      await container.read(cartNotifierProvider.notifier).scanBarcode('6221111222233');

      await tester.pumpAndSettle();

      expect(find.text('السلة فارغة'), findsNothing);
      expect(find.byType(CartItemTile), findsOneWidget);
      expect(find.text('زيت ذرة 1 لتر'), findsOneWidget);

      // Verify Pay button updated
      expect(find.textContaining('75.00'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Tapping stepper increments and decrements quantity', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(SaleScreen));
      final container = ProviderScope.containerOf(element);
      await container.read(cartNotifierProvider.notifier).scanBarcode('6221111222233');
      await tester.pumpAndSettle();

      expect(find.text('1'), findsOneWidget);

      // Tap + button
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.text('2'), findsOneWidget);
      expect(find.textContaining('150.00'), findsWidgets);

      // Tap - button
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pumpAndSettle();

      expect(find.text('1'), findsOneWidget);
      expect(find.textContaining('75.00'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Scanning unknown barcode shows dialog', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(SaleScreen));
      final container = ProviderScope.containerOf(element);
      await container.read(cartNotifierProvider.notifier).scanBarcode('999888777');
      await tester.pumpAndSettle();

      expect(find.text('باركود غير مسجل'), findsOneWidget);
      expect(find.textContaining('999888777'), findsOneWidget);
      expect(find.text('إلغاء'), findsOneWidget);
      expect(find.text('إضافة منتج جديد'), findsOneWidget);

      // Dismiss dialog
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();

      expect(find.text('باركود غير مسجل'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Tapping search button opens ProductSearchSheet', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('بحث بالاسم أو الكود'));
      await tester.pumpAndSettle();

      expect(find.text('ابحث باسم المنتج أو الباركود...'), findsOneWidget);
      expect(find.text('زيت ذرة 1 لتر'), findsOneWidget);

      // Select the product
      await tester.tap(find.text('زيت ذرة 1 لتر'));
      await tester.pumpAndSettle();

      expect(find.byType(CartItemTile), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('1.3x text scale factor with long Arabic product name renders without overflow', (tester) async {
      tester.view.physicalSize = const Size(400 * 3, 800 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            textScaler: TextScaler.linear(1.3),
            size: Size(400, 800),
          ),
          child: buildTestApp(),
        ),
      );
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(SaleScreen));
      final container = ProviderScope.containerOf(element);
      await container.read(cartNotifierProvider.notifier).scanBarcode('6221111222233');
      await tester.pumpAndSettle();

      expect(find.byType(CartItemTile), findsOneWidget);
      expect(find.byType(CartTotalsBar), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
