import 'package:drift/drift.dart';

import '../audit/audit_actions.dart';
import '../audit/audit_service.dart';
import '../db/app_database.dart';
import '../errors/app_exception.dart';
import '../utils/clock.dart';
import '../utils/uuid_generator.dart';
import 'pin_hasher.dart';
import 'role.dart';

class UserRepository {
  UserRepository({
    required this.db,
    required this.auditService,
    Clock? clock,
    PinHasher? pinHasher,
  })  : _clock = clock ?? const SystemClock(),
        _pinHasher = pinHasher ?? PinHasher();

  final AppDatabase db;
  final AuditService auditService;
  final Clock _clock;
  final PinHasher _pinHasher;

  /// Retrieves all users from the database, optionally including deactivated ones.
  Future<List<User>> getAllUsers({bool includeDeactivated = false}) async {
    final query = db.select(db.users);
    if (!includeDeactivated) {
      query.where((u) => u.isActive.equals(true));
    }
    query.orderBy([(u) => OrderingTerm.asc(u.id)]);
    return query.get();
  }

  /// Watches all users as a reactive stream.
  Stream<List<User>> watchAllUsers({bool includeDeactivated = false}) {
    final query = db.select(db.users);
    if (!includeDeactivated) {
      query.where((u) => u.isActive.equals(true));
    }
    query.orderBy([(u) => OrderingTerm.asc(u.id)]);
    return query.watch();
  }

  /// Finds a user by ID.
  Future<User?> getUserById(int id) async {
    final query = db.select(db.users)..where((u) => u.id.equals(id));
    return query.getSingleOrNull();
  }

  /// Creates a new user with hashed PIN.
  Future<int> createUser({
    required String name,
    required UserRole role,
    required String pin,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const ValidationException(
        field: 'name',
        key: 'required_field',
        message: 'اسم المستخدم مطلوب',
      );
    }

    if (pin.length < 4 || pin.length > 6) {
      throw const ValidationException(
        field: 'pin',
        key: 'invalid_pin_length',
        message: 'الرقم السري يجب أن يكون بين 4 و 6 أرقام',
      );
    }

    if (role == UserRole.owner && PinHasher.isTrivialPin(pin)) {
      throw const ValidationException(
        field: 'pin',
        key: 'trivial_pin',
        message: 'الرقم السري للمالك ضعيف وسهل التخمين. اختر رقماً أكثر أماناً',
      );
    }

    final now = _clock.now().toUtc();
    final salt = _pinHasher.generateSalt();
    final hash = await _pinHasher.hashPin(pin, salt);

    return db.transaction(() async {
      final userId = await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: const UuidGenerator().v4(),
              name: cleanName,
              pinHash: hash,
              pinSalt: salt,
              pinIterations: _pinHasher.iterations,
              role: role.value,
              createdAt: now,
              updatedAt: now,
            ),
          );

      await auditService.log(
        action: AuditActions.userCreate,
        entity: 'user',
        entityId: userId,
        details: {'name': cleanName, 'role': role.value},
      );

      return userId;
    });
  }

  /// Updates a user's name and role while enforcing the "last active owner" invariant.
  Future<void> updateUser({
    required int id,
    required String name,
    required UserRole role,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const ValidationException(
        field: 'name',
        key: 'required_field',
        message: 'اسم المستخدم مطلوب',
      );
    }

    final user = await getUserById(id);
    if (user == null) {
      throw const NotFoundException(
        entity: 'user',
        message: 'المستخدم غير موجود',
      );
    }

    // Check demotion of last active owner
    if (user.role == UserRole.owner.value && role != UserRole.owner && user.isActive) {
      final otherOwners = await (db.select(db.users)
            ..where((u) =>
                u.role.equals(UserRole.owner.value) &
                u.isActive.equals(true) &
                u.id.equals(id).not()))
          .get();

      if (otherOwners.isEmpty) {
        throw const BusinessRuleException(
          key: 'cannot_demote_last_owner',
          message: 'لا يمكن تعديل رتبة آخر مالك نشط في النظام',
        );
      }
    }

    final now = _clock.now().toUtc();

    await db.transaction(() async {
      await (db.update(db.users)..where((u) => u.id.equals(id))).write(
        UsersCompanion(
          name: Value(cleanName),
          role: Value(role.value),
          updatedAt: Value(now),
        ),
      );

      await auditService.log(
        action: AuditActions.userUpdate,
        entity: 'user',
        entityId: id,
        details: {
          'name': cleanName,
          'role': role.value,
          'old_role': user.role,
        },
      );
    });
  }

  /// Changes a user's PIN.
  Future<void> changePin({
    required int id,
    required String newPin,
  }) async {
    if (newPin.length < 4 || newPin.length > 6) {
      throw const ValidationException(
        field: 'pin',
        key: 'invalid_pin_length',
        message: 'الرقم السري يجب أن يكون بين 4 و 6 أرقام',
      );
    }

    final user = await getUserById(id);
    if (user == null) {
      throw const NotFoundException(
        entity: 'user',
        message: 'المستخدم غير موجود',
      );
    }

    if (user.role == UserRole.owner.value && PinHasher.isTrivialPin(newPin)) {
      throw const ValidationException(
        field: 'pin',
        key: 'trivial_pin',
        message: 'الرقم السري للمالك ضعيف وسهل التخمين. اختر رقماً أكثر أماناً',
      );
    }

    final salt = _pinHasher.generateSalt();
    final hash = await _pinHasher.hashPin(newPin, salt);
    final now = _clock.now().toUtc();

    await db.transaction(() async {
      await (db.update(db.users)..where((u) => u.id.equals(id))).write(
        UsersCompanion(
          pinHash: Value(hash),
          pinSalt: Value(salt),
          pinIterations: Value(_pinHasher.iterations),
          failedAttempts: const Value(0),
          lockedUntil: const Value(null),
          updatedAt: Value(now),
        ),
      );

      await auditService.log(
        action: AuditActions.userPinChange,
        entity: 'user',
        entityId: id,
        details: {'user_id': id},
      );
    });
  }

  /// Deactivates a user while enforcing the "last active owner" invariant.
  Future<void> deactivateUser(int id) async {
    final user = await getUserById(id);
    if (user == null) {
      throw const NotFoundException(
        entity: 'user',
        message: 'المستخدم غير موجود',
      );
    }

    if (user.role == UserRole.owner.value) {
      final otherOwners = await (db.select(db.users)
            ..where((u) =>
                u.role.equals(UserRole.owner.value) &
                u.isActive.equals(true) &
                u.id.equals(id).not()))
          .get();

      if (otherOwners.isEmpty) {
        throw const BusinessRuleException(
          key: 'cannot_deactivate_last_owner',
          message: 'لا يمكن تعطيل آخر مالك نشط في النظام',
        );
      }
    }

    final now = _clock.now().toUtc();

    await db.transaction(() async {
      await (db.update(db.users)..where((u) => u.id.equals(id))).write(
        UsersCompanion(
          isActive: const Value(false),
          updatedAt: Value(now),
        ),
      );

      await auditService.log(
        action: AuditActions.userDeactivate,
        entity: 'user',
        entityId: id,
        details: {'name': user.name},
      );
    });
  }

  /// Activates a deactivated user.
  Future<void> activateUser(int id) async {
    final user = await getUserById(id);
    if (user == null) {
      throw const NotFoundException(
        entity: 'user',
        message: 'المستخدم غير موجود',
      );
    }

    final now = _clock.now().toUtc();

    await db.transaction(() async {
      await (db.update(db.users)..where((u) => u.id.equals(id))).write(
        UsersCompanion(
          isActive: const Value(true),
          updatedAt: Value(now),
        ),
      );

      await auditService.log(
        action: AuditActions.userActivate,
        entity: 'user',
        entityId: id,
        details: {'name': user.name},
      );
    });
  }

  /// Updates user's failed attempts and lockout expiration.
  Future<void> updateLockout({
    required int id,
    required int failedAttempts,
    DateTime? lockedUntil,
  }) async {
    final now = _clock.now().toUtc();
    await (db.update(db.users)..where((u) => u.id.equals(id))).write(
      UsersCompanion(
        failedAttempts: Value(failedAttempts),
        lockedUntil: Value(lockedUntil?.toUtc()),
        updatedAt: Value(now),
      ),
    );
  }
}
