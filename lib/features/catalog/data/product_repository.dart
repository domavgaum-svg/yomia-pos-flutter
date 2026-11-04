import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../domain/models/product_models.dart';
import '../domain/services/barcode_normalizer.dart';
import '../domain/services/internal_barcode_generator.dart';
import '../domain/services/name_search_generator.dart';
import '../domain/services/text_normalizer.dart';

class ProductRepository {
  ProductRepository({
    required this.db,
    this.clock = const SystemClock(),
  });

  final AppDatabase db;
  final Clock clock;

  AppDatabase get _db => db;
  Clock get _clock => clock;

  /// Creates a new product with its barcodes and optional opening stock inside one transaction.
  Future<int> createProduct(
    ProductInput input, {
    required int userId,
  }) async {
    return _db.transaction(() async {
      final now = _clock.now();
      final uuid = UuidGenerator.generate();
      final nameSearch = NameSearchGenerator.generate(input.name);

      final productId = await _db.into(_db.products).insert(
            ProductsCompanion.insert(
              uuid: uuid,
              name: input.name.trim(),
              nameSearch: nameSearch,
              categoryId: Value(input.categoryId),
              unitId: input.unitId,
              costPrice: Value(input.costPrice),
              sellPrice: input.sellPrice,
              wholesalePrice: Value(input.wholesalePrice),
              minStockMilli: Value(input.minStockMilli),
              trackStock: Value(input.trackStock),
              notes: Value(input.notes?.trim()),
              isActive: Value(input.isActive),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Insert barcodes
      for (var i = 0; i < input.barcodes.length; i++) {
        final rawBarcode = input.barcodes[i];
        final cleanBarcode = BarcodeNormalizer.normalize(rawBarcode);
        if (cleanBarcode.isEmpty) continue;

        final isPrimary = input.primaryBarcode != null
            ? cleanBarcode == BarcodeNormalizer.normalize(input.primaryBarcode!)
            : i == 0;
        final isInternal = InternalBarcodeGenerator.isInternalBarcode(cleanBarcode);

        await _db.into(_db.productBarcodes).insert(
              ProductBarcodesCompanion.insert(
                productId: productId,
                barcode: cleanBarcode,
                isPrimary: Value(isPrimary),
                isInternal: Value(isInternal),
                createdAt: now,
              ),
            );
      }

      // Insert packages
      for (final pkg in input.packages) {
        final cleanBarcode = pkg.barcode != null && pkg.barcode!.trim().isNotEmpty
            ? BarcodeNormalizer.normalize(pkg.barcode!)
            : null;

        await _db.into(_db.productPackages).insert(
              ProductPackagesCompanion.insert(
                productId: productId,
                name: pkg.name.trim(),
                factorMilli: pkg.factorMilli,
                sellPrice: Value(pkg.sellPrice),
                wholesalePrice: Value(pkg.wholesalePrice),
                barcode: Value(cleanBarcode),
                isActive: Value(pkg.isActive),
              ),
            );
      }

      // Record opening stock movement if specified (> 0)
      if (input.openingStockMilli != null && input.openingStockMilli! > 0) {
        final movementUuid = UuidGenerator.generate();
        await _db.into(_db.stockMovements).insert(
              StockMovementsCompanion.insert(
                uuid: movementUuid,
                productId: productId,
                qtyMilli: input.openingStockMilli!,
                type: 'opening',
                refType: const Value('manual'),
                unitCost: Value(input.costPrice),
                note: const Value('رصيد افتتاحي عند إضافة المنتج'),
                userId: userId,
                createdAt: now,
              ),
            );
      }

      return productId;
    });
  }

  /// Updates an existing product and syncs its barcodes inside one transaction.
  Future<void> updateProduct(
    int productId,
    ProductInput input, {
    required int userId,
  }) async {
    await _db.transaction(() async {
      final now = _clock.now();
      final nameSearch = NameSearchGenerator.generate(input.name);

      await (_db.update(_db.products)..where((p) => p.id.equals(productId))).write(
        ProductsCompanion(
          name: Value(input.name.trim()),
          nameSearch: Value(nameSearch),
          categoryId: Value(input.categoryId),
          unitId: Value(input.unitId),
          costPrice: Value(input.costPrice),
          sellPrice: Value(input.sellPrice),
          wholesalePrice: Value(input.wholesalePrice),
          minStockMilli: Value(input.minStockMilli),
          trackStock: Value(input.trackStock),
          notes: Value(input.notes?.trim()),
          isActive: Value(input.isActive),
          updatedAt: Value(now),
        ),
      );

      // Replace barcodes atomically
      await (_db.delete(_db.productBarcodes)
            ..where((b) => b.productId.equals(productId)))
          .go();

      for (var i = 0; i < input.barcodes.length; i++) {
        final rawBarcode = input.barcodes[i];
        final cleanBarcode = BarcodeNormalizer.normalize(rawBarcode);
        if (cleanBarcode.isEmpty) continue;

        final isPrimary = input.primaryBarcode != null
            ? cleanBarcode == BarcodeNormalizer.normalize(input.primaryBarcode!)
            : i == 0;
        final isInternal = InternalBarcodeGenerator.isInternalBarcode(cleanBarcode);

        await _db.into(_db.productBarcodes).insert(
              ProductBarcodesCompanion.insert(
                productId: productId,
                barcode: cleanBarcode,
                isPrimary: Value(isPrimary),
                isInternal: Value(isInternal),
                createdAt: now,
              ),
            );
      }

      // Sync packages atomically
      final existingPackages = await (_db.select(_db.productPackages)
            ..where((p) => p.productId.equals(productId)))
          .get();
      final existingMap = {for (final p in existingPackages) p.id: p};

      final retainedIds = <int>{};
      for (final pkg in input.packages) {
        final cleanBarcode = pkg.barcode != null && pkg.barcode!.trim().isNotEmpty
            ? BarcodeNormalizer.normalize(pkg.barcode!)
            : null;

        if (pkg.id != null && existingMap.containsKey(pkg.id)) {
          retainedIds.add(pkg.id!);
          await (_db.update(_db.productPackages)..where((p) => p.id.equals(pkg.id!))).write(
            ProductPackagesCompanion(
              name: Value(pkg.name.trim()),
              factorMilli: Value(pkg.factorMilli),
              sellPrice: Value(pkg.sellPrice),
              wholesalePrice: Value(pkg.wholesalePrice),
              barcode: Value(cleanBarcode),
              isActive: Value(pkg.isActive),
            ),
          );
        } else {
          final newId = await _db.into(_db.productPackages).insert(
                ProductPackagesCompanion.insert(
                  productId: productId,
                  name: pkg.name.trim(),
                  factorMilli: pkg.factorMilli,
                  sellPrice: Value(pkg.sellPrice),
                  wholesalePrice: Value(pkg.wholesalePrice),
                  barcode: Value(cleanBarcode),
                  isActive: Value(pkg.isActive),
                ),
              );
          retainedIds.add(newId);
        }
      }

      // Deactivate/delete packages that were removed
      for (final existing in existingPackages) {
        if (!retainedIds.contains(existing.id)) {
          final isReferenced = await (_db.select(_db.invoiceItems)
                ..where((item) => item.packageId.equals(existing.id)))
              .get()
              .then((items) => items.isNotEmpty);

          if (isReferenced) {
            await (_db.update(_db.productPackages)..where((p) => p.id.equals(existing.id))).write(
              const ProductPackagesCompanion(isActive: Value(false)),
            );
          } else {
            await (_db.delete(_db.productPackages)..where((p) => p.id.equals(existing.id))).go();
          }
        }
      }
    });
  }

  /// Sets product active status.
  Future<void> setProductActive(int productId, bool isActive) async {
    final now = _clock.now();
    await (_db.update(_db.products)..where((p) => p.id.equals(productId))).write(
      ProductsCompanion(
        isActive: Value(isActive),
        updatedAt: Value(now),
      ),
    );
  }

  /// Checks if a barcode is already used by another product in `product_barcodes`
  /// or in `product_packages`. Returns the owning [Product] if found, otherwise `null`.
  Future<Product?> findBarcodeOwner(String barcode, {int? excludeProductId}) async {
    final cleanBarcode = BarcodeNormalizer.normalize(barcode);
    if (cleanBarcode.isEmpty) return null;

    // Check product_barcodes
    final barcodeQuery = _db.select(_db.productBarcodes).join([
      innerJoin(
        _db.products,
        _db.products.id.equalsExp(_db.productBarcodes.productId),
      ),
    ])..where(_db.productBarcodes.barcode.equals(cleanBarcode));

    if (excludeProductId != null) {
      barcodeQuery.where(_db.products.id.equals(excludeProductId).not());
    }

    final barcodeRow = await barcodeQuery.getSingleOrNull();
    if (barcodeRow != null) {
      return barcodeRow.readTable(_db.products);
    }

    // Check product_packages
    final packageQuery = _db.select(_db.productPackages).join([
      innerJoin(
        _db.products,
        _db.products.id.equalsExp(_db.productPackages.productId),
      ),
    ])..where(_db.productPackages.barcode.equals(cleanBarcode));

    if (excludeProductId != null) {
      packageQuery.where(_db.products.id.equals(excludeProductId).not());
    }

    final packageRow = await packageQuery.getSingleOrNull();
    if (packageRow != null) {
      return packageRow.readTable(_db.products);
    }

    return null;
  }

  /// Retrieves a product by its ID with full details (unit, category, barcodes, derived stock).
  Future<ProductWithDetails?> getProductById(int id) async {
    final query = _db.select(_db.products).join([
      innerJoin(_db.units, _db.units.id.equalsExp(_db.products.unitId)),
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(_db.products.categoryId)),
    ])..where(_db.products.id.equals(id));

    final row = await query.getSingleOrNull();
    if (row == null) return null;

    final product = row.readTable(_db.products);
    final unit = row.readTable(_db.units);
    final category = row.readTableOrNull(_db.categories);

    final barcodes = await (_db.select(_db.productBarcodes)
          ..where((b) => b.productId.equals(id))
          ..orderBy([(b) => OrderingTerm(expression: b.isPrimary, mode: OrderingMode.desc)]))
        .get();

    final packages = await (_db.select(_db.productPackages)
          ..where((p) => p.productId.equals(id))
          ..orderBy([(p) => OrderingTerm(expression: p.id, mode: OrderingMode.asc)]))
        .get();

    final stockResult = await _db.customSelect(
      'SELECT COALESCE(SUM(qty_milli), 0) AS total_stock FROM stock_movements WHERE product_id = ?',
      variables: [Variable.withInt(id)],
      readsFrom: {_db.stockMovements},
    ).getSingle();

    final stockMilli = stockResult.read<int>('total_stock');

    return ProductWithDetails(
      product: product,
      unit: unit,
      category: category,
      barcodes: barcodes,
      packages: packages,
      stockMilli: stockMilli,
    );
  }

  /// Retrieves a product by exact barcode (from product_barcodes or product_packages).
  Future<ProductWithDetails?> getProductByBarcode(String barcode) async {
    final cleanBarcode = BarcodeNormalizer.normalize(barcode);
    if (cleanBarcode.isEmpty) return null;

    final barcodeRow = await (_db.select(_db.productBarcodes)
          ..where((b) => b.barcode.equals(cleanBarcode)))
        .getSingleOrNull();

    if (barcodeRow != null) {
      return getProductById(barcodeRow.productId);
    }

    final packageRow = await (_db.select(_db.productPackages)
          ..where((p) => p.barcode.equals(cleanBarcode)))
        .getSingleOrNull();

    if (packageRow != null) {
      return getProductById(packageRow.productId);
    }

    return null;
  }

  /// Looks up a barcode and returns the matched product, optional package, and normalized barcode.
  Future<({ProductWithDetails product, ProductPackage? package, String matchedBarcode})?> lookupBarcode(
    String barcode,
  ) async {
    final cleanBarcode = BarcodeNormalizer.normalize(barcode);
    if (cleanBarcode.isEmpty) return null;

    // 1. Direct barcode match in product_barcodes
    final barcodeRow = await (_db.select(_db.productBarcodes)
          ..where((b) => b.barcode.equals(cleanBarcode)))
        .getSingleOrNull();

    if (barcodeRow != null) {
      final product = await getProductById(barcodeRow.productId);
      if (product != null) {
        return (product: product, package: null, matchedBarcode: cleanBarcode);
      }
    }

    // 2. Package / carton match in product_packages
    final packageRow = await (_db.select(_db.productPackages)
          ..where((p) => p.barcode.equals(cleanBarcode)))
        .getSingleOrNull();

    if (packageRow != null) {
      final product = await getProductById(packageRow.productId);
      if (product != null) {
        return (product: product, package: packageRow, matchedBarcode: cleanBarcode);
      }
    }

    return null;
  }

  /// Queries products using [ProductFilter] with pagination, search, category, and stock filters.
  Future<List<ProductWithDetails>> queryProducts(ProductFilter filter) async {
    final stockExpr = const CustomExpression<int>(
      '(SELECT COALESCE(SUM(qty_milli), 0) FROM stock_movements WHERE product_id = products.id)',
    );

    final query = _db.select(_db.products).join([
      innerJoin(_db.units, _db.units.id.equalsExp(_db.products.unitId)),
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(_db.products.categoryId)),
    ]);

    // Apply stock and active filters
    switch (filter.stockFilter) {
      case StockFilter.all:
        query.where(_db.products.isActive.equals(true));
        break;
      case StockFilter.inactive:
        query.where(_db.products.isActive.equals(false));
        break;
      case StockFilter.lowStock:
        query.where(
          _db.products.isActive.equals(true) &
              _db.products.trackStock.equals(true) &
              _db.products.minStockMilli.isBiggerThanValue(0) &
              stockExpr.isBiggerOrEqualValue(0) &
              stockExpr.isSmallerOrEqual(_db.products.minStockMilli),
        );
        break;
      case StockFilter.negativeStock:
        query.where(
          _db.products.isActive.equals(true) &
              _db.products.trackStock.equals(true) &
              stockExpr.isSmallerThan(const Constant(0)),
        );
        break;
    }

    // Category filter
    if (filter.categoryId != null) {
      query.where(_db.products.categoryId.equals(filter.categoryId!));
    }

    // Search query filter (search across name_search and barcodes)
    final rawQuery = filter.query?.trim();
    if (rawQuery != null && rawQuery.isNotEmpty) {
      final normSearch = TextNormalizer.normalize(rawQuery);
      final normBarcode = BarcodeNormalizer.normalize(rawQuery);
      final tokens = TextNormalizer.tokenize(rawQuery);

      Expression<bool>? nameCondition;
      if (tokens.isNotEmpty) {
        Expression<bool>? tokenCond;
        for (final token in tokens) {
          final cond = _db.products.nameSearch.like('%$token%');
          tokenCond = tokenCond == null ? cond : tokenCond & cond;
        }
        nameCondition = tokenCond;
      }

      Expression<bool>? barcodeCondition;
      if (normBarcode.isNotEmpty) {
        barcodeCondition = CustomExpression<bool>(
          "products.id IN (SELECT product_id FROM product_barcodes WHERE barcode LIKE '$normBarcode%')",
        );
      }

      if (nameCondition != null && barcodeCondition != null) {
        query.where(nameCondition | barcodeCondition);
      } else if (nameCondition != null) {
        query.where(nameCondition);
      } else if (barcodeCondition != null) {
        query.where(barcodeCondition);
      }

      // Order priority:
      // Exact barcode match (0) -> Prefix barcode match (1) -> Prefix name match (2) -> Name ASC
      final orderPriority = CustomExpression<int>(
        "CASE "
        "WHEN products.id IN (SELECT product_id FROM product_barcodes WHERE barcode = '$normBarcode') THEN 0 "
        "WHEN products.id IN (SELECT product_id FROM product_barcodes WHERE barcode LIKE '$normBarcode%') THEN 1 "
        "WHEN products.name_search LIKE '$normSearch%' THEN 2 "
        "ELSE 3 END",
      );

      query.orderBy([
        OrderingTerm(expression: orderPriority, mode: OrderingMode.asc),
        OrderingTerm(expression: _db.products.name, mode: OrderingMode.asc),
      ]);
    } else {
      query.orderBy([
        OrderingTerm(expression: _db.products.name, mode: OrderingMode.asc),
      ]);
    }

    // Pagination
    query.limit(filter.limit, offset: filter.offset);

    final rows = await query.get();
    if (rows.isEmpty) return const [];

    final productIds = rows.map((r) => r.readTable(_db.products).id).toList();

    // Fetch barcodes for all returned products
    final allBarcodes = await (_db.select(_db.productBarcodes)
          ..where((b) => b.productId.isIn(productIds))
          ..orderBy([(b) => OrderingTerm(expression: b.isPrimary, mode: OrderingMode.desc)]))
        .get();

    final barcodesByProduct = <int, List<ProductBarcode>>{};
    for (final barcode in allBarcodes) {
      barcodesByProduct.putIfAbsent(barcode.productId, () => []).add(barcode);
    }

    // Fetch packages for all returned products
    final allPackages = await (_db.select(_db.productPackages)
          ..where((p) => p.productId.isIn(productIds))
          ..orderBy([(p) => OrderingTerm(expression: p.id, mode: OrderingMode.asc)]))
        .get();

    final packagesByProduct = <int, List<ProductPackage>>{};
    for (final pkg in allPackages) {
      packagesByProduct.putIfAbsent(pkg.productId, () => []).add(pkg);
    }

    // Fetch stock for all returned products
    final stockRows = await _db.customSelect(
      'SELECT product_id, COALESCE(SUM(qty_milli), 0) AS total_stock '
      'FROM stock_movements '
      'WHERE product_id IN (${productIds.join(',')}) '
      'GROUP BY product_id',
      readsFrom: {_db.stockMovements},
    ).get();

    final stockByProduct = <int, int>{};
    for (final s in stockRows) {
      stockByProduct[s.read<int>('product_id')] = s.read<int>('total_stock');
    }

    return rows.map((r) {
      final product = r.readTable(_db.products);
      final unit = r.readTable(_db.units);
      final category = r.readTableOrNull(_db.categories);

      return ProductWithDetails(
        product: product,
        unit: unit,
        category: category,
        barcodes: barcodesByProduct[product.id] ?? const [],
        packages: packagesByProduct[product.id] ?? const [],
        stockMilli: stockByProduct[product.id] ?? 0,
      );
    }).toList();
  }

  /// Watch products stream using [ProductFilter].
  /// Reacts to changes in products, stock movements, barcodes, packages, categories, and units.
  Stream<List<ProductWithDetails>> watchProducts(ProductFilter filter) {
    final triggerStream = _db.customSelect(
      'SELECT 1',
      readsFrom: {
        _db.products,
        _db.stockMovements,
        _db.productBarcodes,
        _db.productPackages,
        _db.categories,
        _db.units,
      },
    ).watch();
    return triggerStream.asyncMap((_) => queryProducts(filter));
  }

  /// Watch a single product with full details by [id].
  Stream<ProductWithDetails?> watchProductById(int id) {
    final triggerStream = _db.customSelect(
      'SELECT 1',
      readsFrom: {
        _db.products,
        _db.stockMovements,
        _db.productBarcodes,
        _db.productPackages,
      },
    ).watch();
    return triggerStream.asyncMap((_) => getProductById(id));
  }

  /// Creates a single package for a product.
  Future<int> createPackage(int productId, ProductPackageInput input) async {
    final cleanBarcode = input.barcode != null && input.barcode!.trim().isNotEmpty
        ? BarcodeNormalizer.normalize(input.barcode!)
        : null;
    return _db.into(_db.productPackages).insert(
          ProductPackagesCompanion.insert(
            productId: productId,
            name: input.name.trim(),
            factorMilli: input.factorMilli,
            sellPrice: Value(input.sellPrice),
            wholesalePrice: Value(input.wholesalePrice),
            barcode: Value(cleanBarcode),
            isActive: Value(input.isActive),
          ),
        );
  }

  /// Updates an existing package.
  Future<void> updatePackage(int packageId, ProductPackageInput input) async {
    final cleanBarcode = input.barcode != null && input.barcode!.trim().isNotEmpty
        ? BarcodeNormalizer.normalize(input.barcode!)
        : null;
    await (_db.update(_db.productPackages)..where((p) => p.id.equals(packageId))).write(
      ProductPackagesCompanion(
        name: Value(input.name.trim()),
        factorMilli: Value(input.factorMilli),
        sellPrice: Value(input.sellPrice),
        wholesalePrice: Value(input.wholesalePrice),
        barcode: Value(cleanBarcode),
        isActive: Value(input.isActive),
      ),
    );
  }

  /// Deletes a package, or deactivates it if referenced in sales.
  Future<void> deletePackage(int packageId) async {
    final isReferenced = await (_db.select(_db.invoiceItems)
          ..where((item) => item.packageId.equals(packageId)))
        .get()
        .then((items) => items.isNotEmpty);

    if (isReferenced) {
      await (_db.update(_db.productPackages)..where((p) => p.id.equals(packageId))).write(
        const ProductPackagesCompanion(isActive: Value(false)),
      );
    } else {
      await (_db.delete(_db.productPackages)..where((p) => p.id.equals(packageId))).go();
    }
  }

  /// Gets all packages for a product.
  Future<List<ProductPackage>> getPackagesByProductId(int productId, {bool activeOnly = true}) async {
    final query = _db.select(_db.productPackages)
      ..where((p) => p.productId.equals(productId));
    if (activeOnly) {
      query.where((p) => p.isActive.equals(true));
    }
    return query.get();
  }

  /// Fetches recent stock movements for a product.
  Future<List<StockMovement>> getProductStockMovements(
    int productId, {
    int limit = 50,
  }) async {
    return (_db.select(_db.stockMovements)
          ..where((m) => m.productId.equals(productId))
          ..orderBy([(m) => OrderingTerm(expression: m.createdAt, mode: OrderingMode.desc)])
          ..limit(limit))
        .get();
  }

  /// Returns the default unit ('قطعة' or the first unit available).
  Future<Unit?> getDefaultUnit() async {
    final piece = await (_db.select(_db.units)..where((u) => u.name.equals('قطعة'))).getSingleOrNull();
    if (piece != null) return piece;
    return (_db.select(_db.units)..limit(1)).getSingleOrNull();
  }

  /// Returns the default category ('عام' or the first category available).
  Future<Category?> getDefaultCategory() async {
    final general = await (_db.select(_db.categories)..where((c) => c.name.equals('عام'))).getSingleOrNull();
    if (general != null) return general;
    return (_db.select(_db.categories)..limit(1)).getSingleOrNull();
  }
}
