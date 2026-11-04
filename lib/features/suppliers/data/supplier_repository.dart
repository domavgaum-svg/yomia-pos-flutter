import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../catalog/domain/services/text_normalizer.dart';
import '../domain/models/supplier_models.dart';

class SupplierRepository {
  SupplierRepository({
    required this.db,
    this.clock = const SystemClock(),
  });

  final AppDatabase db;
  final Clock clock;

  AppDatabase get _db => db;
  Clock get _clock => clock;

  /// Creates a new supplier record.
  Future<int> createSupplier(SupplierInput input) async {
    final now = _clock.now();
    final uuid = UuidGenerator.generate();

    return _db.into(_db.suppliers).insert(
          SuppliersCompanion.insert(
            uuid: uuid,
            name: input.name.trim(),
            phone: Value(input.phone?.trim()),
            address: Value(input.address?.trim()),
            notes: Value(input.notes?.trim()),
            isActive: Value(input.isActive),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  /// Updates an existing supplier record.
  Future<bool> updateSupplier(int id, SupplierInput input) async {
    final now = _clock.now();

    final rows = await (_db.update(_db.suppliers)..where((s) => s.id.equals(id))).write(
      SuppliersCompanion(
        name: Value(input.name.trim()),
        phone: Value(input.phone?.trim()),
        address: Value(input.address?.trim()),
        notes: Value(input.notes?.trim()),
        isActive: Value(input.isActive),
        updatedAt: Value(now),
      ),
    );

    return rows > 0;
  }

  /// Toggles active status of a supplier.
  Future<bool> toggleSupplierStatus(int id, bool isActive) async {
    final now = _clock.now();

    final rows = await (_db.update(_db.suppliers)..where((s) => s.id.equals(id))).write(
      SuppliersCompanion(
        isActive: Value(isActive),
        updatedAt: Value(now),
      ),
    );

    return rows > 0;
  }

  /// Retrieves a supplier by ID.
  Future<Supplier?> getSupplierById(int id) async {
    return (_db.select(_db.suppliers)..where((s) => s.id.equals(id))).getSingleOrNull();
  }

  /// Streams all suppliers, optionally filtered by active status.
  Stream<List<Supplier>> watchAllSuppliers({bool activeOnly = false}) {
    final query = _db.select(_db.suppliers);
    if (activeOnly) {
      query.where((s) => s.isActive.equals(true));
    }
    query.orderBy([(s) => OrderingTerm.asc(s.name)]);
    return query.watch();
  }

  /// Fetches all suppliers, optionally filtered by active status.
  Future<List<Supplier>> getAllSuppliers({bool activeOnly = false}) async {
    final query = _db.select(_db.suppliers);
    if (activeOnly) {
      query.where((s) => s.isActive.equals(true));
    }
    query.orderBy([(s) => OrderingTerm.asc(s.name)]);
    return query.get();
  }

  /// Searches suppliers by normalized name or phone.
  Future<List<Supplier>> searchSuppliers(String query, {bool activeOnly = false}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return getAllSuppliers(activeOnly: activeOnly);
    }

    final normalized = TextNormalizer.normalize(trimmed);
    final all = await getAllSuppliers(activeOnly: activeOnly);

    return all.where((s) {
      final nameNorm = TextNormalizer.normalize(s.name);
      if (nameNorm.contains(normalized)) return true;
      if (s.phone != null && s.phone!.contains(trimmed)) return true;
      return false;
    }).toList();
  }

  /// Retrieves a supplier with purchase statistics.
  Future<SupplierWithStats?> getSupplierWithStats(int id) async {
    final supplier = await getSupplierById(id);
    if (supplier == null) return null;

    final receipts = await (_db.select(_db.stockReceipts)
          ..where((r) => r.supplierId.equals(id))
          ..orderBy([(r) => OrderingTerm.desc(r.createdAt)]))
        .get();

    final totalPurchases = receipts.fold<int>(0, (sum, r) => sum + r.totalCost);
    final lastReceiptAt = receipts.isNotEmpty ? receipts.first.createdAt : null;

    return SupplierWithStats(
      supplier: supplier,
      receiptsCount: receipts.length,
      totalPurchasesPiasters: totalPurchases,
      lastReceiptAt: lastReceiptAt,
    );
  }

  /// Streams suppliers with their purchase statistics.
  Stream<List<SupplierWithStats>> watchSuppliersWithStats({bool activeOnly = false}) {
    return watchAllSuppliers(activeOnly: activeOnly).asyncMap((suppliers) async {
      final list = <SupplierWithStats>[];
      for (final s in suppliers) {
        final stats = await getSupplierWithStats(s.id);
        if (stats != null) {
          list.add(stats);
        }
      }
      return list;
    });
  }
}
