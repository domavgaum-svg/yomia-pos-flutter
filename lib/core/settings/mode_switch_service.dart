import '../../features/customers/data/ledger_repository.dart';
import '../audit/audit_service.dart';
import '../db/app_database.dart';
import '../errors/app_exception.dart';
import 'mode_presets.dart';
import 'settings_keys.dart';
import 'settings_repository.dart';

class ModeSwitchService {
  ModeSwitchService({
    required this.settingsRepo,
    required this.ledgerRepo,
    required this.auditService,
  });

  final SettingsRepository settingsRepo;
  final LedgerRepository ledgerRepo;
  final AuditService auditService;

  /// Verifies that switching to [targetMode] violates no business dependencies.
  ///
  /// For instance, turning off wholesale mode (or credit/customers) when there are
  /// active debtors or credit balances is strictly prohibited.
  Future<void> validateModeSwitch(AppMode targetMode) async {
    final currentFlags = settingsRepo.getFeatureFlags();
    if (currentFlags.mode == targetMode) return;

    // When switching from wholesale to retail, credit sales and customers are turned off in retail preset
    if (targetMode == AppMode.retail) {
      final balances = await ledgerRepo.getAllBalances();
      final nonZeroBalances = balances.entries.where((e) => !e.value.isZero).toList();
      if (nonZeroBalances.isNotEmpty) {
        throw BusinessRuleException(
          key: 'active_customer_balances_exist',
          message:
              'لا يمكن التحويل إلى نمط التجزئة لأن هناك ${nonZeroBalances.length} عميل لديهم مديونيات أو أرصدة قائمة غير مسددة. يجب تصفية حسابات العملاء أولاً.',
          details: {'non_zero_count': nonZeroBalances.length},
        );
      }
    }
  }

  /// Verifies that changing an individual setting/flag violates no business dependencies.
  Future<void> validateSettingChange(String key, String value) async {
    final isDisabling = value == '0' || value.toLowerCase() == 'false';

    if (isDisabling &&
        (key == SettingsKeys.customersEnabled || key == SettingsKeys.creditSalesEnabled)) {
      final balances = await ledgerRepo.getAllBalances();
      final nonZeroBalances = balances.entries.where((e) => !e.value.isZero).toList();
      if (nonZeroBalances.isNotEmpty) {
        throw BusinessRuleException(
          key: 'active_customer_balances_exist',
          message:
              'لا يمكن إيقاف نظام العملاء أو البيع الآجل لوجود ${nonZeroBalances.length} عميل لديهم مديونيات أو أرصدة قائمة غير مسددة.',
          details: {'non_zero_count': nonZeroBalances.length},
        );
      }
    }
  }

  /// Switches application mode and applies its corresponding preset flags.
  Future<void> switchMode(
    AppMode targetMode, {
    required User operator,
  }) async {
    await validateModeSwitch(targetMode);

    final currentFlags = settingsRepo.getFeatureFlags();
    final preset = ModePresets.getPreset(targetMode);

    await settingsRepo.setAll(preset);
    await settingsRepo.setString(SettingsKeys.mode, targetMode.name);

    await auditService.log(
      action: 'settings.mode_switched',
      userId: operator.id,
      entity: 'settings',
      details: {
        'from_mode': currentFlags.mode.name,
        'to_mode': targetMode.name,
      },
    );
  }

  /// Updates an individual setting with validation and audit logging.
  Future<void> setSetting(
    String key,
    String value, {
    required User operator,
  }) async {
    await validateSettingChange(key, value);

    final oldValue = settingsRepo.getString(key);
    await settingsRepo.setString(key, value);

    await auditService.log(
      action: 'settings.flag_updated',
      userId: operator.id,
      entity: 'settings',
      details: {
        'key': key,
        'old_value': oldValue,
        'new_value': value,
      },
    );
  }
}
