import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';
import 'package:kashir_pos/features/stock/domain/models/stock_models.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late StockRepository stockRepo;
  late StockService stockService;
  late ProductRepository productRepo;
  late int defaultCategoryId;
  late int defaultUnitId;
  late int testUserId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 12, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    stockRepo = StockRepository(db: db, clock: clock);
    stockService = StockService(
      stockRepository: stockRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
    );
    productRepo = ProductRepository(db: db, clock: clock);

    final categories = await db.select(db.categories).get();
    defaultCategoryId = categories.first.id;

    final units = await db.select(db.units).get();
    defaultUnitId = units.first.id;

    testUserId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-uuid-test-1',
            name: 'أحمد المالك',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3]),
            pinSalt: Uint8List.fromList([4, 5, 6]),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('F4 Fixture — Stock calculations & movements', () {
    test('Product P: opening +100, manual adjustment +50, damage -3 -> stock 147 and valuation 735.00 EGP',
        () async {
      // Create Product P: unit قطعة, cost 5.00 EGP = 500 piasters, price 7.00 EGP = 700 piasters
      final pId = await productRepo.createProduct(
        ProductInput(
          name: 'شيبسي عائلي بالجبنة المتبلة',
          categoryId: defaultCategoryId,
          unitId: defaultUnitId,
          sellPrice: 700,
          costPrice: 500,
          minStockMilli: 20000, // 20 units min stock threshold
          trackStock: true,
        ),
        userId: testUserId,
      );

      // Initial stock should be 0
      expect(await stockService.getCurrentStock(pId), 0);

      // 1. Opening stock +100 units = 100,000 milli
      final m1 = await stockService.recordOpeningStock(
        productId: pId,
        qtyMilli: 100000,
        userId: testUserId,
        userRole: UserRole.manager,
        unitCost: 500,
        note: 'رصيد افتتاحي عند بدء التشغيل',
      );
      expect(m1.type, 'opening');
      expect(m1.qtyMilli, 100000);
      expect(await stockService.getCurrentStock(pId), 100000);

      // 2. Manual adjustment +50 units = 50,000 milli
      final m2 = await stockService.recordManualAdjustment(
        productId: pId,
        deltaQtyMilli: 50000,
        note: 'إضافة تسوية بضاعة مورد دون فاتورة',
        userId: testUserId,
        userRole: UserRole.owner,
        unitCost: 500,
      );
      expect(m2.type, 'manual_adjustment');
      expect(m2.qtyMilli, 50000);
      expect(await stockService.getCurrentStock(pId), 150000); // 150 units

      // 3. Damage -3 units = 3,000 milli
      final m3 = await stockService.recordDamage(
        productId: pId,
        qtyMilli: 3000,
        note: 'أكياس ممزقة أثناء النقل والتفريغ',
        userId: testUserId,
        userRole: UserRole.manager,
        unitCost: 500,
      );
      expect(m3.type, 'damage');
      expect(m3.qtyMilli, -3000);
      expect(await stockService.getCurrentStock(pId), 147000); // 147 units

      // 4. Check Valuation = (147,000 * 500) / 1000 = 73,500 piasters = 735.00 EGP
      final summary = await stockService.getStockSummary();
      expect(summary.totalTrackedProducts, 1);
      expect(summary.totalValuationPiasters, 73500);
      expect(summary.lowStockCount, 0); // 147 > min 20
      expect(summary.negativeStockCount, 0);
      expect(summary.productsWithoutCostCount, 0);

      // 5. Verify movements history
      final history = await stockService.getMovementsForProduct(pId);
      expect(history.length, 3);
      expect(history[0].movement.id, m3.id);
      expect(history[0].type, StockMovementType.damage);
      expect(history[0].isPositive, isFalse);
      expect(history[0].movement.note, 'أكياس ممزقة أثناء النقل والتفريغ');

      expect(history[1].movement.id, m2.id);
      expect(history[1].type, StockMovementType.manualAdjustment);
      expect(history[1].isPositive, isTrue);

      expect(history[2].movement.id, m1.id);
      expect(history[2].type, StockMovementType.opening);
    });

    test('Low-stock and negative stock detection', () async {
      // Product with low stock: min = 10 units (10,000), stock = 8 units (8,000)
      final lowProdId = await productRepo.createProduct(
        ProductInput(
          name: 'زيت عباد الشمس 1 لتر',
          categoryId: defaultCategoryId,
          unitId: defaultUnitId,
          sellPrice: 6500,
          costPrice: 5000,
          minStockMilli: 10000,
          trackStock: true,
        ),
        userId: testUserId,
      );
      await stockService.recordOpeningStock(
        productId: lowProdId,
        qtyMilli: 8000,
        userId: testUserId,
        userRole: UserRole.manager,
      );

      // Product with negative stock: stock = -2 units (-2,000)
      final negProdId = await productRepo.createProduct(
        ProductInput(
          name: 'سكر أبيض ناعم 1 كجم',
          categoryId: defaultCategoryId,
          unitId: defaultUnitId,
          sellPrice: 3500,
          costPrice: 3000,
          minStockMilli: 5000,
          trackStock: true,
        ),
        userId: testUserId,
      );
      await stockService.recordDamage(
        productId: negProdId,
        qtyMilli: 2000,
        note: 'رصيد سالب تجريبي',
        userId: testUserId,
        userRole: UserRole.owner,
      );

      final summary = await stockService.getStockSummary();
      expect(summary.lowStockCount, 1);
      expect(summary.negativeStockCount, 1);

      // Verify filtered query returns low stock items
      final lowItems = await stockService.queryStockItems(
        filter: StockOverviewFilter.lowStock,
      );
      expect(lowItems.any((i) => i.product.id == lowProdId), isTrue);
      expect(lowItems.any((i) => i.product.id == negProdId), isFalse);

      // Verify filtered query returns negative stock items
      final negItems = await stockService.queryStockItems(
        filter: StockOverviewFilter.negativeStock,
      );
      expect(negItems.any((i) => i.product.id == negProdId), isTrue);
      expect(negItems.any((i) => i.product.id == lowProdId), isFalse);
    });
  });

  group('Permissions & validations', () {
    late int testProductId;

    setUp(() async {
      testProductId = await productRepo.createProduct(
        ProductInput(
          name: 'منتج تجريبي للصلاحيات',
          categoryId: defaultCategoryId,
          unitId: defaultUnitId,
          sellPrice: 1000,
          costPrice: 800,
        ),
        userId: testUserId,
      );
    });

    test('Cashier is forbidden from performing stock movements', () async {
      expect(
        () => stockService.recordOpeningStock(
          productId: testProductId,
          qtyMilli: 10000,
          userId: testUserId,
          userRole: UserRole.cashier,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      expect(
        () => stockService.recordManualAdjustment(
          productId: testProductId,
          deltaQtyMilli: 5000,
          note: 'تسوية كاشير',
          userId: testUserId,
          userRole: UserRole.cashier,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      expect(
        () => stockService.recordDamage(
          productId: testProductId,
          qtyMilli: 2000,
          note: 'تالف كاشير',
          userId: testUserId,
          userRole: UserRole.cashier,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('Adjustment and damage require a non-empty note', () async {
      expect(
        () => stockService.recordManualAdjustment(
          productId: testProductId,
          deltaQtyMilli: 5000,
          note: '   ',
          userId: testUserId,
          userRole: UserRole.manager,
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => stockService.recordDamage(
          productId: testProductId,
          qtyMilli: 2000,
          note: '',
          userId: testUserId,
          userRole: UserRole.owner,
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Zero or invalid quantities are rejected', () async {
      expect(
        () => stockService.recordManualAdjustment(
          productId: testProductId,
          deltaQtyMilli: 0,
          note: 'تسوية بصفر',
          userId: testUserId,
          userRole: UserRole.manager,
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => stockService.recordDamage(
          productId: testProductId,
          qtyMilli: 0,
          note: 'تالف بصفر',
          userId: testUserId,
          userRole: UserRole.owner,
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => stockService.recordOpeningStock(
          productId: testProductId,
          qtyMilli: -5000,
          userId: testUserId,
          userRole: UserRole.manager,
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
