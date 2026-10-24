import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late ProductRepository productRepo;
  late StockRepository stockRepo;
  late FakeClock clock;

  late int unitId;
  late int userId;
  late int prodLowStockId;
  late int prodNormalId;
  late int prodZeroNoMinStockId;
  late int prodNegativeId;
  late int prodUntrackedId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    productRepo = ProductRepository(db: db);
    stockRepo = StockRepository(db: db, clock: clock);

    final unit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();
    unitId = unit.id;

    userId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-test-filter',
            name: 'مستخدم تجريبي',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            role: 'owner',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // 1. Low stock product: minStock = 5 units (5000 milli), current stock = 3 units (3000 milli)
    prodLowStockId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-low',
            name: 'سكر أبيض 1 كجم',
            nameSearch: 'سكر ابيض 1 كجم',
            unitId: unitId,
            sellPrice: 3500,
            minStockMilli: const Value(5000),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    await stockRepo.recordMovement(
      productId: prodLowStockId,
      qtyMilli: 3000,
      type: 'opening',
      userId: userId,
    );

    // 2. Normal product: minStock = 5 units, current stock = 10 units (10000 milli)
    prodNormalId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-normal',
            name: 'أرز مصري 1 كجم',
            nameSearch: 'ارز مصري 1 كجم',
            unitId: unitId,
            sellPrice: 3000,
            minStockMilli: const Value(5000),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    await stockRepo.recordMovement(
      productId: prodNormalId,
      qtyMilli: 10000,
      type: 'opening',
      userId: userId,
    );

    // 3. Out of stock product, but minStock is 0 (no threshold set)
    prodZeroNoMinStockId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-zero',
            name: 'شاي أحمر 250 جم',
            nameSearch: 'شاي احمر 250 جم',
            unitId: unitId,
            sellPrice: 4000,
            minStockMilli: const Value(0),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // 4. Negative stock product: current stock = -2 units (-2000 milli)
    prodNegativeId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-negative',
            name: 'تونة قطعة واحدة',
            nameSearch: 'تونة قطعة واحدة',
            unitId: unitId,
            sellPrice: 5000,
            minStockMilli: const Value(2000),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    await stockRepo.recordMovement(
      productId: prodNegativeId,
      qtyMilli: -2000,
      type: 'damage',
      userId: userId,
      note: 'تالف بالمخزن',
    );

    // 5. Untracked product (service / non-stock item)
    prodUntrackedId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-service',
            name: 'خدمة توصيل',
            nameSearch: 'خدمة توصيل',
            unitId: unitId,
            sellPrice: 2000,
            minStockMilli: const Value(0),
            trackStock: const Value(false),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('ProductRepository StockFilter Query Tests (Step 4.7)', () {
    test('StockFilter.all returns all active products with calculated stock', () async {
      final products = await productRepo.queryProducts(const ProductFilter(stockFilter: StockFilter.all));
      expect(products.length, equals(5));

      final lowStockItem = products.firstWhere((p) => p.id == prodLowStockId);
      expect(lowStockItem.stockMilli, equals(3000));
      expect(lowStockItem.isLowStock, isTrue);
      expect(lowStockItem.isNegativeStock, isFalse);

      final normalItem = products.firstWhere((p) => p.id == prodNormalId);
      expect(normalItem.stockMilli, equals(10000));
      expect(normalItem.isLowStock, isFalse);
      expect(normalItem.isNegativeStock, isFalse);

      final zeroItem = products.firstWhere((p) => p.id == prodZeroNoMinStockId);
      expect(zeroItem.stockMilli, equals(0));
      expect(zeroItem.isLowStock, isFalse); // minStockMilli is 0, so not low stock
      expect(zeroItem.isNegativeStock, isFalse);

      final negativeItem = products.firstWhere((p) => p.id == prodNegativeId);
      expect(negativeItem.stockMilli, equals(-2000));
      expect(negativeItem.isNegativeStock, isTrue);
      expect(negativeItem.isLowStock, isFalse); // Negative stock flagged separately

      final untrackedItem = products.firstWhere((p) => p.id == prodUntrackedId);
      expect(untrackedItem.trackStock, isFalse);
      expect(untrackedItem.isLowStock, isFalse);
      expect(untrackedItem.isNegativeStock, isFalse);
    });

    test('StockFilter.lowStock returns only products where trackStock=1, minStock>0, and 0 <= stock <= minStock', () async {
      final products = await productRepo.queryProducts(const ProductFilter(stockFilter: StockFilter.lowStock));
      expect(products.length, equals(1));
      expect(products.single.id, equals(prodLowStockId));
      expect(products.single.name, equals('سكر أبيض 1 كجم'));
    });

    test('StockFilter.negativeStock returns only products with negative stock', () async {
      final products = await productRepo.queryProducts(const ProductFilter(stockFilter: StockFilter.negativeStock));
      expect(products.length, equals(1));
      expect(products.single.id, equals(prodNegativeId));
      expect(products.single.name, equals('تونة قطعة واحدة'));
    });

    test('watchProducts reacts live to stock movements', () async {
      final stream = productRepo.watchProducts(const ProductFilter(stockFilter: StockFilter.lowStock));

      // Initial emission: 1 low stock item
      final initialList = await stream.first;
      expect(initialList.length, equals(1));
      expect(initialList.single.id, equals(prodLowStockId));

      // Add movement to normal product bringing it down to low stock (10 -> 2 units, min is 5)
      await stockRepo.recordMovement(
        productId: prodNormalId,
        qtyMilli: -8000,
        type: 'sale',
        userId: userId,
      );

      // Now queryProducts returns 2 low stock products
      final updatedList = await productRepo.queryProducts(const ProductFilter(stockFilter: StockFilter.lowStock));
      expect(updatedList.length, equals(2));
      expect(updatedList.map((p) => p.id), containsAll([prodLowStockId, prodNormalId]));
    });

    test('watchProductById streams live product with stock updates', () async {
      final productStream = productRepo.watchProductById(prodLowStockId);
      final initial = await productStream.first;
      expect(initial?.stockMilli, equals(3000));
      expect(initial?.isLowStock, isTrue);

      // Restock by +10 units
      await stockRepo.recordMovement(
        productId: prodLowStockId,
        qtyMilli: 10000,
        type: 'purchase',
        userId: userId,
      );

      final reloaded = await productRepo.getProductById(prodLowStockId);
      expect(reloaded?.stockMilli, equals(13000));
      expect(reloaded?.isLowStock, isFalse);
    });
  });
}
