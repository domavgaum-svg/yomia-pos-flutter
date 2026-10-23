import 'package:drift/drift.dart';
import '../db/app_database.dart';

class AuditRepository {
  AuditRepository(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$AuditLogsTable, AuditLog> _buildFilteredQuery({
    String? action,
    String? entity,
    int? entityId,
    int? userId,
    DateTime? from,
    DateTime? to,
  }) {
    final query = _db.select(_db.auditLogs);

    if (action != null) {
      query.where((t) => t.action.equals(action));
    }
    if (entity != null) {
      query.where((t) => t.entity.equals(entity));
    }
    if (entityId != null) {
      query.where((t) => t.entityId.equals(entityId));
    }
    if (userId != null) {
      query.where((t) => t.userId.equals(userId));
    }
    if (from != null) {
      query.where(
          (t) => t.createdAt.isBiggerOrEqualValue(from.toUtc().millisecondsSinceEpoch));
    }
    if (to != null) {
      query.where(
          (t) => t.createdAt.isSmallerOrEqualValue(to.toUtc().millisecondsSinceEpoch));
    }

    return query;
  }

  /// Retrieves a paged list of audit logs matching optional filters,
  /// sorted newest first.
  Future<List<AuditLog>> getLogs({
    int limit = 50,
    int offset = 0,
    String? action,
    String? entity,
    int? entityId,
    int? userId,
    DateTime? from,
    DateTime? to,
  }) async {
    final query = _buildFilteredQuery(
      action: action,
      entity: entity,
      entityId: entityId,
      userId: userId,
      from: from,
      to: to,
    );

    query
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..limit(limit, offset: offset);

    return await query.get();
  }

  /// Counts the total number of audit logs matching optional filters.
  Future<int> countLogs({
    String? action,
    String? entity,
    int? entityId,
    int? userId,
    DateTime? from,
    DateTime? to,
  }) async {
    final countExp = _db.auditLogs.id.count();
    final query = _db.selectOnly(_db.auditLogs)..addColumns([countExp]);

    if (action != null) {
      query.where(_db.auditLogs.action.equals(action));
    }
    if (entity != null) {
      query.where(_db.auditLogs.entity.equals(entity));
    }
    if (entityId != null) {
      query.where(_db.auditLogs.entityId.equals(entityId));
    }
    if (userId != null) {
      query.where(_db.auditLogs.userId.equals(userId));
    }
    if (from != null) {
      query.where(_db.auditLogs.createdAt
          .isBiggerOrEqualValue(from.toUtc().millisecondsSinceEpoch));
    }
    if (to != null) {
      query.where(_db.auditLogs.createdAt
          .isSmallerOrEqualValue(to.toUtc().millisecondsSinceEpoch));
    }

    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  /// Watches the most recent audit log entries.
  Stream<List<AuditLog>> watchRecent({int limit = 50}) {
    return (_db.select(_db.auditLogs)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(limit))
        .watch();
  }
}
