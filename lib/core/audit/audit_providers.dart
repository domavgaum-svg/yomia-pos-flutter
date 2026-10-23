import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../db/app_database.dart';
import '../settings/settings_providers.dart';
import '../utils/providers.dart';
import 'audit_repository.dart';
import 'audit_service.dart';

final auditServiceProvider = Provider<AuditService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(clockProvider);
  return AuditService(db: db, clock: clock);
});

final auditRepositoryProvider = Provider<AuditRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return AuditRepository(db);
});

final recentAuditLogsProvider = StreamProvider<List<AuditLog>>((ref) {
  final repo = ref.watch(auditRepositoryProvider);
  return repo.watchRecent();
});
