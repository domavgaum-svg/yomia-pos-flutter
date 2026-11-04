import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/data/category_repository.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/data/unit_repository.dart';
import 'package:kashir_pos/features/stock/data/stock_providers.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';
import 'package:kashir_pos/features/stock/domain/models/stock_models.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_export_builder.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_service.dart';
import 'package:kashir_pos/features/stock/presentation/stock_overview_screen.dart';
import 'package:kashir_pos/features/stock/presentation/widgets/category_valuation_sheet.dart';
import 'package:kashir_pos/features/stock/presentation/widgets/product_movements_sheet.dart';
import 'package:kashir_pos/features/stock/presentation/widgets/stock_export_sheet.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

class _FakeCurrentUserNotifier extends CurrentUserNotifier {
  _FakeCurrentUserNotifier(this._user);
  final User? _user;

  @override
  User? build() => _user;
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late StockRepository stockRepo;
  late StockService stockService;
  late ProductRepository productRepo;
  late CategoryRepository categoryRepo;
  late UnitRepository unitRepo;
  late User testOwnerUser;
  late int defaultCategoryId;
  late int defaultUnitId;
  late int testProductId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    auditService = AuditService(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.suppliersEnabled, true);
    await settingsRepo.setBool(SettingsKeys.stockReceiptsEnabled, true);

    stockRepo = StockRepository(db: db, clock: clock);
    stockService = StockService(
      stockRepository: stockRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
    );
    productRepo = ProductRepository(db: db, clock: clock);
    categoryRepo = CategoryRepository(db: db, auditService: auditService);
    unitRepo = UnitRepository(db: db, auditService: auditService);

    final now = clock.now();
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'owner-uuid',
            name: 'المالك سامح',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            role: 'owner',
            createdAt: now,
            updatedAt: now,
          ),
        );
    testOwnerUser = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    final cat = (await db.select(db.categories).get()).first;
    defaultCategoryId = cat.id;

    final unit = (await db.select(db.units).get()).first;
    defaultUnitId = unit.id;

    testProductId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-p1',
            name: 'شيبسي عائلي جبنة',
            nameSearch: 'شيبسي عائلي جبنة',
            categoryId: drift.Value(defaultCategoryId),
            unitId: defaultUnitId,
            sellPrice: 1500, // 15.00 EGP
            costPrice: const drift.Value(1000), // 10.00 EGP
            minStockMilli: const drift.Value(10000), // min 10 units
            trackStock: const drift.Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );

    await db.into(db.productBarcodes).insert(
          ProductBarcodesCompanion.insert(
            productId: testProductId,
            barcode: '6221000111222',
            isPrimary: const drift.Value(true),
            createdAt: now,
          ),
        );
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  Widget createWidget(Widget child) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        stockRepositoryProvider.overrideWithValue(stockRepo),
        stockServiceProvider.overrideWithValue(stockService),
        productRepositoryProvider.overrideWithValue(productRepo),
        categoryRepositoryProvider.overrideWithValue(categoryRepo),
        unitRepositoryProvider.overrideWithValue(unitRepo),
        currentUserProvider.overrideWith(() => _FakeCurrentUserNotifier(testOwnerUser)),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ar'), Locale('en')],
        home: child,
      ),
    );
  }

  group('Warehouse Step 8.5 Domain & Query Tests', () {
    test('Running balance calculation on product movement ledger', () async {
      // 1. Opening +100 units (100,000 milli)
      await stockRepo.recordMovement(
        productId: testProductId,
        qtyMilli: 100000,
        type: 'opening',
        userId: testOwnerUser.id,
      );

      // 2. Sale -25 units (-25,000 milli)
      clock.advance(const Duration(minutes: 10));
      await stockRepo.recordMovement(
        productId: testProductId,
        qtyMilli: -25000,
        type: 'sale',
        userId: testOwnerUser.id,
      );

      // 3. Purchase receipt +50 units (+50,000 milli)
      clock.advance(const Duration(minutes: 10));
      await stockRepo.recordMovement(
        productId: testProductId,
        qtyMilli: 50000,
        type: 'purchase',
        userId: testOwnerUser.id,
      );

      // 4. Damage -2 units (-2,000 milli)
      clock.advance(const Duration(minutes: 10));
      await stockRepo.recordMovement(
        productId: testProductId,
        qtyMilli: -2000,
        type: 'damage',
        userId: testOwnerUser.id,
      );

      final movements = await stockRepo.getMovementsForProduct(testProductId);
      expect(movements.length, equals(4));

      // Movements returned newest first:
      // index 0: Damage (-2,000 milli), running balance should be 123,000 milli (123 units)
      expect(movements[0].movement.type, equals('damage'));
      expect(movements[0].movement.qtyMilli, equals(-2000));
      expect(movements[0].runningBalanceMilli, equals(123000));

      // index 1: Purchase (+50,000 milli), running balance should be 125,000 milli (125 units)
      expect(movements[1].movement.type, equals('purchase'));
      expect(movements[1].movement.qtyMilli, equals(50000));
      expect(movements[1].runningBalanceMilli, equals(125000));

      // index 2: Sale (-25,000 milli), running balance should be 75,000 milli (75 units)
      expect(movements[2].movement.type, equals('sale'));
      expect(movements[2].movement.qtyMilli, equals(-25000));
      expect(movements[2].runningBalanceMilli, equals(75000));

      // index 3: Opening (+100,000 milli), running balance should be 100,000 milli (100 units)
      expect(movements[3].movement.type, equals('opening'));
      expect(movements[3].movement.qtyMilli, equals(100000));
      expect(movements[3].runningBalanceMilli, equals(100000));
    });

    test('Category stock valuation query groups by category and computes value', () async {
      // Record stock for testProductId in defaultCategoryId:
      // 50 units * 10.00 EGP (1000 piasters) = 50,000 piasters (500.00 EGP)
      await stockRepo.recordMovement(
        productId: testProductId,
        qtyMilli: 50000,
        type: 'opening',
        userId: testOwnerUser.id,
      );

      final valuations = await stockRepo.watchCategoryStockValuations().first;
      expect(valuations.isNotEmpty, isTrue);

      final defaultCatValuation = valuations.firstWhere(
        (v) => v.categoryId == defaultCategoryId,
      );
      expect(defaultCatValuation.productsCount, equals(1));
      expect(defaultCatValuation.totalStockMilli, equals(50000));
      expect(defaultCatValuation.totalValuationPiasters, equals(50000));
    });

    test('StockExportBuilder generates valid CSV formatted with UTF-8 BOM', () async {
      final product = await (db.select(db.products)..where((p) => p.id.equals(testProductId))).getSingle();
      final unit = (await db.select(db.units).get()).first;
      final category = (await db.select(db.categories).get()).first;

      final item = StockItemDetail(
        product: product,
        unit: unit,
        category: category,
        stockMilli: 40000, // 40 units
        barcode: '6221000111222',
      );

      const builder = StockExportBuilder.csv();
      final csv = builder.buildCsv(items: [item], includeValuation: true);

      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv.contains('شيبسي عائلي جبنة'), isTrue);
      expect(csv.contains('6221000111222'), isTrue);
      expect(csv.contains('40.000'), isTrue);
      expect(csv.contains('10.00'), isTrue); // cost price
      expect(csv.contains('400.00'), isTrue); // valuation 40 * 10
    });
  });

  group('Warehouse Step 8.5 UI Tests', () {
    testWidgets('StockOverviewScreen renders export button and opens StockExportSheet', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget(const StockOverviewScreen()));
      await tester.pumpAndSettle();

      expect(find.text('المخزن وحركة البضاعة'), findsOneWidget);
      expect(find.byIcon(Icons.print_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.print_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(StockExportSheet), findsOneWidget);
      expect(find.text('تصدير وطباعة كشف المخزن'), findsOneWidget);
      expect(find.text('معاينة وطباعة A4'), findsOneWidget);
      expect(find.text('مشاركة PDF'), findsOneWidget);
      expect(find.text('تصدير كملف إكسل (CSV)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Tapping Total Valuation Card opens CategoryValuationSheet', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget(const StockOverviewScreen()));
      await tester.pumpAndSettle();

      expect(find.text('إجمالي قيمة المخزن'), findsOneWidget);

      await tester.tap(find.text('إجمالي قيمة المخزن'));
      await tester.pumpAndSettle();

      expect(find.byType(CategoryValuationSheet), findsOneWidget);
      expect(find.text('توزيع قيمة المخزون حسب الأقسام'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('ProductMovementsSheet renders running stock balance per movement', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await stockRepo.recordMovement(
        productId: testProductId,
        qtyMilli: 80000,
        type: 'opening',
        userId: testOwnerUser.id,
      );

      await tester.pumpWidget(
        createWidget(
          ProductMovementsSheet(
            productId: testProductId,
            productName: 'شيبسي عائلي جبنة',
            unitName: 'قطعة',
            currentStockMilli: 80000,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('شيبسي عائلي جبنة'), findsOneWidget);
      expect(find.text('الرصيد بعد الحركة: '), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
