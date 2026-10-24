import 'package:drift/drift.dart';

import '../../../../core/audit/audit_service.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../domain/models/stock_count_models.dart';

class StockCountRepository {
  StockCountRepository({
    required this.db,
    required this.auditService,
    this.clock = const SystemClock(),
  });

  final AppDatabase db;
  final AuditService auditService;
  final Clock clock;

  /// Creates a draft stock count record.
  Future<StockCount> createDraftCount({
    required String uuid,
    required String number,
    required int userId,
    required StockCountScope scope,
    String? note,
  }) async {
    final now = clock.now();
    final countId = await db.into(db.stockCounts).insert(
          StockCountsCompanion.insert(
            uuid: uuid,
            number: number,
            userId: userId,
            scope: scope.value,
            status: StockCountStatus.draft.value,
            note: Value(note),
            startedAt: now,
          ),
        );

    await auditService.log(
      action: 'count.start',
      userId: userId,
      entity: 'stock_count',
      entityId: countId,
      details: {
        'number': number,
        'scope': scope.value,
      },
    );

    return (await (db.select(db.stockCounts)..where((t) => t.id.equals(countId))).getSingle());
  }

  /// Retrieves the currently open draft stock count, if any.
  Future<StockCount?> getActiveDraftCount() async {
    return (db.select(db.stockCounts)
          ..where((t) => t.status.equals(StockCountStatus.draft.value))
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Watches the currently open draft stock count.
  Stream<StockCount?> watchActiveDraftCount() {
    return (db.select(db.stockCounts)
          ..where((t) => t.status.equals(StockCountStatus.draft.value))
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Retrieves a stock count by its ID.
  Future<StockCount?> getCountById(int id) {
    return (db.select(db.stockCounts)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// Watches a stock count by its ID.
  Stream<StockCount?> watchCountById(int id) {
    return (db.select(db.stockCounts)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  /// Calculates the live stock quantity for a product in milli-units.
  Future<int> getCurrentStockMilli(int productId, [DatabaseConnectionUser? executor]) async {
    final exec = executor ?? db;
    final row = await exec.customSelect(
      'SELECT COALESCE(SUM(qty_milli), 0) AS current_stock FROM stock_movements WHERE product_id = ?',
      variables: [Variable.withInt(productId)],
      readsFrom: {db.stockMovements},
    ).getSingle();
    return row.read<int>('current_stock');
  }

  /// Records/updates an item count in a draft stock count.
  ///
  /// Takes a snapshot of system stock and unit cost at count time.
  Future<void> saveCountItem({
    required int countId,
    required int productId,
    required int countedQtyMilli,
  }) async {
    final count = await getCountById(countId);
    if (count == null || count.status != StockCountStatus.draft.value) {
      throw StateError('Cannot modify an inactive or non-existent stock count ($countId)');
    }

    final now = clock.now();

    // Check if item already exists in this count
    final existing = await (db.select(db.stockCountItems)
          ..where((t) => t.countId.equals(countId) & t.productId.equals(productId)))
        .getSingleOrNull();

    if (existing != null) {
      await (db.update(db.stockCountItems)..where((t) => t.id.equals(existing.id))).write(
        StockCountItemsCompanion(
          countedQtyMilli: Value(countedQtyMilli),
          updatedAt: Value(now),
        ),
      );
    } else {
      final currentStock = await getCurrentStockMilli(productId);
      final product = await (db.select(db.products)..where((t) => t.id.equals(productId))).getSingle();
      final unitCost = product.costPrice > 0 ? product.costPrice : product.sellPrice;

      await db.into(db.stockCountItems).insert(
            StockCountItemsCompanion.insert(
              countId: countId,
              productId: productId,
              systemQtyMilli: currentStock,
              countedQtyMilli: countedQtyMilli,
              unitCost: unitCost,
              updatedAt: now,
            ),
          );
    }
  }

  /// Increments an item count by [incrementMilli] (default +1000 for 1 base unit).
  Future<void> incrementCountItem({
    required int countId,
    required int productId,
    int incrementMilli = 1000,
  }) async {
    final count = await getCountById(countId);
    if (count == null || count.status != StockCountStatus.draft.value) {
      throw StateError('Cannot modify an inactive or non-existent stock count ($countId)');
    }

    final existing = await (db.select(db.stockCountItems)
          ..where((t) => t.countId.equals(countId) & t.productId.equals(productId)))
        .getSingleOrNull();

    if (existing != null) {
      await saveCountItem(
        countId: countId,
        productId: productId,
        countedQtyMilli: existing.countedQtyMilli + incrementMilli,
      );
    } else {
      await saveCountItem(
        countId: countId,
        productId: productId,
        countedQtyMilli: incrementMilli,
      );
    }
  }

  /// Removes a counted item from a draft stock count.
  Future<void> removeCountItem({
    required int countId,
    required int productId,
  }) async {
    final count = await getCountById(countId);
    if (count == null || count.status != StockCountStatus.draft.value) {
      throw StateError('Cannot modify an inactive or non-existent stock count ($countId)');
    }

    await (db.delete(db.stockCountItems)
          ..where((t) => t.countId.equals(countId) & t.productId.equals(productId)))
        .go();
  }

  /// Updates the note on a draft stock count.
  Future<void> updateCountNote(int countId, String? note) async {
    await (db.update(db.stockCounts)..where((t) => t.id.equals(countId))).write(
      StockCountsCompanion(note: Value(note)),
    );
  }

  /// Retrieves all counted items for a stock count.
  Future<List<StockCountItemDetail>> getCountItems(int countId) async {
    final query = db.customSelect(
      '''
      SELECT 
        sci.id,
        sci.count_id,
        sci.product_id,
        p.name AS product_name,
        (SELECT barcode FROM product_barcodes WHERE product_id = p.id LIMIT 1) AS barcode,
        u.name AS unit_name,
        sci.system_qty_milli,
        sci.counted_qty_milli,
        sci.unit_cost,
        sci.updated_at
      FROM stock_count_items sci
      JOIN products p ON sci.product_id = p.id
      JOIN units u ON p.unit_id = u.id
      WHERE sci.count_id = ?
      ORDER BY sci.updated_at DESC
      ''',
      variables: [Variable.withInt(countId)],
      readsFrom: {db.stockCountItems, db.products, db.units, db.productBarcodes},
    );

    final rows = await query.get();
    return rows.map((r) {
      return StockCountItemDetail(
        id: r.read<int>('id'),
        countId: r.read<int>('count_id'),
        productId: r.read<int>('product_id'),
        productName: r.read<String>('product_name'),
        barcode: r.readNullable<String>('barcode'),
        unitName: r.read<String>('unit_name'),
        systemQtyMilli: r.read<int>('system_qty_milli'),
        countedQtyMilli: r.read<int>('counted_qty_milli'),
        unitCost: r.read<int>('unit_cost'),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(r.read<int>('updated_at') * 1000, isUtc: true),
      );
    }).toList();
  }

  /// Watches all counted items for a stock count.
  Stream<List<StockCountItemDetail>> watchCountItems(int countId) {
    final query = db.customSelect(
      '''
      SELECT 
        sci.id,
        sci.count_id,
        sci.product_id,
        p.name AS product_name,
        (SELECT barcode FROM product_barcodes WHERE product_id = p.id LIMIT 1) AS barcode,
        u.name AS unit_name,
        sci.system_qty_milli,
        sci.counted_qty_milli,
        sci.unit_cost,
        sci.updated_at
      FROM stock_count_items sci
      JOIN products p ON sci.product_id = p.id
      JOIN units u ON p.unit_id = u.id
      WHERE sci.count_id = ?
      ORDER BY sci.updated_at DESC
      ''',
      variables: [Variable.withInt(countId)],
      readsFrom: {db.stockCountItems, db.products, db.units, db.productBarcodes},
    );

    return query.watch().map((rows) {
      return rows.map((r) {
        return StockCountItemDetail(
          id: r.read<int>('id'),
          countId: r.read<int>('count_id'),
          productId: r.read<int>('product_id'),
          productName: r.read<String>('product_name'),
          barcode: r.readNullable<String>('barcode'),
          unitName: r.read<String>('unit_name'),
          systemQtyMilli: r.read<int>('system_qty_milli'),
          countedQtyMilli: r.read<int>('counted_qty_milli'),
          unitCost: r.read<int>('unit_cost'),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(r.read<int>('updated_at') * 1000, isUtc: true),
        );
      }).toList();
    });
  }

  /// Retrieves uncounted active tracked products for a full count.
  Future<List<UncountedProductItem>> getUncountedTrackedProducts(int countId) async {
    final query = db.customSelect(
      '''
      SELECT 
        p.id AS product_id,
        p.name AS product_name,
        (SELECT barcode FROM product_barcodes WHERE product_id = p.id LIMIT 1) AS barcode,
        p.cost_price,
        p.sell_price,
        u.name AS unit_name,
        COALESCE(sm.current_stock, 0) AS current_stock_milli
      FROM products p
      JOIN units u ON p.unit_id = u.id
      LEFT JOIN (
        SELECT product_id, SUM(qty_milli) AS current_stock
        FROM stock_movements
        GROUP BY product_id
      ) sm ON p.id = sm.product_id
      WHERE p.track_stock = 1
        AND p.is_active = 1
        AND p.id NOT IN (
          SELECT product_id FROM stock_count_items WHERE count_id = ?
        )
      ORDER BY p.name ASC
      ''',
      variables: [Variable.withInt(countId)],
      readsFrom: {db.products, db.units, db.stockMovements, db.stockCountItems, db.productBarcodes},
    );

    final rows = await query.get();
    return rows.map((r) {
      final costPrice = r.read<int>('cost_price');
      final sellPrice = r.read<int>('sell_price');
      final unitCost = costPrice > 0 ? costPrice : sellPrice;

      return UncountedProductItem(
        productId: r.read<int>('product_id'),
        productName: r.read<String>('product_name'),
        barcode: r.readNullable<String>('barcode'),
        unitName: r.read<String>('unit_name'),
        currentStockMilli: r.read<int>('current_stock_milli'),
        unitCost: unitCost,
      );
    }).toList();
  }

  /// Confirms a stock count in ONE atomic transaction per docs/03 §11.
  ///
  /// Applies delta stock movements:
  /// `diff = counted - system_at_count_time`
  /// If [uncountedPolicy] is [UncountedPolicy.zero] on a full count,
  /// zeroes out uncounted items by applying `-current_stock`.
  Future<void> confirmCount({
    required int countId,
    required int confirmedByUserId,
    required UncountedPolicy uncountedPolicy,
  }) async {
    await db.transaction(() async {
      final count = await (db.select(db.stockCounts)..where((t) => t.id.equals(countId))).getSingleOrNull();
      if (count == null) {
        throw StateError('Stock count #$countId not found');
      }
      if (count.status != StockCountStatus.draft.value) {
        throw StateError('Stock count #$countId is not in draft status (${count.status})');
      }

      final now = clock.now();
      final items = await getCountItems(countId);

      // 1. Process counted items with differences
      for (final item in items) {
        final diffMilli = item.diffMilli;
        if (diffMilli != 0) {
          final movUuid = UuidGenerator.generate();
          await db.into(db.stockMovements).insert(
                StockMovementsCompanion.insert(
                  uuid: movUuid,
                  productId: item.productId,
                  qtyMilli: diffMilli,
                  type: 'count_adjustment',
                  refType: const Value('stock_count'),
                  refId: Value(countId),
                  userId: confirmedByUserId,
                  unitCost: Value(item.unitCost),
                  createdAt: now,
                ),
              );
        }
      }

      // 2. Handle uncounted products if full count and policy is zero
      if (count.scope == StockCountScope.full.value && uncountedPolicy == UncountedPolicy.zero) {
        final uncounted = await getUncountedTrackedProducts(countId);
        for (final item in uncounted) {
          final currentStock = await getCurrentStockMilli(item.productId);
          if (currentStock != 0) {
            final movUuid = UuidGenerator.generate();
            await db.into(db.stockMovements).insert(
                  StockMovementsCompanion.insert(
                    uuid: movUuid,
                    productId: item.productId,
                    qtyMilli: -currentStock,
                    type: 'count_adjustment',
                    refType: const Value('stock_count'),
                    refId: Value(countId),
                    userId: confirmedByUserId,
                    unitCost: Value(item.unitCost),
                    createdAt: now,
                  ),
                );
          }

          // Also record item row into stock_count_items
          await db.into(db.stockCountItems).insert(
                StockCountItemsCompanion.insert(
                  countId: countId,
                  productId: item.productId,
                  systemQtyMilli: currentStock,
                  countedQtyMilli: 0,
                  unitCost: item.unitCost,
                  updatedAt: now,
                ),
              );
        }
      }

      // 3. Update stock_counts status to confirmed
      await (db.update(db.stockCounts)..where((t) => t.id.equals(countId))).write(
        StockCountsCompanion(
          status: Value(StockCountStatus.confirmed.value),
          confirmedBy: Value(confirmedByUserId),
          confirmedAt: Value(now),
        ),
      );

      // 4. Audit log entry
      await auditService.log(
        action: 'count.confirm',
        userId: confirmedByUserId,
        entity: 'stock_count',
        entityId: countId,
        details: {
          'number': count.number,
          'scope': count.scope,
          'uncountedPolicy': uncountedPolicy.value,
          'countedItemsCount': items.length,
        },
        executor: db,
      );
    });
  }

  /// Cancels a draft stock count without creating any stock movements.
  Future<void> cancelCount({
    required int countId,
    required int userId,
  }) async {
    final count = await getCountById(countId);
    if (count == null) {
      throw StateError('Stock count #$countId not found');
    }
    if (count.status != StockCountStatus.draft.value) {
      throw StateError('Cannot cancel stock count #$countId with status ${count.status}');
    }

    await (db.update(db.stockCounts)..where((t) => t.id.equals(countId))).write(
      StockCountsCompanion(
        status: Value(StockCountStatus.cancelled.value),
      ),
    );

    await auditService.log(
      action: 'count.cancel',
      userId: userId,
      entity: 'stock_count',
      entityId: countId,
      details: {
        'number': count.number,
      },
    );
  }

  /// Watches past counts for history display.
  Stream<List<StockCountSummary>> watchPastCounts({int limit = 50}) {
    final query = db.customSelect(
      '''
      SELECT 
        sc.id,
        sc.uuid,
        sc.number,
        sc.user_id,
        u_start.name AS started_by_name,
        sc.confirmed_by,
        u_conf.name AS confirmed_by_name,
        sc.scope,
        sc.status,
        sc.note,
        sc.started_at,
        sc.confirmed_at,
        COUNT(sci.id) AS total_items_count,
        SUM(CASE WHEN sci.counted_qty_milli < sci.system_qty_milli THEN 1 ELSE 0 END) AS shortages_count,
        SUM(CASE WHEN sci.counted_qty_milli > sci.system_qty_milli THEN 1 ELSE 0 END) AS overages_count,
        SUM(CASE WHEN sci.counted_qty_milli < sci.system_qty_milli 
                 THEN ((sci.system_qty_milli - sci.counted_qty_milli) * sci.unit_cost) / 1000 
                 ELSE 0 END) AS total_shortage_value,
        SUM(CASE WHEN sci.counted_qty_milli > sci.system_qty_milli 
                 THEN ((sci.counted_qty_milli - sci.system_qty_milli) * sci.unit_cost) / 1000 
                 ELSE 0 END) AS total_overage_value
      FROM stock_counts sc
      JOIN users u_start ON sc.user_id = u_start.id
      LEFT JOIN users u_conf ON sc.confirmed_by = u_conf.id
      LEFT JOIN stock_count_items sci ON sc.id = sci.count_id
      GROUP BY sc.id
      ORDER BY sc.started_at DESC
      LIMIT ?
      ''',
      variables: [Variable.withInt(limit)],
      readsFrom: {db.stockCounts, db.users, db.stockCountItems},
    );

    return query.watch().map((rows) {
      return rows.map((r) {
        final count = StockCount(
          id: r.read<int>('id'),
          uuid: r.read<String>('uuid'),
          number: r.read<String>('number'),
          userId: r.read<int>('user_id'),
          confirmedBy: r.readNullable<int>('confirmed_by'),
          scope: r.read<String>('scope'),
          status: r.read<String>('status'),
          note: r.readNullable<String>('note'),
          startedAt: DateTime.fromMillisecondsSinceEpoch(r.read<int>('started_at') * 1000, isUtc: true),
          confirmedAt: r.readNullable<int>('confirmed_at') != null
              ? DateTime.fromMillisecondsSinceEpoch(r.read<int>('confirmed_at') * 1000, isUtc: true)
              : null,
        );

        return StockCountSummary(
          count: count,
          startedByName: r.read<String>('started_by_name'),
          confirmedByName: r.readNullable<String>('confirmed_by_name'),
          totalItemsCount: r.read<int>('total_items_count'),
          shortagesCount: r.read<int>('shortages_count'),
          overagesCount: r.read<int>('overages_count'),
          totalShortageValue: Money(r.read<int>('total_shortage_value')),
          totalOverageValue: Money(r.read<int>('total_overage_value')),
        );
      }).toList();
    });
  }

  /// Retrieves the date of the last confirmed stock count.
  Future<DateTime?> getLastConfirmedCountDate() async {
    final row = await (db.select(db.stockCounts)
          ..where((t) => t.status.equals(StockCountStatus.confirmed.value))
          ..orderBy([(t) => OrderingTerm.desc(t.confirmedAt)])
          ..limit(1))
        .getSingleOrNull();

    return row?.confirmedAt;
  }
}
