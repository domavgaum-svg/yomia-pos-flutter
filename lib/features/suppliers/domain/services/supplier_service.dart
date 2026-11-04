import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../data/supplier_repository.dart';
import '../models/supplier_models.dart';

class SupplierService {
  SupplierService({
    required SupplierRepository supplierRepository,
    required AuditService auditService,
    required SettingsRepository settingsRepository,
    required PermissionService permissionService,
  })  : _repo = supplierRepository,
        _audit = auditService,
        _settingsRepo = settingsRepository,
        _perms = permissionService;

  final SupplierRepository _repo;
  final AuditService _audit;
  final SettingsRepository _settingsRepo;
  final PermissionService _perms;

  /// Ensures suppliers feature is enabled.
  void _ensureSuppliersEnabled() {
    final enabled = _settingsRepo.getBool(SettingsKeys.suppliersEnabled, defaultValue: false);
    if (!enabled) {
      throw const BusinessRuleException(
        key: 'suppliers_disabled',
        message: 'إدارة الموردين معطلة حالياً في الإعدادات',
      );
    }
  }

  void _validateInput(SupplierInput input) {
    final trimmedName = input.name.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationException(
        field: 'name',
        key: 'name_required',
        message: 'اسم المورد مطلوب',
      );
    }

    if (input.phone != null && input.phone!.trim().isNotEmpty) {
      final phone = input.phone!.trim();
      if (phone.length < 5 || phone.length > 20) {
        throw const ValidationException(
          field: 'phone',
          key: 'invalid_phone',
          message: 'رقم الهاتف غير صالح',
        );
      }
    }
  }

  /// Creates a new supplier.
  Future<Supplier> createSupplier(
    SupplierInput input, {
    required User operator,
  }) async {
    _ensureSuppliersEnabled();
    final role = UserRole.fromValue(operator.role);
    _perms.requirePermission(
      role: role,
      permission: Permission.manageCatalog,
    );

    _validateInput(input);

    final supplierId = await _repo.createSupplier(input);

    await _audit.log(
      userId: operator.id,
      action: 'supplier.create',
      entity: 'supplier',
      entityId: supplierId,
      details: {
        'name': input.name.trim(),
        'phone': input.phone?.trim(),
        'address': input.address?.trim(),
      },
    );

    final supplier = await _repo.getSupplierById(supplierId);
    if (supplier == null) {
      throw const BusinessRuleException(
        key: 'supplier_create_failed',
        message: 'فشل في حفظ بيانات المورد',
      );
    }

    return supplier;
  }

  /// Updates an existing supplier.
  Future<Supplier> updateSupplier(
    int id,
    SupplierInput input, {
    required User operator,
  }) async {
    _ensureSuppliersEnabled();
    final role = UserRole.fromValue(operator.role);
    _perms.requirePermission(
      role: role,
      permission: Permission.manageCatalog,
    );

    _validateInput(input);

    final existing = await _repo.getSupplierById(id);
    if (existing == null) {
      throw const NotFoundException(
        entity: 'supplier',
        message: 'المورد غير موجود',
      );
    }

    await _repo.updateSupplier(id, input);

    await _audit.log(
      userId: operator.id,
      action: 'supplier.update',
      entity: 'supplier',
      entityId: id,
      details: {
        'name': input.name.trim(),
        'oldName': existing.name,
        'phone': input.phone?.trim(),
      },
    );

    final updated = await _repo.getSupplierById(id);
    return updated!;
  }

  /// Toggles supplier active status.
  Future<Supplier> toggleSupplierStatus(
    int id,
    bool isActive, {
    required User operator,
  }) async {
    _ensureSuppliersEnabled();
    final role = UserRole.fromValue(operator.role);
    _perms.requirePermission(
      role: role,
      permission: Permission.manageCatalog,
    );

    final existing = await _repo.getSupplierById(id);
    if (existing == null) {
      throw const NotFoundException(
        entity: 'supplier',
        message: 'المورد غير موجود',
      );
    }

    await _repo.toggleSupplierStatus(id, isActive);

    await _audit.log(
      userId: operator.id,
      action: isActive ? 'supplier.activate' : 'supplier.deactivate',
      entity: 'supplier',
      entityId: id,
      details: {
        'name': existing.name,
        'isActive': isActive,
      },
    );

    final updated = await _repo.getSupplierById(id);
    return updated!;
  }
}
