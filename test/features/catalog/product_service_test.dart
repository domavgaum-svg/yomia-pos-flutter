import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/catalog/domain/services/product_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late ProductRepository productRepo;
  late ProductService productService;
  late int defaultUserId;
  late int defaultUnitId;
  late int defaultCategoryId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    productRepo = ProductRepository(db: db, clock: clock);
    productService = ProductService(
      productRepository: productRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
    );

    // Insert a test user
    defaultUserId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-uuid-1',
            name: 'مالك المحل',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3]),
            pinSalt: Uint8List.fromList([4, 5, 6]),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Units are seeded in schema v1 (piece = 1)
    final units = await db.select(db.units).get();
    defaultUnitId = units.first.id;

    // Categories are seeded in schema v1 (عام = 1)
    final categories = await db.select(db.categories).get();
    defaultCategoryId = categories.first.id;
  });

  tearDown(() async {
    await db.close();
  });

  group('ProductService CRUD & Business Rules Tests', () {
    test('Create product with barcodes, opening stock, and audit log', () async {
      final input = ProductInput(
        name: 'شاي العروسة 250 جم',
        unitId: defaultUnitId,
        categoryId: defaultCategoryId,
        costPrice: 4500, // 45.00 EGP
        sellPrice: 5000, // 50.00 EGP
        minStockMilli: 5000, // 5 units min stock
        openingStockMilli: 20000, // 20 units opening stock
        barcodes: const ['6221234567890', '00123456789'],
        primaryBarcode: '6221234567890',
      );

      final product = await productService.createProduct(
        input,
        userId: defaultUserId,
        userRole: UserRole.owner,
      );

      expect(product.id, isPositive);
      expect(product.name, 'شاي العروسة 250 جم');
      expect(product.sellPrice, 5000);
      expect(product.costPrice, 4500);
      expect(product.stockMilli, 20000); // derived stock matches opening stock
      expect(product.barcodes.length, 2);
      expect(product.primaryBarcodeString, '6221234567890');

      // Verify audit log
      final logs = await (db.select(db.auditLogs)..where((l) => l.action.equals('product.create'))).get();
      expect(logs.length, 1);
      expect(logs.first.entityId, product.id);

      // Verify stock movement
      final movements = await (db.select(db.stockMovements)..where((m) => m.productId.equals(product.id))).get();
      expect(movements.length, 1);
      expect(movements.first.type, 'opening');
      expect(movements.first.qtyMilli, 20000);
      expect(movements.first.unitCost, 4500);
    });

    test('Duplicate barcode across products is rejected with owning product name', () async {
      // 1. Create first product with barcode
      await productService.createProduct(
        ProductInput(
          name: 'شاي ليبتون 100 فتلة',
          unitId: defaultUnitId,
          sellPrice: 6500,
          barcodes: const ['6220000111222'],
        ),
        userId: defaultUserId,
      );

      // 2. Try creating second product with the same barcode
      expect(
        () => productService.createProduct(
          ProductInput(
            name: 'شاي أحمد 100 فتلة',
            unitId: defaultUnitId,
            sellPrice: 6000,
            barcodes: const ['6220000111222'],
          ),
          userId: defaultUserId,
        ),
        throwsA(
          isA<DuplicateBarcodeException>()
              .having((e) => e.barcode, 'barcode', '6220000111222')
              .having((e) => e.owningProductName, 'owningProductName', 'شاي ليبتون 100 فتلة'),
        ),
      );
    });

    test('Duplicate barcode from product_packages is rejected', () async {
      // 1. Create product
      final p1 = await productService.createProduct(
        ProductInput(
          name: 'بيبسي كانز 330 مل',
          unitId: defaultUnitId,
          sellPrice: 1000,
        ),
        userId: defaultUserId,
      );

      // 2. Insert package with barcode directly into product_packages
      await db.into(db.productPackages).insert(
            ProductPackagesCompanion.insert(
              productId: p1.id,
              name: 'كرتونة 24 كانز',
              factorMilli: 24000,
              barcode: const drift.Value('6229999888777'),
            ),
          );

      // 3. Try to assign the package barcode to a new product
      expect(
        () => productService.createProduct(
          ProductInput(
            name: 'كوكاكولا كانز',
            unitId: defaultUnitId,
            sellPrice: 1000,
            barcodes: const ['6229999888777'],
          ),
          userId: defaultUserId,
        ),
        throwsA(
          isA<DuplicateBarcodeException>()
              .having((e) => e.barcode, 'barcode', '6229999888777')
              .having((e) => e.owningProductName, 'owningProductName', 'بيبسي كانز 330 مل'),
        ),
      );
    });

    test('Price change generates product.price_change audit log', () async {
      final product = await productService.createProduct(
        ProductInput(
          name: 'سكر أبيض 1 كجم',
          unitId: defaultUnitId,
          costPrice: 2500,
          sellPrice: 3000,
        ),
        userId: defaultUserId,
      );

      // Update price from 30.00 to 35.00
      await productService.updateProduct(
        product.id,
        ProductInput(
          name: 'سكر أبيض 1 كجم',
          unitId: defaultUnitId,
          costPrice: 2500,
          sellPrice: 3500,
        ),
        userId: defaultUserId,
      );

      final priceChangeLogs = await (db.select(db.auditLogs)
            ..where((l) => l.action.equals('product.price_change')))
          .get();

      expect(priceChangeLogs.length, 1);
      final log = priceChangeLogs.first;
      expect(log.details, contains('"old_sell_price":3000'));
      expect(log.details, contains('"new_sell_price":3500'));
    });

    test('Product rename updates name_search in sync', () async {
      final product = await productService.createProduct(
        ProductInput(
          name: 'أَحمد شاي أسود',
          unitId: defaultUnitId,
          sellPrice: 2000,
        ),
        userId: defaultUserId,
      );

      // Search using normalized variant
      var results = await productRepo.queryProducts(const ProductFilter(query: 'احمد'));
      expect(results.length, 1);
      expect(results.first.id, product.id);

      // Rename to something completely different
      await productService.updateProduct(
        product.id,
        ProductInput(
          name: 'قهوة بن العميد 200 جرام',
          unitId: defaultUnitId,
          sellPrice: 8500,
        ),
        userId: defaultUserId,
      );

      // Old search returns nothing
      results = await productRepo.queryProducts(const ProductFilter(query: 'احمد'));
      expect(results, isEmpty);

      // New search returns product
      results = await productRepo.queryProducts(const ProductFilter(query: 'العميد'));
      expect(results.length, 1);
      expect(results.first.name, 'قهوة بن العميد 200 جرام');
    });

    test('Deactivate and activate product updates active status and logs audit', () async {
      final product = await productService.createProduct(
        ProductInput(
          name: 'عصير تفاح 1 لتر',
          unitId: defaultUnitId,
          sellPrice: 1500,
        ),
        userId: defaultUserId,
      );

      expect(product.isActive, isTrue);

      // Deactivate
      await productService.deactivateProduct(product.id, userId: defaultUserId);
      var fetched = await productRepo.getProductById(product.id);
      expect(fetched!.isActive, isFalse);

      var logs = await (db.select(db.auditLogs)
            ..where((l) => l.action.equals('product.deactivate')))
          .get();
      expect(logs.length, 1);

      // Activate
      await productService.activateProduct(product.id, userId: defaultUserId);
      fetched = await productRepo.getProductById(product.id);
      expect(fetched!.isActive, isTrue);

      logs = await (db.select(db.auditLogs)
            ..where((l) => l.action.equals('product.activate')))
          .get();
      expect(logs.length, 1);
    });

    test('Quick-add API creates product with barcode and returns details', () async {
      final product = await productService.quickAddProduct(
        name: 'شيبسي عائلي بالجبنة',
        sellPrice: 1500,
        costPrice: 1200,
        barcode: '6224000112233',
        unitId: defaultUnitId,
        openingStockMilli: 10000,
        userId: defaultUserId,
      );

      expect(product.name, 'شيبسي عائلي بالجبنة');
      expect(product.sellPrice, 1500);
      expect(product.primaryBarcodeString, '6224000112233');
      expect(product.stockMilli, 10000);
    });
  });

  group('Product Queries, Filters & Pagination', () {
    setUp(() async {
      // Seed 5 distinct products for query testing
      await productService.createProduct(
        ProductInput(
          name: 'مياه معدنية إيفال 600 مل',
          unitId: defaultUnitId,
          categoryId: defaultCategoryId,
          sellPrice: 500,
          minStockMilli: 10000,
          openingStockMilli: 5000, // low stock (5 <= 10)
          barcodes: const ['6220000000001'],
        ),
        userId: defaultUserId,
      );

      await productService.createProduct(
        ProductInput(
          name: 'مياه معدنية بركة 1.5 لتر',
          unitId: defaultUnitId,
          categoryId: defaultCategoryId,
          sellPrice: 800,
          minStockMilli: 5000,
          openingStockMilli: 20000, // healthy stock (20 > 5)
          barcodes: const ['6220000000002'],
        ),
        userId: defaultUserId,
      );

      // Create a product with negative stock
      final negProd = await productService.createProduct(
        ProductInput(
          name: 'لبن جهينة 1 لتر',
          unitId: defaultUnitId,
          sellPrice: 4200,
          minStockMilli: 5000,
        ),
        userId: defaultUserId,
      );
      // Insert a sale movement to make it negative (-3)
      await db.into(db.stockMovements).insert(
            StockMovementsCompanion.insert(
              uuid: 'neg-movement',
              productId: negProd.id,
              qtyMilli: -3000,
              type: 'sale',
              userId: defaultUserId,
              createdAt: clock.now(),
            ),
          );

      // Inactive product
      final inactProd = await productService.createProduct(
        ProductInput(
          name: 'صنف متوقف قديم',
          unitId: defaultUnitId,
          sellPrice: 100,
        ),
        userId: defaultUserId,
      );
      await productService.deactivateProduct(inactProd.id, userId: defaultUserId);
    });

    test('Filter by query matches Arabic text variations & barcode prefix', () async {
      // Arabic search: "مياه معدنيه" matches "مياه معدنية"
      final textResults = await productRepo.queryProducts(
        const ProductFilter(query: 'مياه معدنيه'),
      );
      expect(textResults.length, 2);

      // Barcode lookup exact
      final barcodeResults = await productRepo.queryProducts(
        const ProductFilter(query: '6220000000001'),
      );
      expect(barcodeResults.length, 1);
      expect(barcodeResults.first.name, 'مياه معدنية إيفال 600 مل');
    });

    test('Filter by stock status: lowStock, negativeStock, inactive', () async {
      // Low stock
      final lowStock = await productRepo.queryProducts(
        const ProductFilter(stockFilter: StockFilter.lowStock),
      );
      expect(lowStock.any((p) => p.name.contains('إيفال')), isTrue);

      // Negative stock
      final negStock = await productRepo.queryProducts(
        const ProductFilter(stockFilter: StockFilter.negativeStock),
      );
      expect(negStock.length, 1);
      expect(negStock.first.name, 'لبن جهينة 1 لتر');

      // Inactive
      final inactive = await productRepo.queryProducts(
        const ProductFilter(stockFilter: StockFilter.inactive),
      );
      expect(inactive.length, 1);
      expect(inactive.first.name, 'صنف متوقف قديم');
    });

    test('Pagination works with limit and offset', () async {
      final page1 = await productRepo.queryProducts(
        const ProductFilter(limit: 2, offset: 0),
      );
      expect(page1.length, 2);

      final page2 = await productRepo.queryProducts(
        const ProductFilter(limit: 2, offset: 2),
      );
      expect(page2.length, 1); // 3 active products total

      expect(page1.first.id != page2.first.id, isTrue);
    });
  });

  group('Performance Sanity Check (5,000 Products)', () {
    test('Seeding 5k products and querying by search takes < 200 ms', () async {
      // Bulk insert 5,000 products in one transaction
      await db.transaction(() async {
        final now = clock.now();
        final companions = <ProductsCompanion>[];
        for (var i = 1; i <= 5000; i++) {
          companions.add(
            ProductsCompanion.insert(
              uuid: 'prod-uuid-$i',
              name: 'منتج تجريبي رقم $i',
              nameSearch: 'منتج تجريبي رقم $i',
              unitId: defaultUnitId,
              costPrice: drift.Value(1000 + i),
              sellPrice: 1500 + i,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
        await db.batch((batch) {
          batch.insertAll(db.products, companions);
        });
      });

      expect(await db.select(db.products).get().then((l) => l.length), greaterThanOrEqualTo(5000));

      // Measure search query execution
      final searchWatch = Stopwatch()..start();
      final results = await productRepo.queryProducts(
        const ProductFilter(query: 'منتج تجريبي رقم 4999'),
      );
      searchWatch.stop();

      expect(results.length, 1);
      expect(results.first.name, 'منتج تجريبي رقم 4999');

      // Acceptance criterion: Search < 200 ms
      expect(
        searchWatch.elapsedMilliseconds,
        lessThan(200),
        reason: 'Search in 5k products must be < 200 ms (took ${searchWatch.elapsedMilliseconds} ms)',
      );
    });
  });

  group('ProductService quickCreate Tests', () {
    test('Successfully quick-creates product with prefilled barcode and audits', () async {
      const input = QuickProductInput(
        name: 'شوكولاتة جلاكسي',
        sellPrice: 3500, // 35.00 EGP
        barcode: '6221234567890',
        costPrice: 2500,
        openingStockMilli: 5000, // 5 pieces
      );

      final created = await productService.quickCreate(
        input,
        userId: defaultUserId,
        userRole: UserRole.manager,
      );

      expect(created.name, 'شوكولاتة جلاكسي');
      expect(created.sellPrice, 3500);
      expect(created.costPrice, 2500);
      expect(created.barcodes.length, 1);
      expect(created.barcodes.first.barcode, '6221234567890');
      expect(created.unit.name, 'قطعة');
      expect(created.category?.name, 'عام');
      expect(created.stockMilli, 5000);

      // Verify audit log
      final auditLogs = await db.select(db.auditLogs).get();
      expect(auditLogs.any((a) => a.action == 'product.quick_create'), isTrue);
    });

    test('Cashier allowed when allowCashierQuickAdd is true', () async {
      final input = const QuickProductInput(
        name: 'شيبسي عائلي',
        sellPrice: 1500,
      );

      final created = await productService.quickCreate(
        input,
        userId: defaultUserId,
        userRole: UserRole.cashier,
        allowCashierQuickAdd: true,
      );

      expect(created.name, 'شيبسي عائلي');
    });

    test('Cashier blocked when allowCashierQuickAdd is false', () async {
      final input = const QuickProductInput(
        name: 'شيبسي عائلي',
        sellPrice: 1500,
      );

      expect(
        () => productService.quickCreate(
          input,
          userId: defaultUserId,
          userRole: UserRole.cashier,
          allowCashierQuickAdd: false,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('Manager allowed even when allowCashierQuickAdd is false', () async {
      final input = const QuickProductInput(
        name: 'عصير برتقال',
        sellPrice: 1200,
      );

      final created = await productService.quickCreate(
        input,
        userId: defaultUserId,
        userRole: UserRole.manager,
        allowCashierQuickAdd: false,
      );

      expect(created.name, 'عصير برتقال');
    });

    test('Validation: empty name or zero price throws ValidationException', () async {
      expect(
        () => productService.quickCreate(
          const QuickProductInput(name: '   ', sellPrice: 1000),
          userId: defaultUserId,
          userRole: UserRole.manager,
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => productService.quickCreate(
          const QuickProductInput(name: 'بيبسي', sellPrice: 0),
          userId: defaultUserId,
          userRole: UserRole.manager,
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Duplicate barcode throws DuplicateBarcodeException', () async {
      // First quickCreate
      await productService.quickCreate(
        const QuickProductInput(name: 'منتج أ', sellPrice: 1000, barcode: '111222333'),
        userId: defaultUserId,
        userRole: UserRole.manager,
      );

      // Second with same barcode
      expect(
        () => productService.quickCreate(
          const QuickProductInput(name: 'منتج ب', sellPrice: 2000, barcode: '111222333'),
          userId: defaultUserId,
          userRole: UserRole.manager,
        ),
        throwsA(isA<DuplicateBarcodeException>()),
      );
    });
  });
}
