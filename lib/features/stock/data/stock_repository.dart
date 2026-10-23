import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../domain/models/stock_models.dart';

class StockRepository {
  StockRepository({
    required this.db,
    this.clock = const SystemClock(),
  });

  final AppDatabase db;
  final Clock clock;

  AppDatabase get _db => db;
  Clock get _clock => clock;

  /// Retrieves the current stock quantity for [productId] in milli-units.
  Future<int> getCurrentStock(int productId) async {
    final query = _db.customSelect(
      'SELECT COALESCE(SUM(qty_milli), 0) AS current_stock FROM stock_movements WHERE product_id = ?',
      variables: [Variable.withInt(productId)],
      readsFrom: {_db.stockMovements},
    );

    final row = await query.getSingle();
    return row.read<int>('current_stock');
  }

  /// Watches the current stock quantity for [productId] in milli-units.
  Stream<int> watchCurrentStock(int productId) {
    final query = _db.customSelect(
      'SELECT COALESCE(SUM(qty_milli), 0) AS current_stock FROM stock_movements WHERE product_id = ?',
      variables: [Variable.withInt(productId)],
      readsFrom: {_db.stockMovements},
    );

    return query.watchSingle().map((row) => row.read<int>('current_stock'));
  }

  /// Inserts an immutable stock movement record.
  Future<StockMovement> recordMovement({
    required int productId,
    required int qtyMilli,
    required String type,
    required int userId,
    String? refType,
    int? refId,
    int? unitCost,
    String? note,
  }) async {
    if (qtyMilli == 0) {
      throw ArgumentError('qtyMilli cannot be zero for stock movements');
    }

    final uuid = UuidGenerator.generate();
    final now = _clock.now().toUtc();

    final movementId = await _db.into(_db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: uuid,
            productId: productId,
            qtyMilli: qtyMilli,
            type: type,
            userId: userId,
            createdAt: now,
            refType: Value(refType),
            refId: Value(refId),
            unitCost: Value(unitCost),
            note: Value(note),
          ),
        );

    return (_db.select(_db.stockMovements)..where((s) => s.id.equals(movementId))).getSingle();
  }

  /// Retrieves movement history for a product with author user and unit info.
  Future<List<StockMovementWithDetails>> getMovementsForProduct(
    int productId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final query = _db.select(_db.stockMovements).join([
      innerJoin(_db.products, _db.products.id.equalsExp(_db.stockMovements.productId)),
      innerJoin(_db.units, _db.units.id.equalsExp(_db.products.unitId)),
      innerJoin(_db.users, _db.users.id.equalsExp(_db.stockMovements.userId)),
    ])
      ..where(_db.stockMovements.productId.equals(productId))
      ..orderBy([
        OrderingTerm.desc(_db.stockMovements.createdAt),
        OrderingTerm.desc(_db.stockMovements.id),
      ])
      ..limit(limit, offset: offset);

    final rows = await query.get();

    return rows.map((row) {
      final movement = row.readTable(_db.stockMovements);
      final product = row.readTable(_db.products);
      final unit = row.readTable(_db.units);
      final user = row.readTable(_db.users);

      return StockMovementWithDetails(
        movement: movement,
        userName: user.name,
        unitName: unit.name,
        productName: product.name,
      );
    }).toList();
  }

  /// Streams movement history for a product.
  Stream<List<StockMovementWithDetails>> watchMovementsForProduct(
    int productId, {
    int limit = 50,
  }) {
    final query = _db.select(_db.stockMovements).join([
      innerJoin(_db.products, _db.products.id.equalsExp(_db.stockMovements.productId)),
      innerJoin(_db.units, _db.units.id.equalsExp(_db.products.unitId)),
      innerJoin(_db.users, _db.users.id.equalsExp(_db.stockMovements.userId)),
    ])
      ..where(_db.stockMovements.productId.equals(productId))
      ..orderBy([
        OrderingTerm.desc(_db.stockMovements.createdAt),
        OrderingTerm.desc(_db.stockMovements.id),
      ])
      ..limit(limit);

    return query.watch().map((rows) {
      return rows.map((row) {
        final movement = row.readTable(_db.stockMovements);
        final product = row.readTable(_db.products);
        final unit = row.readTable(_db.units);
        final user = row.readTable(_db.users);

        return StockMovementWithDetails(
          movement: movement,
          userName: user.name,
          unitName: unit.name,
          productName: product.name,
        );
      }).toList();
    });
  }

  /// Queries all stock items with their current stock and filters.
  Future<List<StockItemDetail>> queryStockItems({
    String? searchQuery,
    int? categoryId,
    StockOverviewFilter filter = StockOverviewFilter.all,
  }) async {
    const stockSubquery =
        '(SELECT COALESCE(SUM(qty_milli), 0) FROM stock_movements WHERE product_id = products.id)';

    final query = _db.select(_db.products).join([
      innerJoin(_db.units, _db.units.id.equalsExp(_db.products.unitId)),
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(_db.products.categoryId)),
    ]);

    // Active products only in stock overview
    query.where(_db.products.isActive.equals(true));

    if (categoryId != null) {
      query.where(_db.products.categoryId.equals(categoryId));
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final term = '%${searchQuery.trim()}%';
      query.where(
        _db.products.name.like(term) | _db.products.nameSearch.like(term),
      );
    }

    // Add expression for stock
    final stockExpr = const CustomExpression<int>(stockSubquery);

    switch (filter) {
      case StockOverviewFilter.all:
        break;
      case StockOverviewFilter.lowStock:
        query.where(
          _db.products.trackStock.equals(true) &
              _db.products.minStockMilli.isNotNull() &
              _db.products.minStockMilli.isBiggerThanValue(0) &
              stockExpr.isBiggerOrEqualValue(0) &
              stockExpr.isSmallerOrEqual(_db.products.minStockMilli),
        );
        break;
      case StockOverviewFilter.negativeStock:
        query.where(
          _db.products.trackStock.equals(true) & stockExpr.isSmallerThanValue(0),
        );
        break;
      case StockOverviewFilter.inStock:
        query.where(stockExpr.isBiggerThanValue(0));
        break;
    }

    query.addColumns([stockExpr]);
    query.orderBy([OrderingTerm.asc(_db.products.name)]);

    final rows = await query.get();

    return rows.map((row) {
      final product = row.readTable(_db.products);
      final unit = row.readTable(_db.units);
      final category = row.readTableOrNull(_db.categories);
      final stockMilli = row.read(stockExpr) ?? 0;

      return StockItemDetail(
        product: product,
        unit: unit,
        category: category,
        stockMilli: stockMilli,
      );
    }).toList();
  }

  /// Watches all stock items with current stock and filters.
  Stream<List<StockItemDetail>> watchStockItems({
    String? searchQuery,
    int? categoryId,
    StockOverviewFilter filter = StockOverviewFilter.all,
  }) {
    const stockSubquery =
        '(SELECT COALESCE(SUM(qty_milli), 0) FROM stock_movements WHERE product_id = products.id)';

    final query = _db.select(_db.products).join([
      innerJoin(_db.units, _db.units.id.equalsExp(_db.products.unitId)),
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(_db.products.categoryId)),
    ]);

    query.where(_db.products.isActive.equals(true));

    if (categoryId != null) {
      query.where(_db.products.categoryId.equals(categoryId));
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final term = '%${searchQuery.trim()}%';
      query.where(
        _db.products.name.like(term) | _db.products.nameSearch.like(term),
      );
    }

    final stockExpr = const CustomExpression<int>(stockSubquery);

    switch (filter) {
      case StockOverviewFilter.all:
        break;
      case StockOverviewFilter.lowStock:
        query.where(
          _db.products.trackStock.equals(true) &
              _db.products.minStockMilli.isNotNull() &
              _db.products.minStockMilli.isBiggerThanValue(0) &
              stockExpr.isBiggerOrEqualValue(0) &
              stockExpr.isSmallerOrEqual(_db.products.minStockMilli),
        );
        break;
      case StockOverviewFilter.negativeStock:
        query.where(
          _db.products.trackStock.equals(true) & stockExpr.isSmallerThanValue(0),
        );
        break;
      case StockOverviewFilter.inStock:
        query.where(stockExpr.isBiggerThanValue(0));
        break;
    }

    query.addColumns([stockExpr]);
    query.orderBy([OrderingTerm.asc(_db.products.name)]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final product = row.readTable(_db.products);
        final unit = row.readTable(_db.units);
        final category = row.readTableOrNull(_db.categories);
        final stockMilli = row.read(stockExpr) ?? 0;

        return StockItemDetail(
          product: product,
          unit: unit,
          category: category,
          stockMilli: stockMilli,
        );
      }).toList();
    });
  }

  /// Computes overall inventory KPI summary according to docs/03 §10.
  Future<StockOverviewSummary> getStockSummary() async {
    const rawSql = '''
      SELECT 
        products.id,
        products.track_stock,
        products.cost_price,
        products.min_stock_milli,
        COALESCE(sm.current_stock, 0) AS current_stock
      FROM products
      LEFT JOIN (
        SELECT product_id, SUM(qty_milli) AS current_stock
        FROM stock_movements
        GROUP BY product_id
      ) sm ON sm.product_id = products.id
      WHERE products.is_active = 1 AND products.track_stock = 1
    ''';

    final query = _db.customSelect(rawSql, readsFrom: {_db.products, _db.stockMovements});
    final rows = await query.get();

    int totalValuationPiasters = 0;
    int totalTrackedProducts = 0;
    int lowStockCount = 0;
    int negativeStockCount = 0;
    int productsWithoutCostCount = 0;

    for (final row in rows) {
      totalTrackedProducts++;
      final currentStock = row.read<int>('current_stock');
      final costPrice = row.read<int>('cost_price');
      final minStockMilli = row.readNullable<int>('min_stock_milli');

      if (currentStock < 0) {
        negativeStockCount++;
      } else if (minStockMilli != null && minStockMilli > 0 && currentStock <= minStockMilli) {
        lowStockCount++;
      }

      if (currentStock > 0) {
        if (costPrice > 0) {
          totalValuationPiasters += (currentStock * costPrice) ~/ 1000;
        } else {
          productsWithoutCostCount++;
        }
      }
    }

    return StockOverviewSummary(
      totalValuationPiasters: totalValuationPiasters,
      totalTrackedProducts: totalTrackedProducts,
      lowStockCount: lowStockCount,
      negativeStockCount: negativeStockCount,
      productsWithoutCostCount: productsWithoutCostCount,
    );
  }

  /// Watches overall inventory KPI summary.
  Stream<StockOverviewSummary> watchStockSummary() {
    const rawSql = '''
      SELECT 
        products.id,
        products.track_stock,
        products.cost_price,
        products.min_stock_milli,
        COALESCE(sm.current_stock, 0) AS current_stock
      FROM products
      LEFT JOIN (
        SELECT product_id, SUM(qty_milli) AS current_stock
        FROM stock_movements
        GROUP BY product_id
      ) sm ON sm.product_id = products.id
      WHERE products.is_active = 1 AND products.track_stock = 1
    ''';

    final query = _db.customSelect(rawSql, readsFrom: {_db.products, _db.stockMovements});

    return query.watch().map((rows) {
      int totalValuationPiasters = 0;
      int totalTrackedProducts = 0;
      int lowStockCount = 0;
      int negativeStockCount = 0;
      int productsWithoutCostCount = 0;

      for (final row in rows) {
        totalTrackedProducts++;
        final currentStock = row.read<int>('current_stock');
        final costPrice = row.read<int>('cost_price');
        final minStockMilli = row.readNullable<int>('min_stock_milli');

        if (currentStock < 0) {
          negativeStockCount++;
        } else if (minStockMilli != null && minStockMilli > 0 && currentStock <= minStockMilli) {
          lowStockCount++;
        }

        if (currentStock > 0) {
          if (costPrice > 0) {
            totalValuationPiasters += (currentStock * costPrice) ~/ 1000;
          } else {
            productsWithoutCostCount++;
          }
        }
      }

      return StockOverviewSummary(
        totalValuationPiasters: totalValuationPiasters,
        totalTrackedProducts: totalTrackedProducts,
        lowStockCount: lowStockCount,
        negativeStockCount: negativeStockCount,
        productsWithoutCostCount: productsWithoutCostCount,
      );
    });
  }
}
