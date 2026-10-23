import 'package:drift/drift.dart';

import '../../../../core/audit/audit_actions.dart';
import '../../../../core/audit/audit_service.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../domain/models/catalog_models.dart';

class UnitRepository {
  UnitRepository({
    required this.db,
    required this.auditService,
  });

  final AppDatabase db;
  final AuditService auditService;

  /// Cleans and normalizes unit name.
  static String cleanName(String name) {
    return name.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Retrieves all units.
  Future<List<Unit>> getAllUnits() async {
    final query = db.select(db.units)
      ..orderBy([
        (u) => OrderingTerm.desc(u.isSystem),
        (u) => OrderingTerm.asc(u.name),
      ]);
    return query.get();
  }

  /// Watches all units as a stream.
  Stream<List<Unit>> watchUnits() {
    final query = db.select(db.units)
      ..orderBy([
        (u) => OrderingTerm.desc(u.isSystem),
        (u) => OrderingTerm.asc(u.name),
      ]);
    return query.watch();
  }

  /// Watches units along with the count of products using each unit.
  Stream<List<UnitWithCount>> watchUnitsWithCount() {
    final countCol = db.products.id.count();
    final query = db.select(db.units).join([
      leftOuterJoin(
        db.products,
        db.products.unitId.equalsExp(db.units.id),
      ),
    ]);

    query
      ..groupBy([db.units.id])
      ..addColumns([countCol])
      ..orderBy([
        OrderingTerm.desc(db.units.isSystem),
        OrderingTerm.asc(db.units.name),
      ]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final unit = row.readTable(db.units);
        final count = row.read(countCol) ?? 0;
        return UnitWithCount(unit: unit, productCount: count);
      }).toList();
    });
  }

  /// Finds a unit by ID.
  Future<Unit?> getUnitById(int id) async {
    final query = db.select(db.units)..where((u) => u.id.equals(id));
    return query.getSingleOrNull();
  }

  /// Counts products referencing this unit.
  Future<int> countProductsUsingUnit(int unitId) async {
    final countCol = db.products.id.count();
    final query = db.selectOnly(db.products)
      ..where(db.products.unitId.equals(unitId))
      ..addColumns([countCol]);
    final row = await query.getSingle();
    return row.read(countCol) ?? 0;
  }

  /// Creates a new custom unit.
  Future<Unit> createUnit({
    required String name,
    bool allowFraction = false,
    int? userId,
  }) async {
    final cleaned = cleanName(name);
    _validateName(cleaned);

    await _ensureUniqueName(cleaned);

    return db.transaction(() async {
      final companion = UnitsCompanion.insert(
        name: cleaned,
        allowFraction: Value(allowFraction),
        isSystem: const Value(false),
      );

      final id = await db.into(db.units).insert(companion);
      final created = (await getUnitById(id))!;

      await auditService.log(
        action: AuditActions.unitCreate,
        userId: userId,
        entity: 'unit',
        entityId: id,
        details: {
          'name': cleaned,
          'allow_fraction': allowFraction,
        },
      );

      return created;
    });
  }

  /// Updates an existing custom unit.
  Future<Unit> updateUnit(
    int id, {
    String? name,
    bool? allowFraction,
    int? userId,
  }) async {
    final existing = await getUnitById(id);
    if (existing == null) {
      throw const NotFoundException(
        entity: 'unit',
        message: 'وحدة القياس المطلوبة غير موجودة',
        key: 'unit_not_found',
      );
    }

    if (existing.isSystem) {
      throw const ValidationException(
        field: 'is_system',
        message: 'لا يمكن تعديل وحدات القياس الأساسية في النظام',
        key: 'system_unit_immutable',
      );
    }

    String finalName = existing.name;
    if (name != null) {
      final cleaned = cleanName(name);
      _validateName(cleaned);
      if (cleaned.toLowerCase() != existing.name.toLowerCase()) {
        await _ensureUniqueName(cleaned, excludeId: id);
      }
      finalName = cleaned;
    }

    final finalAllowFraction = allowFraction ?? existing.allowFraction;

    return db.transaction(() async {
      await (db.update(db.units)..where((u) => u.id.equals(id))).write(
        UnitsCompanion(
          name: Value(finalName),
          allowFraction: Value(finalAllowFraction),
        ),
      );

      final updated = (await getUnitById(id))!;

      await auditService.log(
        action: AuditActions.unitUpdate,
        userId: userId,
        entity: 'unit',
        entityId: id,
        details: {
          'name': finalName,
          'allow_fraction': finalAllowFraction,
        },
      );

      return updated;
    });
  }

  /// Deletes a custom unit if not in use.
  Future<void> deleteUnit(int id, {int? userId}) async {
    final existing = await getUnitById(id);
    if (existing == null) {
      throw const NotFoundException(
        entity: 'unit',
        message: 'وحدة القياس المطلوبة غير موجودة',
        key: 'unit_not_found',
      );
    }

    if (existing.isSystem) {
      throw const ValidationException(
        field: 'is_system',
        message: 'لا يمكن حذف وحدات القياس الأساسية في النظام',
        key: 'cannot_delete_system_unit',
      );
    }

    final productCount = await countProductsUsingUnit(id);
    if (productCount > 0) {
      throw ValidationException(
        field: 'unit_id',
        message: 'لا يمكن حذف وحدة قياس مرتبطة بمنتجات مسجلة ($productCount منتج)',
        key: 'unit_has_products',
      );
    }

    await db.transaction(() async {
      await (db.delete(db.units)..where((u) => u.id.equals(id))).go();
      await auditService.log(
        action: AuditActions.unitDelete,
        userId: userId,
        entity: 'unit',
        entityId: id,
        details: {'name': existing.name},
      );
    });
  }

  void _validateName(String name) {
    if (name.isEmpty) {
      throw const ValidationException(
        field: 'name',
        message: 'اسم وحدة القياس مطلوب ولا يمكن تركه فارغاً',
        key: 'unit_name_required',
      );
    }
    if (name.length > 60) {
      throw const ValidationException(
        field: 'name',
        message: 'اسم وحدة القياس يجب ألا يتجاوز 60 حرفاً',
        key: 'unit_name_too_long',
      );
    }
  }

  Future<void> _ensureUniqueName(String name, {int? excludeId}) async {
    final all = await db.select(db.units).get();
    final nameLower = name.toLowerCase();
    final duplicate = all.any((u) {
      if (excludeId != null && u.id == excludeId) return false;
      return u.name.trim().toLowerCase() == nameLower;
    });

    if (duplicate) {
      throw const ValidationException(
        field: 'name',
        message: 'توجد وحدة قياس أخرى بنفس هذا الاسم بالفعل',
        key: 'duplicate_unit_name',
      );
    }
  }
}
