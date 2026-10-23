import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audit/audit_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/db/app_database.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/utils/providers.dart';
import '../domain/models/shift_models.dart';
import '../domain/services/shift_guard.dart';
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

final shiftGuardProvider = Provider<ShiftGuard>((ref) {
  final shiftService = ref.watch(shiftServiceProvider);
  return ShiftGuard(shiftService: shiftService);
});

/// Reactive stream of currently open shift on this device.
final openShiftStreamProvider = StreamProvider<Shift?>((ref) {
  final shiftRepo = ref.watch(shiftRepositoryProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final deviceId = settingsRepo.getString(SettingsKeys.deviceCode, defaultValue: 'A');
  return shiftRepo.watchOpenShift(deviceId);
});

/// Reactive stream of cash movements for the active open shift.
final activeShiftMovementsProvider = StreamProvider<List<CashMovement>>((ref) {
  final openShiftAsync = ref.watch(openShiftStreamProvider);
  final shift = openShiftAsync.value;
  if (shift == null) return Stream.value(const []);

  final shiftRepo = ref.watch(shiftRepositoryProvider);
  return shiftRepo.watchMovements(shift.id);
});

/// Computed expected cash summary for the active shift.
final activeShiftSummaryProvider = FutureProvider<ShiftCashSummary?>((ref) async {
  final openShiftAsync = ref.watch(openShiftStreamProvider);
  // Re-fetch whenever movements or invoices change
  ref.watch(activeShiftMovementsProvider);
  final shift = openShiftAsync.value;
  if (shift == null) return null;

  final shiftService = ref.watch(shiftServiceProvider);
  return shiftService.computeExpectedCash(shift.id);
});

/// Reactive stream of closed shifts on this device.
final closedShiftsStreamProvider = StreamProvider<List<Shift>>((ref) {
  final shiftRepo = ref.watch(shiftRepositoryProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final deviceId = settingsRepo.getString(SettingsKeys.deviceCode, defaultValue: 'A');
  return shiftRepo.watchClosed(deviceId: deviceId);
});

/// Check whether active shift is over 24 hours.
final activeShiftOver24hProvider = FutureProvider<bool>((ref) async {
  final openShiftAsync = ref.watch(openShiftStreamProvider);
  final shift = openShiftAsync.value;
  if (shift == null) return false;

  final shiftService = ref.watch(shiftServiceProvider);
  return shiftService.isShiftOver24h(shift.id);
});
