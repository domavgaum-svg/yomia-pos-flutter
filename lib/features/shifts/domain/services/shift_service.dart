import 'package:drift/drift.dart';

import '../../../../core/audit/audit_actions.dart';
import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../data/shift_repository.dart';
import '../models/shift_models.dart';

/// Business logic service for shift lifecycle and cash drawer movements.
///
/// Implements all rules in `docs/03_BUSINESS_RULES.md §4`:
/// - Single open shift per device.
/// - Opening cash defaults to previous counted cash.
/// - Cash movements require open shift, amount > 0, non-empty reason.
/// - Accurate expected cash formula.
/// - Closing freezes numbers in a single transaction, enforces difference alert.
/// - Closed shifts are strictly immutable.
class ShiftService {
  const ShiftService({
    required this.db,
    required this.shiftRepo,
    required this.settingsRepo,
    required this.auditService,
    required this.permissionService,
    required this.clock,
    required this.uuidGenerator,
  });

  final AppDatabase db;
  final ShiftRepository shiftRepo;
  final SettingsRepository settingsRepo;
  final AuditService auditService;
  final PermissionService permissionService;
  final Clock clock;
  final UuidGenerator uuidGenerator;

  /// Returns the current device code from settings (default 'A').
  String get _currentDeviceCode =>
      settingsRepo.getString(SettingsKeys.deviceCode, defaultValue: 'A');

  /// Suggests opening cash: last closed shift's counted cash, or 0.
  Future<int> getSuggestedOpeningCash({String? deviceId}) async {
    final devId = deviceId ?? _currentDeviceCode;
    final lastClosed = await shiftRepo.findLastClosedShift(devId);
    return lastClosed?.countedCash ?? 0;
  }

  /// Returns the currently open shift on [deviceId], or null.
  Future<Shift?> getCurrentShift({String? deviceId}) {
    final devId = deviceId ?? _currentDeviceCode;
    return shiftRepo.findOpenShift(devId);
  }

  /// Asserts that a shift is currently open on [deviceId] and returns it.
  ///
  /// Throws [BusinessRuleException] if no shift is open.
  Future<Shift> requireOpenShift({String? deviceId}) async {
    final shift = await getCurrentShift(deviceId: deviceId);
    if (shift == null) {
      throw const BusinessRuleException(
        key: 'no_open_shift',
        message: 'لا توجد وردية مفتوحة حالياً، يرجى فتح وردية أولاً',
      );
    }
    return shift;
  }

  /// Opens a new shift for [deviceId].
  ///
  /// - Enforces permission [Permission.shiftManage].
  /// - Enforces openingCash >= 0.
  /// - Enforces single open shift per device (throws if one is open).
  /// - Persists shift and writes audit log in one transaction.
  Future<Shift> openShift({
    required int userId,
    required UserRole userRole,
    int? openingCash,
    String? note,
    String? deviceId,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.shiftManage,
    );

    final devId = deviceId ?? _currentDeviceCode;
    final actualOpening = openingCash ?? await getSuggestedOpeningCash(deviceId: devId);

    if (actualOpening < 0) {
      throw const ValidationException(
        field: 'openingCash',
        key: 'negative_opening_cash',
        message: 'مبلغ بداية الوردية لا يمكن أن يكون سالباً',
      );
    }

    return db.transaction(() async {
      final existing = await shiftRepo.findOpenShift(devId);
      if (existing != null) {
        throw const BusinessRuleException(
          key: 'shift_already_open',
          message: 'توجد وردية مفتوحة بالفعل على هذا الجهاز',
        );
      }

      final shiftUuid = uuidGenerator.v4();
      final now = clock.now().toUtc();

      final shiftId = await shiftRepo.insertShift(
        ShiftsCompanion.insert(
          uuid: shiftUuid,
          deviceId: devId,
          openedBy: userId,
          openedAt: now,
          openingCash: actualOpening,
          status: 'open',
          note: Value(note?.trim()),
        ),
      );

      await auditService.log(
        action: AuditActions.shiftOpen,
        userId: userId,
        entity: 'shift',
        entityId: shiftId,
        details: {
          'opening_cash': actualOpening,
          'device_id': devId,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );

      final created = await shiftRepo.findById(shiftId);
      return created!;
    });
  }

  /// Records a cash movement (expense, withdrawal, deposit, supplier_payment).
  ///
  /// - Enforces [Permission.shiftManage].
  /// - Verifies that the shift is currently open.
  /// - Enforces amount > 0 and non-empty reason.
  /// - Persists movement and audit in one transaction.
  Future<CashMovement> recordCashMovement({
    required int shiftId,
    required int userId,
    required UserRole userRole,
    required CashMovementType type,
    required int amount,
    required String reason,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.shiftManage,
    );

    final shift = await shiftRepo.findById(shiftId);
    if (shift == null) {
      throw const NotFoundException(
        entity: 'shift',
        message: 'الوردية غير موجودة',
      );
    }

    if (shift.status != 'open') {
      throw const BusinessRuleException(
        key: 'shift_closed',
        message: 'لا يمكن تسجيل حركة نقدية في وردية مغلقة',
      );
    }

    if (amount <= 0) {
      throw const ValidationException(
        field: 'amount',
        key: 'invalid_amount',
        message: 'المبلغ يجب أن يكون أكبر من صفر',
      );
    }

    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const ValidationException(
        field: 'reason',
        key: 'empty_reason',
        message: 'سبب الحركة النقدية مطلوب ولا يمكن تركه فارغاً',
      );
    }

    return db.transaction(() async {
      final movementUuid = uuidGenerator.v4();
      final now = clock.now().toUtc();

      final movementId = await shiftRepo.insertCashMovement(
        CashMovementsCompanion.insert(
          uuid: movementUuid,
          shiftId: shiftId,
          type: type.value,
          amount: amount,
          reason: cleanReason,
          userId: userId,
          createdAt: now,
        ),
      );

      await auditService.log(
        action: AuditActions.shiftCashMovement,
        userId: userId,
        entity: 'cash_movement',
        entityId: movementId,
        details: {
          'shift_id': shiftId,
          'type': type.value,
          'amount': amount,
          'reason': cleanReason,
        },
      );

      final movements = await shiftRepo.listMovements(shiftId);
      return movements.firstWhere((m) => m.id == movementId);
    });
  }

  /// Computes expected cash for a shift using the authoritative formula.
  Future<ShiftCashSummary> computeExpectedCash(int shiftId) {
    return shiftRepo.computeExpectedCash(shiftId);
  }

  /// Closes an open shift.
  ///
  /// - Enforces [Permission.shiftManage].
  /// - Opener rule: cashier can only close shifts opened by themselves;
  ///   managers/owners can close any shift.
  /// - Freezes expectedCash, countedCash, difference, closedBy, closedAt, status='closed'.
  /// - If |difference| >= threshold (from settings, default 5000 piasters),
  ///   requires a non-empty note explaining the discrepancy.
  /// - Atomic transaction + audit log.
  /// - Throws if shift is already closed (idempotency safety / immutability).
  Future<Shift> closeShift({
    required int shiftId,
    required int userId,
    required UserRole userRole,
    required int countedCash,
    String? note,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.shiftManage,
    );

    if (countedCash < 0) {
      throw const ValidationException(
        field: 'countedCash',
        key: 'negative_counted_cash',
        message: 'المبلغ المحصي في الدرج لا يمكن أن يكون سالباً',
      );
    }

    return db.transaction(() async {
      final shift = await shiftRepo.findById(shiftId);
      if (shift == null) {
        throw const NotFoundException(
          entity: 'shift',
          message: 'الوردية غير موجودة',
        );
      }

      if (shift.status != 'open') {
        throw const BusinessRuleException(
          key: 'shift_already_closed',
          message: 'الوردية مغلقة بالفعل ولا يمكن إغلاقها مرة أخرى',
        );
      }

      // Cashiers cannot close shifts opened by someone else
      if (userRole == UserRole.cashier && shift.openedBy != userId) {
        throw const PermissionDeniedException(
          permission: 'shiftManage',
          message: 'لا يمكن للكاشير إغلاق وردية فتحها مستخدم آخر',
        );
      }

      final summary = await shiftRepo.computeExpectedCash(shiftId);
      final difference = countedCash - summary.expectedCash;

      final threshold = settingsRepo.getInt(
        SettingsKeys.shiftDifferenceAlert,
        defaultValue: 5000,
      );

      final cleanNote = note?.trim();
      if (difference.abs() >= threshold && (cleanNote == null || cleanNote.isEmpty)) {
        throw ValidationException(
          field: 'note',
          key: 'note_required_for_difference',
          message: 'يجب كتابة سبب العجز أو الزيادة في الوردية عند تجاوز حد التنبيه ($threshold قرش)',
          details: {
            'difference': difference,
            'threshold': threshold,
          },
        );
      }
      final now = clock.now().toUtc();

      await shiftRepo.updateShift(
        ShiftsCompanion(
          id: Value(shiftId),
          status: const Value('closed'),
          closedBy: Value(userId),
          closedAt: Value(now),
          expectedCash: Value(summary.expectedCash),
          countedCash: Value(countedCash),
          difference: Value(difference),
          note: Value(cleanNote),
        ),
      );

      await auditService.log(
        action: AuditActions.shiftClose,
        userId: userId,
        entity: 'shift',
        entityId: shiftId,
        details: {
          'opening_cash': summary.openingCash,
          'expected_cash': summary.expectedCash,
          'counted_cash': countedCash,
          'difference': difference,
          'closed_by': userId,
          if (cleanNote != null && cleanNote.isNotEmpty) 'note': cleanNote,
        },
      );

      final closed = await shiftRepo.findById(shiftId);
      return closed!;
    });
  }

  /// Returns true if the shift has been open for 24 hours or more.
  Future<bool> isShiftOver24h(int shiftId) {
    return shiftRepo.isOver24h(shiftId, clock.now().toUtc());
  }

  /// Returns true if the current open shift has been open for >= 24 hours.
  Future<bool> isCurrentShiftOver24h({String? deviceId}) async {
    final current = await getCurrentShift(deviceId: deviceId);
    if (current == null) return false;
    return isShiftOver24h(current.id);
  }

  /// Lists closed shifts with pagination, newest first.
  Future<List<Shift>> listClosedShifts({
    String? deviceId,
    int limit = 50,
    int offset = 0,
  }) {
    final devId = deviceId ?? _currentDeviceCode;
    return shiftRepo.listClosed(deviceId: devId, limit: limit, offset: offset);
  }

  /// Lists all cash movements for a shift.
  Future<List<CashMovement>> listMovements(int shiftId) {
    return shiftRepo.listMovements(shiftId);
  }
}
