import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import 'shift_service.dart';

/// Exception thrown when an operation requires an open shift but none exists.
class NoOpenShiftException extends BusinessRuleException {
  const NoOpenShiftException({
    super.key = 'no_open_shift',
    super.message = 'لا توجد وردية مفتوحة حالياً، يرجى فتح وردية أولاً',
  });
}

/// Enforces Golden Rule 7: "No sale without an open shift" across all domain services
/// (sale, return, void, customer payment, cash movement).
class ShiftGuard {
  const ShiftGuard({required this.shiftService});

  final ShiftService shiftService;

  /// Returns the current open [Shift] or throws [NoOpenShiftException].
  Future<Shift> requireOpenShift({String? deviceId}) async {
    final shift = await shiftService.getCurrentShift(deviceId: deviceId);
    if (shift == null || shift.status != 'open') {
      throw const NoOpenShiftException();
    }
    return shift;
  }

  /// Verifies an already retrieved [shift] instance is non-null and open.
  Shift check(Shift? shift) {
    if (shift == null || shift.status != 'open') {
      throw const NoOpenShiftException();
    }
    return shift;
  }
}
