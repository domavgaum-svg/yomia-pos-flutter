import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/pin_hasher.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/auth/user_repository.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/utils/clock.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late PinHasher pinHasher;
  late UserRepository repo;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    pinHasher = PinHasher(iterations: 10); // Fast for tests
    repo = UserRepository(
      db: db,
      auditService: auditService,
      clock: clock,
      pinHasher: pinHasher,
    );
    await db.customSelect('SELECT 1;').get();
  });

  tearDown(() async {
    await db.close();
  });

  group('UserRepository Tests', () {
    test('createUser successfully creates cashier, manager, and owner', () async {
      final ownerId = await repo.createUser(
        name: 'المالك أحمد',
        role: UserRole.owner,
        pin: '8392',
      );
      expect(ownerId, isPositive);

      final cashierId = await repo.createUser(
        name: 'كاشير علي',
        role: UserRole.cashier,
        pin: '1234', // Cashier can use simple PIN
      );
      expect(cashierId, isPositive);

      final users = await repo.getAllUsers();
      expect(users.length, 2);
      expect(users[0].name, 'المالك أحمد');
      expect(users[0].role, 'owner');
      expect(users[1].name, 'كاشير علي');
      expect(users[1].role, 'cashier');
    });

    test('createUser rejects trivial PIN for owner, rejects empty name, rejects invalid length', () async {
      expect(
        () => repo.createUser(
          name: 'المالك',
          role: UserRole.owner,
          pin: '0000',
        ),
        throwsA(isA<ValidationException>().having((e) => e.field, 'field', 'pin')),
      );

      expect(
        () => repo.createUser(
          name: '   ',
          role: UserRole.cashier,
          pin: '1234',
        ),
        throwsA(isA<ValidationException>().having((e) => e.field, 'field', 'name')),
      );

      expect(
        () => repo.createUser(
          name: 'علي',
          role: UserRole.cashier,
          pin: '12',
        ),
        throwsA(isA<ValidationException>().having((e) => e.field, 'field', 'pin')),
      );
    });

    test('deactivateUser deactivates normal user', () async {
      final ownerId = await repo.createUser(
        name: 'مالك 1',
        role: UserRole.owner,
        pin: '9482',
      );
      final cashierId = await repo.createUser(
        name: 'كاشير',
        role: UserRole.cashier,
        pin: '5678',
      );

      await repo.deactivateUser(cashierId);

      final active = await repo.getAllUsers(includeDeactivated: false);
      expect(active.length, 1);
      expect(active.first.id, ownerId);

      final all = await repo.getAllUsers(includeDeactivated: true);
      expect(all.length, 2);
      expect(all.firstWhere((u) => u.id == cashierId).isActive, isFalse);
    });

    test('Cannot deactivate the last active owner (F8 invariant)', () async {
      final ownerId = await repo.createUser(
        name: 'مالك وحيد',
        role: UserRole.owner,
        pin: '9482',
      );

      expect(
        () => repo.deactivateUser(ownerId),
        throwsA(isA<BusinessRuleException>().having(
          (e) => e.key,
          'key',
          'cannot_deactivate_last_owner',
        )),
      );

      // Add a second owner
      final owner2Id = await repo.createUser(
        name: 'مالك ثانٍ',
        role: UserRole.owner,
        pin: '8371',
      );

      // Now deactivating the first owner is allowed
      await repo.deactivateUser(ownerId);
      final user1 = await repo.getUserById(ownerId);
      expect(user1!.isActive, isFalse);

      // But deactivating owner 2 is now blocked
      expect(
        () => repo.deactivateUser(owner2Id),
        throwsA(isA<BusinessRuleException>().having(
          (e) => e.key,
          'key',
          'cannot_deactivate_last_owner',
        )),
      );
    });

    test('Cannot demote the last active owner (F8 invariant)', () async {
      final ownerId = await repo.createUser(
        name: 'مالك وحيد',
        role: UserRole.owner,
        pin: '9482',
      );

      expect(
        () => repo.updateUser(
          id: ownerId,
          name: 'مالك وحيد',
          role: UserRole.manager,
        ),
        throwsA(isA<BusinessRuleException>().having(
          (e) => e.key,
          'key',
          'cannot_demote_last_owner',
        )),
      );
    });

    test('changePin updates PIN and resets failed attempts & lockout', () async {
      final userId = await repo.createUser(
        name: 'كاشير',
        role: UserRole.cashier,
        pin: '1234',
      );

      await repo.updateLockout(
        id: userId,
        failedAttempts: 3,
        lockedUntil: clock.now().add(const Duration(minutes: 5)),
      );

      var user = await repo.getUserById(userId);
      expect(user!.failedAttempts, 3);
      expect(user.lockedUntil, isNotNull);

      await repo.changePin(id: userId, newPin: '5678');

      user = await repo.getUserById(userId);
      expect(user!.failedAttempts, 0);
      expect(user.lockedUntil, isNull);

      final matches = await pinHasher.verifyPin('5678', user.pinSalt, user.pinHash);
      expect(matches, isTrue);
    });
  });
}
