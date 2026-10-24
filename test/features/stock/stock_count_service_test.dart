import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/stock/data/stock_count_repository.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';
import 'package:kashir_pos/features/stock/domain/models/stock_count_models.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_count_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late CounterService counterService;
  late StockRepository stockRepo;
  late StockCountRepository countRepo;
  late StockCountService countService;

  late int ownerId;
  late int managerId;
  late int cashierId;
  late int unitId;
  late int productPId;
  late int productQId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 10, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    counterService = CounterService(db);
    stockRepo = StockRepository(db: db, clock: clock);
    countRepo = StockCountRepository(db: db, auditService: auditService, clock: clock);
    countService = StockCountService(
      countRepo: countRepo,
      counterService: counterService,
      permissionService: const PermissionService(),
      clock: clock,
    );

    // Users
    ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'u-owner',
            name: 'أحمد المالك',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    managerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'u-manager',
            name: 'علي المدير',
            role: 'manager',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'u-cashier',
            name: 'محمود كاشير',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    final units = await db.select(db.units).get();
    unitId = units.first.id;

    // Product P (base cost 5.00 EGP = 500 piasters, sell price 800)
    productPId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-p',
            name: 'منتج ب (P)',
            nameSearch: 'منتج ب',
            unitId: unitId,
            costPrice: const drift.Value(500),
            sellPrice: 800,
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Product Q (for uncounted test)
    productQId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-q',
            name: 'منتج كيو (Q)',
            nameSearch: 'منتج كيو',
            unitId: unitId,
            costPrice: const drift.Value(1000),
            sellPrice: 1500,
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('Numeric Fixture F4 — Stock Count Delta Logic', () {
    test('Preserves sales that occur after count snapshot per F4', () async {
      // Step 1: Opening +100 units
      await stockRepo.recordMovement(
        productId: productPId,
        qtyMilli: 100000, // 100 units
        type: 'opening',
        userId: ownerId,
      );
      expect(await countRepo.getCurrentStockMilli(productPId), 100000);

      // Step 2: Receipt (purchase) +50 units -> stock 150
      await stockRepo.recordMovement(
        productId: productPId,
        qtyMilli: 50000, // 50 units
        type: 'purchase',
        userId: ownerId,
      );
      expect(await countRepo.getCurrentStockMilli(productPId), 150000);

      // Step 3: Sale -3 units -> stock 147
      await stockRepo.recordMovement(
        productId: productPId,
        qtyMilli: -3000, // -3 units
        type: 'sale',
        userId: cashierId,
      );
      expect(await countRepo.getCurrentStockMilli(productPId), 147000);

      // Step 4: Start Count: scan P -> system_at_count = 147, counted = 145
      final count = await countService.startCount(
        userId: managerId,
        userRole: UserRole.manager,
        scope: StockCountScope.partial,
        note: 'جرد تجريبي F4',
      );
      expect(count.id, isPositive);
      expect(count.status, 'draft');
      expect(count.number, startsWith('C-'));

      // Count 145 units
      await countService.recordItemCount(
        countId: count.id,
        productId: productPId,
        countedQtyMilli: 145000,
      );

      final items = await countRepo.getCountItems(count.id);
      expect(items.length, 1);
      expect(items.first.systemQtyMilli, 147000); // snapshot at count time
      expect(items.first.countedQtyMilli, 145000);
      expect(items.first.diffMilli, -2000); // 145 - 147 = -2 units
      expect(items.first.diffValue.piasters, -1000); // -2 * 5.00 EGP = -10.00 EGP

      // Step 5: Sale of 1 unit occurs afterwards -> stock 146
      await stockRepo.recordMovement(
        productId: productPId,
        qtyMilli: -1000, // -1 unit
        type: 'sale',
        userId: cashierId,
      );
      expect(await countRepo.getCurrentStockMilli(productPId), 146000);

      // Step 6: Confirm count -> adjustment = 145 - 147 = -2 units -> stock becomes 144!
      await countService.confirmCount(
        countId: count.id,
        userId: managerId,
        userRole: UserRole.manager,
        uncountedPolicy: UncountedPolicy.keep,
      );

      // Assert final stock is exactly 144 units (144,000 milli)
      final finalStock = await countRepo.getCurrentStockMilli(productPId);
      expect(finalStock, 144000);

      // Verify count status is confirmed
      final confirmedCount = await countRepo.getCountById(count.id);
      expect(confirmedCount!.status, 'confirmed');
      expect(confirmedCount.confirmedBy, managerId);
      expect(confirmedCount.confirmedAt, isNotNull);
    });
  });

  group('Full Count Uncounted Policies', () {
    test('Policy keep leaves uncounted items unchanged', () async {
      // Set stock for Q: 25 units
      await stockRepo.recordMovement(
        productId: productQId,
        qtyMilli: 25000,
        type: 'opening',
        userId: ownerId,
      );

      // Start full count
      final count = await countService.startCount(
        userId: ownerId,
        userRole: UserRole.owner,
        scope: StockCountScope.full,
      );

      // Only count P, leave Q uncounted
      await countService.recordItemCount(
        countId: count.id,
        productId: productPId,
        countedQtyMilli: 10000,
      );

      final review = await countService.getReviewData(count.id);
      expect(review.uncountedProducts.any((u) => u.productId == productQId), isTrue);

      // Confirm with keep policy
      await countService.confirmCount(
        countId: count.id,
        userId: ownerId,
        userRole: UserRole.owner,
        uncountedPolicy: UncountedPolicy.keep,
      );

      // Q stock remains 25 units
      expect(await countRepo.getCurrentStockMilli(productQId), 25000);
    });

    test('Policy zero adjusts uncounted items to 0 with delta movement', () async {
      // Set stock for Q: 30 units
      await stockRepo.recordMovement(
        productId: productQId,
        qtyMilli: 30000,
        type: 'opening',
        userId: ownerId,
      );

      // Start full count
      final count = await countService.startCount(
        userId: ownerId,
        userRole: UserRole.owner,
        scope: StockCountScope.full,
      );

      // Count only P
      await countService.recordItemCount(
        countId: count.id,
        productId: productPId,
        countedQtyMilli: 5000,
      );

      // Confirm with zero policy
      await countService.confirmCount(
        countId: count.id,
        userId: ownerId,
        userRole: UserRole.owner,
        uncountedPolicy: UncountedPolicy.zero,
      );

      // Q stock is now 0!
      expect(await countRepo.getCurrentStockMilli(productQId), 0);

      // Verify that a count item for Q was also recorded with counted_qty = 0
      final items = await countRepo.getCountItems(count.id);
      final qItem = items.firstWhere((i) => i.productId == productQId);
      expect(qItem.countedQtyMilli, 0);
      expect(qItem.systemQtyMilli, 30000);
      expect(qItem.diffMilli, -30000);
    });
  });

  group('Authorization & Business Rules', () {
    test('Cashier is denied from starting or confirming stock count', () async {
      expect(
        () => countService.startCount(
          userId: cashierId,
          userRole: UserRole.cashier,
          scope: StockCountScope.partial,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      // Start count by manager
      final count = await countService.startCount(
        userId: managerId,
        userRole: UserRole.manager,
        scope: StockCountScope.partial,
      );

      expect(
        () => countService.confirmCount(
          countId: count.id,
          userId: cashierId,
          userRole: UserRole.cashier,
          uncountedPolicy: UncountedPolicy.keep,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('Cannot start a new count while an active draft count is open', () async {
      await countService.startCount(
        userId: managerId,
        userRole: UserRole.manager,
        scope: StockCountScope.partial,
      );

      expect(
        () => countService.startCount(
          userId: managerId,
          userRole: UserRole.manager,
          scope: StockCountScope.full,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('Repeated scanning increments count by +1000 milli', () async {
      final count = await countService.startCount(
        userId: managerId,
        userRole: UserRole.manager,
        scope: StockCountScope.partial,
      );

      // 1st scan -> 1000 milli
      await countService.incrementItemCount(
        countId: count.id,
        productId: productPId,
      );

      var items = await countRepo.getCountItems(count.id);
      expect(items.first.countedQtyMilli, 1000);

      // 2nd scan -> 2000 milli
      await countService.incrementItemCount(
        countId: count.id,
        productId: productPId,
      );

      items = await countRepo.getCountItems(count.id);
      expect(items.first.countedQtyMilli, 2000);
    });

    test('Cancelling draft count marks status cancelled without movements', () async {
      final count = await countService.startCount(
        userId: managerId,
        userRole: UserRole.manager,
        scope: StockCountScope.partial,
      );

      await countService.recordItemCount(
        countId: count.id,
        productId: productPId,
        countedQtyMilli: 50000,
      );

      await countService.cancelCount(
        countId: count.id,
        userId: managerId,
        userRole: UserRole.manager,
      );

      final cancelled = await countRepo.getCountById(count.id);
      expect(cancelled!.status, 'cancelled');

      // No stock movements inserted
      final movements = await db.select(db.stockMovements).get();
      expect(movements.isEmpty, isTrue);
    });

    test('getPastCounts returns valid DateTime and accurate summary after confirmation', () async {
      await stockRepo.recordMovement(
        productId: productPId,
        qtyMilli: 100000, // 100 units
        type: 'opening',
        userId: ownerId,
      );
      await stockRepo.recordMovement(
        productId: productQId,
        qtyMilli: 50000, // 50 units
        type: 'opening',
        userId: ownerId,
      );

      final count = await countService.startCount(
        userId: ownerId,
        userRole: UserRole.owner,
        scope: StockCountScope.full,
      );

      // P has 100, count 90 -> shortage 10
      await countService.recordItemCount(
        countId: count.id,
        productId: productPId,
        countedQtyMilli: 90000,
      );

      // Q has 50, count 60 -> overage 10
      await countService.recordItemCount(
        countId: count.id,
        productId: productQId,
        countedQtyMilli: 60000,
      );

      final review = await countService.getReviewData(count.id);
      expect(review.shortages.length, 1);
      expect(review.overages.length, 1);
      expect(review.countedItems.length, 2);

      await countService.confirmCount(
        countId: count.id,
        userId: ownerId,
        userRole: UserRole.owner,
        uncountedPolicy: UncountedPolicy.keep,
      );

      final pastCounts = await countRepo.watchPastCounts().first;
      expect(pastCounts.isNotEmpty, isTrue);
      final confirmed = pastCounts.firstWhere((StockCountSummary c) => c.count.id == count.id);

      expect(confirmed.count.startedAt.year, 2026);
      expect(confirmed.count.confirmedAt?.year, 2026);
      expect(confirmed.shortagesCount, 1);
      expect(confirmed.overagesCount, 1);
      expect(confirmed.totalItemsCount, 2);
    });
  });
}
