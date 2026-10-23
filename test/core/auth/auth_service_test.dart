import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_service.dart';
import 'package:kashir_pos/core/auth/pin_hasher.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/auth/user_repository.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late SettingsRepository settingsRepo;
  late PinHasher pinHasher;
  late UserRepository userRepo;
  late AuthService authService;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    pinHasher = PinHasher(iterations: 10); // Fast for unit tests
    userRepo = UserRepository(
      db: db,
      auditService: auditService,
      clock: clock,
      pinHasher: pinHasher,
    );
    authService = AuthService(
      userRepository: userRepo,
      settingsRepo: settingsRepo,
      auditService: auditService,
      clock: clock,
      pinHasher: pinHasher,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('AuthService - F8 PIN, Lockout Escalation & Security Tests', () {
    test('Successful login sets currentUser and resets failed attempts', () async {
      final userId = await userRepo.createUser(
        name: 'كاشير مروان',
        role: UserRole.cashier,
        pin: '1234',
      );

      // Intentionally fail once
      await expectLater(
        authService.login(userId: userId, pin: '9999'),
        throwsA(isA<ValidationException>().having((e) => e.key, 'key', 'invalid_pin')),
      );

      var user = await userRepo.getUserById(userId);
      expect(user!.failedAttempts, 1);

      // Now login correctly
      final loggedIn = await authService.login(userId: userId, pin: '1234');
      expect(loggedIn.id, userId);
      expect(authService.isAuthenticated, isTrue);
      expect(authService.currentUser?.id, userId);

      user = await userRepo.getUserById(userId);
      expect(user!.failedAttempts, 0);
      expect(user.lockedUntil, isNull);
    });

    test('Lockout escalation schedule: 5 fails -> 30s, 6 fails -> 60s, 7 fails -> 5m, 8 fails -> 15m', () async {
      final userId = await userRepo.createUser(
        name: 'علي',
        role: UserRole.cashier,
        pin: '4321',
      );

      // Attempts 1..4: failed attempts increment, no lockout
      for (var i = 1; i <= 4; i++) {
        await expectLater(
          authService.login(userId: userId, pin: '0000'),
          throwsA(isA<ValidationException>()),
        );
        final u = await userRepo.getUserById(userId);
        expect(u!.failedAttempts, i);
        expect(u.lockedUntil, isNull);
      }

      // 5th failed attempt: triggers 30-second lockout
      await expectLater(
        authService.login(userId: userId, pin: '0000'),
        throwsA(isA<LockoutException>().having((e) => e.remainingSeconds, 'remainingSeconds', 30)),
      );
      var u = await userRepo.getUserById(userId);
      expect(u!.failedAttempts, 5);
      expect(u.lockedUntil, isNotNull);

      // Immediate 6th attempt within window: rejected WITHOUT changing failed attempts
      await expectLater(
        authService.login(userId: userId, pin: '4321'), // Even with correct PIN!
        throwsA(isA<LockoutException>()),
      );
      u = await userRepo.getUserById(userId);
      expect(u!.failedAttempts, 5); // Unchanged

      // Advance clock by 31 seconds -> lockout expired
      clock.advance(const Duration(seconds: 31));

      // 6th failed attempt: triggers 60-second lockout
      await expectLater(
        authService.login(userId: userId, pin: '0000'),
        throwsA(isA<LockoutException>().having((e) => e.remainingSeconds, 'remainingSeconds', 60)),
      );
      u = await userRepo.getUserById(userId);
      expect(u!.failedAttempts, 6);

      // Advance clock by 61 seconds
      clock.advance(const Duration(seconds: 61));

      // 7th failed attempt: triggers 300-second (5 min) lockout
      await expectLater(
        authService.login(userId: userId, pin: '0000'),
        throwsA(isA<LockoutException>().having((e) => e.remainingSeconds, 'remainingSeconds', 300)),
      );
      u = await userRepo.getUserById(userId);
      expect(u!.failedAttempts, 7);

      // Advance clock by 301 seconds
      clock.advance(const Duration(seconds: 301));

      // 8th failed attempt: triggers 900-second (15 min) lockout cap
      await expectLater(
        authService.login(userId: userId, pin: '0000'),
        throwsA(isA<LockoutException>().having((e) => e.remainingSeconds, 'remainingSeconds', 900)),
      );
      u = await userRepo.getUserById(userId);
      expect(u!.failedAttempts, 8);

      // Advance clock by 901 seconds
      clock.advance(const Duration(seconds: 901));

      // Correct PIN unlocks successfully and resets counter
      final success = await authService.login(userId: userId, pin: '4321');
      expect(success.id, userId);
      u = await userRepo.getUserById(userId);
      expect(u!.failedAttempts, 0);
      expect(u.lockedUntil, isNull);
    });

    test('Supervisor PIN verification matches manager and owner, rejects cashier', () async {
      await userRepo.createUser(
        name: 'كاشير',
        role: UserRole.cashier,
        pin: '1111',
      );
      final managerId = await userRepo.createUser(
        name: 'مدير فرع',
        role: UserRole.manager,
        pin: '2222',
      );
      final ownerId = await userRepo.createUser(
        name: 'المالك',
        role: UserRole.owner,
        pin: '8392',
      );

      // Cashier PIN cannot approve supervisor actions
      final resultCashier = await authService.verifySupervisorPin('1111');
      expect(resultCashier, isNull);

      // Manager PIN approved
      final resultManager = await authService.verifySupervisorPin('2222');
      expect(resultManager, isNotNull);
      expect(resultManager!.id, managerId);

      // Owner PIN approved
      final resultOwner = await authService.verifySupervisorPin('8392');
      expect(resultOwner, isNotNull);
      expect(resultOwner!.id, ownerId);

      // Unknown PIN
      final resultWrong = await authService.verifySupervisorPin('0000');
      expect(resultWrong, isNull);
    });

    test('Owner PIN reset via recovery code resets PIN and clears lockout', () async {
      final ownerId = await userRepo.createUser(
        name: 'المالك',
        role: UserRole.owner,
        pin: '8392',
      );

      // Seed recovery code into settings
      final recSalt = pinHasher.generateSalt();
      final recHash = await pinHasher.hashPin('KSHR-1234-5678', recSalt);
      await settingsRepo.setAll({
        SettingsKeys.recoveryCodeSalt: base64Encode(recSalt),
        SettingsKeys.recoveryCodeHash: base64Encode(recHash),
      });

      // Lock out the owner
      await userRepo.updateLockout(
        id: ownerId,
        failedAttempts: 6,
        lockedUntil: clock.now().add(const Duration(minutes: 10)),
      );

      // Wrong recovery code rejected
      await expectLater(
        authService.resetOwnerPinWithRecoveryCode(
          recoveryCode: 'KSHR-0000-0000',
          newPin: '9182',
        ),
        throwsA(isA<ValidationException>().having((e) => e.key, 'key', 'invalid_recovery_code')),
      );

      // Correct recovery code resets PIN
      await authService.resetOwnerPinWithRecoveryCode(
        recoveryCode: 'KSHR-1234-5678',
        newPin: '9182',
      );

      // Verify owner can now login with new PIN
      final owner = await authService.login(userId: ownerId, pin: '9182');
      expect(owner.id, ownerId);
      expect(owner.failedAttempts, 0);
      expect(owner.lockedUntil, isNull);
    });

    test('Inactivity auto-lock terminates active session when autoLockMinutes elapsed', () async {
      final userId = await userRepo.createUser(
        name: 'كاشير',
        role: UserRole.cashier,
        pin: '1234',
      );

      await settingsRepo.setString(SettingsKeys.autoLockMinutes, '5');

      await authService.login(userId: userId, pin: '1234');
      expect(authService.isAuthenticated, isTrue);

      // Advance by 3 minutes and record activity -> still authenticated
      clock.advance(const Duration(minutes: 3));
      authService.recordActivity();
      authService.checkInactivity();
      expect(authService.isAuthenticated, isTrue);

      // Advance by another 4 minutes (total since last activity = 4m < 5m)
      clock.advance(const Duration(minutes: 4));
      authService.checkInactivity();
      expect(authService.isAuthenticated, isTrue);

      // Advance by another 2 minutes (total = 6m >= 5m) -> locked
      clock.advance(const Duration(minutes: 2));
      authService.checkInactivity();
      expect(authService.isAuthenticated, isFalse);
      expect(authService.currentUser, isNull);
    });
  });
}
