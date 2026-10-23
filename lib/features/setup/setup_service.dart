import 'dart:convert';
import 'package:uuid/uuid.dart';

import '../../core/audit/audit_actions.dart';
import '../../core/audit/audit_service.dart';
import '../../core/auth/pin_hasher.dart';
import '../../core/db/app_database.dart';
import '../../core/errors/app_exception.dart';
import '../../core/settings/settings_keys.dart';
import '../../core/settings/settings_repository.dart';
import '../../core/utils/clock.dart';

class SetupService {
  SetupService({
    required this.db,
    required this.settingsRepo,
    required this.auditService,
    Clock? clock,
    PinHasher? pinHasher,
  })  : _clock = clock ?? const SystemClock(),
        _pinHasher = pinHasher ?? PinHasher();

  final AppDatabase db;
  final SettingsRepository settingsRepo;
  final AuditService auditService;
  final Clock _clock;
  final PinHasher _pinHasher;

  /// Completes the first-run setup wizard in a single atomic transaction.
  Future<int> completeSetup({
    required String businessName,
    String businessPhone = '',
    String businessAddress = '',
    String receiptFooter = '',
    required AppMode mode,
    required String ownerName,
    required String ownerPin,
    required String recoveryCode,
  }) async {
    final cleanName = businessName.trim();
    if (cleanName.isEmpty) {
      throw const ValidationException(
        field: 'business_name',
        key: 'required_field',
        message: 'اسم النشاط التجاري مطلوب',
      );
    }

    final cleanOwnerName = ownerName.trim();
    if (cleanOwnerName.isEmpty) {
      throw const ValidationException(
        field: 'owner_name',
        key: 'required_field',
        message: 'اسم المالك مطلوب',
      );
    }

    if (ownerPin.length < 4 || ownerPin.length > 6) {
      throw const ValidationException(
        field: 'owner_pin',
        key: 'invalid_pin_length',
        message: 'الرقم السري يجب أن يكون بين 4 و 6 أرقام',
      );
    }

    if (PinHasher.isTrivialPin(ownerPin)) {
      throw const ValidationException(
        field: 'owner_pin',
        key: 'trivial_pin',
        message: 'الرقم السري ضعيف وسهل التخمين. اختر رقماً أكثر أماناً',
      );
    }

    final now = _clock.now().toUtc();
    final pinSalt = _pinHasher.generateSalt();
    final pinHash = await _pinHasher.hashPin(ownerPin, pinSalt);

    final recoverySalt = _pinHasher.generateSalt();
    final recoveryHash = await _pinHasher.hashPin(recoveryCode, recoverySalt);

    return await db.transaction(() async {
      // 1. Create owner user
      final ownerId = await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: const Uuid().v4(),
              name: cleanOwnerName,
              pinHash: pinHash,
              pinSalt: pinSalt,
              pinIterations: _pinHasher.iterations,
              role: 'owner',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // 2. Apply Mode preset settings
      await settingsRepo.applyPreset(mode);

      // 3. Save business info, recovery code & setup_completed
      await settingsRepo.setAll({
        SettingsKeys.businessName: cleanName,
        SettingsKeys.businessPhone: businessPhone.trim(),
        SettingsKeys.businessAddress: businessAddress.trim(),
        SettingsKeys.receiptFooter: receiptFooter.trim(),
        SettingsKeys.recoveryCodeHash: base64Encode(recoveryHash),
        SettingsKeys.recoveryCodeSalt: base64Encode(recoverySalt),
        SettingsKeys.setupCompleted: '1',
      });

      // 4. Audit logs
      await auditService.log(
        action: AuditActions.userCreate,
        entity: 'user',
        entityId: ownerId,
        details: {'role': 'owner', 'name': cleanOwnerName},
      );
      await auditService.log(
        action: AuditActions.settingsUpdate,
        details: {'setup_completed': '1', 'mode': mode.name},
      );

      return ownerId;
    });
  }
}
