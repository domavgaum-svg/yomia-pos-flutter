import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audit/audit_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/db/app_database.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/utils/providers.dart';
import '../domain/services/shift_service.dart';
import 'shift_repository.dart';

final shiftRepositoryProvider = Provider<ShiftRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ShiftRepository(db: db);
});

final shiftServiceProvider = Provider<ShiftService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final shiftRepo = ref.watch(shiftRepositoryProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final auditService = ref.watch(auditServiceProvider);
  final permissionService = ref.watch(permissionServiceProvider);
  final clock = ref.watch(clockProvider);
  final uuid = ref.watch(uuidProvider);

  return ShiftService(
    db: db,
    shiftRepo: shiftRepo,
    settingsRepo: settingsRepo,
    auditService: auditService,
    permissionService: permissionService,
    clock: clock,
    uuidGenerator: uuid,
  );
});

/// Stream or future of the currently open shift.
final currentShiftProvider = FutureProvider<Shift?>((ref) async {
  final shiftService = ref.watch(shiftServiceProvider);
  return shiftService.getCurrentShift();
});
