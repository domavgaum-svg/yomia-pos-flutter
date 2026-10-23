import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/data/category_repository.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/data/unit_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/stock/data/stock_providers.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_service.dart';
import 'package:kashir_pos/features/stock/presentation/stock_overview_screen.dart';
import 'package:kashir_pos/features/stock/presentation/widgets/product_movements_sheet.dart';
import 'package:kashir_pos/features/stock/presentation/widgets/stock_adjustment_sheet.dart';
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
  late StockRepository stockRepo;
  late StockService stockService;
  late ProductRepository productRepo;
  late CategoryRepository categoryRepo;
  late UnitRepository unitRepo;
  late int defaultCategoryId;
  late int defaultUnitId;
  late User ownerUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db);
    auditService = AuditService(db: db, clock: clock);
    stockRepo = StockRepository(db: db, clock: clock);
    stockService = StockService(
      stockRepository: stockRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
    );
    productRepo = ProductRepository(db: db, clock: clock);
    categoryRepo = CategoryRepository(db: db, auditService: auditService);
    unitRepo = UnitRepository(db: db, auditService: auditService);

    final categories = await db.select(db.categories).get();
    defaultCategoryId = categories.first.id;

    final units = await db.select(db.units).get();
    defaultUnitId = units.first.id;

    final userId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-uuid-owner',
            name: 'أحمد المالك',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3]),
            pinSalt: Uint8List.fromList([4, 5, 6]),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(userId))).getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestWidget(Widget child) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        auditServiceProvider.overrideWithValue(auditService),
        stockRepositoryProvider.overrideWithValue(stockRepo),
        stockServiceProvider.overrideWithValue(stockService),
        productRepositoryProvider.overrideWithValue(productRepo),
        categoryRepositoryProvider.overrideWithValue(categoryRepo),
        unitRepositoryProvider.overrideWithValue(unitRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(ownerUser)),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('StockOverviewScreen renders KPI summary and product list', (tester) async {
    // Seed test products
    final p1Id = await productRepo.createProduct(
      ProductInput(
        name: 'شيبسي عائلي بالجبنة',
        categoryId: defaultCategoryId,
        unitId: defaultUnitId,
        sellPrice: 700,
        costPrice: 500,
        minStockMilli: 20000,
        trackStock: true,
      ),
      userId: ownerUser.id,
    );

    await stockService.recordOpeningStock(
      productId: p1Id,
      qtyMilli: 100000, // 100 units
      userId: ownerUser.id,
      userRole: UserRole.owner,
      unitCost: 500,
    );

    await tester.pumpWidget(buildTestWidget(const StockOverviewScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('المخزن وحركة البضاعة'), findsOneWidget);
    expect(find.text('إجمالي قيمة المخزن'), findsOneWidget);
    expect(find.text('شيبسي عائلي بالجبنة'), findsOneWidget);
    expect(find.text('100 قطعة'), findsOneWidget);

    // Verify filter chips exist
    expect(find.widgetWithText(FilterChip, 'الكل'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'نواقص المخزن'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'رصيد بالسالب'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'متوفر بالمخزن'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('StockAdjustmentSheet performs manual adjustment and updates stock', (tester) async {
    final pId = await productRepo.createProduct(
      ProductInput(
        name: 'لبن جهينة 1 لتر',
        categoryId: defaultCategoryId,
        unitId: defaultUnitId,
        sellPrice: 4200,
        costPrice: 3500,
        trackStock: true,
      ),
      userId: ownerUser.id,
    );

    await stockService.recordOpeningStock(
      productId: pId,
      qtyMilli: 10000, // 10 units
      userId: ownerUser.id,
      userRole: UserRole.owner,
    );

    await tester.pumpWidget(
      buildTestWidget(
        StockAdjustmentSheet(
          productId: pId,
          productName: 'لبن جهينة 1 لتر',
          unitName: 'قطعة',
          currentStockMilli: 10000,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('تسوية رصيد المخزن'), findsOneWidget);
    expect(find.text('الرصيد الحالي'), findsOneWidget);

    // Enter quantity: 5
    final qtyInput = find.widgetWithText(TextFormField, 'كمية التسوية *');
    await tester.enterText(qtyInput, '5');

    // Enter reason: جرد دوري
    final noteInput = find.widgetWithText(TextFormField, 'سبب الإجراء أو الملاحظة * (إلزامي)');
    await tester.enterText(noteInput, 'جرد دوري ومطابقة الرف');
    await tester.pump();

    // Confirm button
    final confirmButton = find.text('تأكيد تسوية الرصيد');
    await tester.tap(confirmButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Verify stock is now 10 + 5 = 15 units = 15,000 milli
    final currentStock = await stockService.getCurrentStock(pId);
    expect(currentStock, 15000);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('StockAdjustmentSheet damage mode records negative movement', (tester) async {
    final pId = await productRepo.createProduct(
      ProductInput(
        name: 'عصير برتقال بيتي',
        categoryId: defaultCategoryId,
        unitId: defaultUnitId,
        sellPrice: 1500,
        costPrice: 1000,
        trackStock: true,
      ),
      userId: ownerUser.id,
    );

    await stockService.recordOpeningStock(
      productId: pId,
      qtyMilli: 20000, // 20 units
      userId: ownerUser.id,
      userRole: UserRole.owner,
    );

    await tester.pumpWidget(
      buildTestWidget(
        StockAdjustmentSheet(
          productId: pId,
          productName: 'عصير برتقال بيتي',
          unitName: 'قطعة',
          currentStockMilli: 20000,
          initialMode: AdjustmentMode.damage,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('تسجيل تالف / هالك'), findsOneWidget);

    final qtyInput = find.widgetWithText(TextFormField, 'كمية التالف / الهالك *');
    await tester.enterText(qtyInput, '4');

    final noteInput = find.widgetWithText(TextFormField, 'سبب الإجراء أو الملاحظة * (إلزامي)');
    await tester.enterText(noteInput, 'عبوات منتهية الصلاحية');
    await tester.pump();

    final confirmButton = find.text('تأكيد تسجيل التالف');
    await tester.tap(confirmButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Stock should be 20 - 4 = 16 units = 16,000 milli
    final currentStock = await stockService.getCurrentStock(pId);
    expect(currentStock, 16000);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('ProductMovementsSheet displays movement history records', (tester) async {
    final pId = await productRepo.createProduct(
      ProductInput(
        name: 'صلصة طماطم هاينز',
        categoryId: defaultCategoryId,
        unitId: defaultUnitId,
        sellPrice: 2000,
        costPrice: 1400,
        trackStock: true,
      ),
      userId: ownerUser.id,
    );

    await stockService.recordOpeningStock(
      productId: pId,
      qtyMilli: 50000,
      userId: ownerUser.id,
      userRole: UserRole.owner,
      note: 'رصيد أول المدة',
    );

    await stockService.recordDamage(
      productId: pId,
      qtyMilli: 2000,
      note: 'كسر أثناء التفريغ',
      userId: ownerUser.id,
      userRole: UserRole.owner,
    );

    await tester.pumpWidget(
      buildTestWidget(
        ProductMovementsSheet(
          productId: pId,
          productName: 'صلصة طماطم هاينز',
          unitName: 'علبة',
          currentStockMilli: 48000,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('صلصة طماطم هاينز'), findsOneWidget);
    expect(find.text('رصيد افتتاحي'), findsOneWidget);
    expect(find.text('+50 علبة'), findsOneWidget);
    expect(find.text('تالف / هالك'), findsOneWidget);
    expect(find.text('-2 علبة'), findsOneWidget);
    expect(find.text('ملاحظة: كسر أثناء التفريغ'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
