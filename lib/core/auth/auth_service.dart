import 'dart:convert';

import '../audit/audit_actions.dart';
import '../audit/audit_service.dart';
import '../db/app_database.dart';
import '../errors/app_exception.dart';
import '../settings/settings_keys.dart';
import '../settings/settings_repository.dart';
import '../utils/clock.dart';
import 'permission_service.dart';
import 'pin_hasher.dart';
import 'role.dart';
import 'user_repository.dart';

class AuthService {
  AuthService({
    required this.userRepository,
    required this.settingsRepo,
    required this.auditService,
    this.permissionService = const PermissionService(),
    this.onUserChanged,
    Clock? clock,
    PinHasher? pinHasher,
  })  : _clock = clock ?? const SystemClock(),
        _pinHasher = pinHasher ?? PinHasher();

  final UserRepository userRepository;
  final SettingsRepository settingsRepo;
  final AuditService auditService;
  final PermissionService permissionService;
  final void Function(User? user)? onUserChanged;
  final Clock _clock;
  final PinHasher _pinHasher;

  User? _currentUser;
  DateTime? _lastActivityTime;

  User? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  UserRole? get currentRole =>
      _currentUser != null ? UserRole.fromValue(_currentUser!.role) : null;

  /// Records user activity to keep auto-lock timer fresh.
  void recordActivity() {
    _lastActivityTime = _clock.now();
  }

  /// Calculates remaining lockout seconds for a given [user]. Returns 0 if not locked.
  int getLockoutRemainingSeconds(User user) {
    if (user.lockedUntil == null) return 0;
    final diff = user.lockedUntil!.toUtc().difference(_clock.now().toUtc()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  /// Calculates lockout duration in seconds based on consecutive [failedAttempts].
  /// 5 failures -> 30s
  /// 6 failures -> 60s
  /// 7 failures -> 300s (5m)
  /// >=8 failures -> 900s (15m)
  int calculateLockoutDurationSeconds(int failedAttempts) {
    if (failedAttempts < 5) return 0;
    if (failedAttempts == 5) return 30;
    if (failedAttempts == 6) return 60;
    if (failedAttempts == 7) return 300;
    return 900;
  }

  /// Authenticates [user] using their [pin].
  /// Enforces lockout schedule and early rejection during active lockouts.
  Future<User> login({
    required int userId,
    required String pin,
  }) async {
    final user = await userRepository.getUserById(userId);
    if (user == null || !user.isActive) {
      throw const NotFoundException(
        entity: 'user',
        message: 'المستخدم غير موجود أو تم تعطيل حسابه',
      );
    }

    // 1. Check if user is currently locked out
    final remaining = getLockoutRemainingSeconds(user);
    if (remaining > 0) {
      throw LockoutException(
        remainingSeconds: remaining,
        message:
            'الحساب مقفول مؤقتاً بسبب تكرار المحاولات الخاطئة. يرجى الانتظار $remaining ثانية.',
      );
    }

    // 2. Constant-time PIN verification
    final isMatch = await _pinHasher.verifyPin(
      pin,
      user.pinSalt,
      user.pinHash,
    );

    if (!isMatch) {
      // Increment failed attempts and apply lockout escalation
      final newFailed = user.failedAttempts + 1;
      final lockDuration = calculateLockoutDurationSeconds(newFailed);
      final lockedUntil = lockDuration > 0
          ? _clock.now().toUtc().add(Duration(seconds: lockDuration))
          : null;

      await userRepository.updateLockout(
        id: user.id,
        failedAttempts: newFailed,
        lockedUntil: lockedUntil,
      );

      if (lockDuration > 0) {
        await auditService.log(
          action: AuditActions.authLockout,
          entity: 'user',
          entityId: user.id,
          details: {
            'failed_attempts': newFailed,
            'duration_seconds': lockDuration,
          },
        );
        throw LockoutException(
          remainingSeconds: lockDuration,
          message:
              'تم قفل الحساب لمدة $lockDuration ثانية بعد $newFailed محاولات خاطئة متتالية.',
        );
      }

      throw const ValidationException(
        field: 'pin',
        key: 'invalid_pin',
        message: 'الرقم السري غير صحيح',
      );
    }

    // 3. Reset failed attempts and clear lockout on success
    if (user.failedAttempts > 0 || user.lockedUntil != null) {
      await userRepository.updateLockout(
        id: user.id,
        failedAttempts: 0,
        lockedUntil: null,
      );
    }

    final freshUser = (await userRepository.getUserById(userId))!;
    _currentUser = freshUser;
    _lastActivityTime = _clock.now();
    onUserChanged?.call(freshUser);

    await auditService.log(
      action: AuditActions.authLogin,
      entity: 'user',
      entityId: user.id,
      details: {'name': user.name, 'role': user.role},
    );

    return freshUser;
  }

  /// Verifies a supervisor (manager or owner) PIN for approvals (e.g. price override or void).
  Future<User?> verifySupervisorPin(String pin) async {
    final allUsers = await userRepository.getAllUsers();
    final supervisors = allUsers.where((u) =>
        u.isActive &&
        (u.role == UserRole.owner.value || u.role == UserRole.manager.value));

    for (final sup in supervisors) {
      if (getLockoutRemainingSeconds(sup) > 0) continue;
      final isMatch = await _pinHasher.verifyPin(pin, sup.pinSalt, sup.pinHash);
      if (isMatch) {
        return sup;
      }
    }
    return null;
  }

  /// Resets the owner PIN using the recovery code provided during initial setup.
  Future<void> resetOwnerPinWithRecoveryCode({
    required String recoveryCode,
    required String newPin,
  }) async {
    final cleanCode = recoveryCode.trim().toUpperCase();
    final storedHashStr = settingsRepo.getString(SettingsKeys.recoveryCodeHash);
    final storedSaltStr = settingsRepo.getString(SettingsKeys.recoveryCodeSalt);

    if (storedHashStr.isEmpty || storedSaltStr.isEmpty) {
      throw const BusinessRuleException(
        key: 'no_recovery_code',
        message: 'لا يوجد كود استرداد مسجل في هذا الجهاز',
      );
    }

    final storedHash = base64Decode(storedHashStr);
    final storedSalt = base64Decode(storedSaltStr);

    final isValid = await _pinHasher.verifyPin(cleanCode, storedSalt, storedHash);
    if (!isValid) {
      throw const ValidationException(
        field: 'recovery_code',
        key: 'invalid_recovery_code',
        message: 'كود الاسترداد غير صحيح',
      );
    }

    final allUsers = await userRepository.getAllUsers(includeDeactivated: true);
    final owner = allUsers.firstWhere(
      (u) => u.role == UserRole.owner.value && u.isActive,
      orElse: () => allUsers.firstWhere((u) => u.role == UserRole.owner.value),
    );

    await userRepository.changePin(id: owner.id, newPin: newPin);

    await auditService.log(
      action: AuditActions.authRecoveryReset,
      entity: 'user',
      entityId: owner.id,
      details: {'owner_id': owner.id},
    );
  }

  /// Locks the app and terminates the active user session.
  void lock() {
    if (_currentUser != null) {
      final userId = _currentUser!.id;
      _currentUser = null;
      _lastActivityTime = null;
      onUserChanged?.call(null);

      auditService.log(
        action: AuditActions.authLogout,
        entity: 'user',
        entityId: userId,
      );
    }
  }

  /// Checks whether auto-lock inactivity threshold has been exceeded.
  void checkInactivity() {
    if (_currentUser == null) return;
    final autoLockMins = int.tryParse(
          settingsRepo.getString(SettingsKeys.autoLockMinutes),
        ) ??
        5;

    if (autoLockMins <= 0) return; // Disabled

    if (_lastActivityTime != null) {
      final inactiveDuration = _clock.now().difference(_lastActivityTime!);
      if (inactiveDuration >= Duration(minutes: autoLockMins)) {
        lock();
      }
    }
  }
}
