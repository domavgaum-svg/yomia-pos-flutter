import 'dart:convert';
import 'package:drift/drift.dart';
import '../db/app_database.dart';
import '../utils/clock.dart';

class AuditService {
  AuditService({
    required this.db,
    Clock? clock,
  }) : _clock = clock ?? const SystemClock();

  final AppDatabase db;
  final Clock _clock;

  static const Set<String> _sensitiveKeys = {
    'pin',
    'pinhash',
    'pinsalt',
    'pin_hash',
    'pin_salt',
    'recoverycode',
    'recovery_code',
    'password',
    'token',
    'secret',
  };

  /// Writes an immutable audit entry to the audit log.
  ///
  /// Can be used standalone or inside a database transaction via [executor].
  /// When executed inside an outer transaction, any rollback of that transaction
  /// rolls back this audit log entry as well.
  Future<int> log({
    required String action,
    int? userId,
    String? entity,
    int? entityId,
    Map<String, dynamic>? details,
    DatabaseConnectionUser? executor,
  }) async {
    final now = _clock.now().toUtc();
    String? detailsJson;

    if (details != null && details.isNotEmpty) {
      final sanitized = <String, dynamic>{};
      for (final entry in details.entries) {
        final keyLower = entry.key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        if (!_sensitiveKeys.contains(keyLower)) {
          sanitized[entry.key] = entry.value;
        }
      }
      detailsJson = jsonEncode(sanitized);
    }

    final targetDb = executor is AppDatabase ? executor : db;

    return await targetDb.into(targetDb.auditLogs).insert(
          AuditLogsCompanion.insert(
            action: action,
            userId: Value(userId),
            entity: Value(entity),
            entityId: Value(entityId),
            details: Value(detailsJson),
            createdAt: now,
          ),
        );
  }
}
