import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/utils/clock.dart';
import '../domain/models/stock_receipt_models.dart';

class StockReceiptRepository {
  StockReceiptRepository({
    required this.db,
    this.clock = const SystemClock(),
  });

  final AppDatabase db;
  final Clock clock;

  AppDatabase get _db => db;

  /// Retrieves a receipt by its ID.
  Future<StockReceipt?> getReceiptById(int id) async {
    return (_db.select(_db.stockReceipts)..where((r) => r.id.equals(id)))
        .getSingleOrNull();
  }

  /// Retrieves a receipt with all joined details (items, supplier, user, product, package, unit).
  Future<StockReceiptWithDetails?> getReceiptWithDetails(int id) async {
    final receipt = await getReceiptById(id);
    if (receipt == null) return null;

    Supplier? supplier;
    if (receipt.supplierId != null) {
      supplier = await (_db.select(_db.suppliers)
            ..where((s) => s.id.equals(receipt.supplierId!)))
          .getSingleOrNull();
    }

    final user = await (_db.select(_db.users)..where((u) => u.id.equals(receipt.userId)))
        .getSingle();

    final rawItems = await (_db.select(_db.stockReceiptItems)
          ..where((i) => i.receiptId.equals(receipt.id)))
        .get();

    final itemsWithDetails = <StockReceiptItemWithDetails>[];
    for (final item in rawItems) {
      final product = await (_db.select(_db.products)
            ..where((p) => p.id.equals(item.productId)))
          .getSingle();

      final unit = await (_db.select(_db.units)
            ..where((u) => u.id.equals(product.unitId)))
          .getSingle();

      ProductPackage? package;
      if (item.packageId != null) {
        package = await (_db.select(_db.productPackages)
              ..where((pkg) => pkg.id.equals(item.packageId!)))
            .getSingleOrNull();
      }

      itemsWithDetails.add(
        StockReceiptItemWithDetails(
          item: item,
          product: product,
          package: package,
          unit: unit,
        ),
      );
    }

    return StockReceiptWithDetails(
      receipt: receipt,
      supplier: supplier,
      user: user,
      items: itemsWithDetails,
    );
  }

  /// Streams list of receipts, optionally filtered by supplier.
  Stream<List<StockReceipt>> watchReceipts({int? supplierId}) {
    final query = _db.select(_db.stockReceipts);
    if (supplierId != null) {
      query.where((r) => r.supplierId.equals(supplierId));
    }
    query.orderBy([(r) => OrderingTerm.desc(r.createdAt)]);
    return query.watch();
  }

  /// Fetches receipts with optional filters and pagination.
  Future<List<StockReceipt>> getReceipts({
    int? supplierId,
    DateTime? from,
    DateTime? to,
    int limit = 50,
    int offset = 0,
  }) async {
    final query = _db.select(_db.stockReceipts);
    if (supplierId != null) {
      query.where((r) => r.supplierId.equals(supplierId));
    }
    if (from != null) {
      query.where((r) => r.createdAt.isBiggerOrEqualValue(from.toUtc().millisecondsSinceEpoch));
    }
    if (to != null) {
      query.where((r) => r.createdAt.isSmallerOrEqualValue(to.toUtc().millisecondsSinceEpoch));
    }
    query
      ..orderBy([(r) => OrderingTerm.desc(r.createdAt)])
      ..limit(limit, offset: offset);
    return query.get();
  }
}
