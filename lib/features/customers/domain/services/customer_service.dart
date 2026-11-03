import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../data/customer_repository.dart';
import '../models/customer_models.dart';

class CustomerService {
  CustomerService({
    required CustomerRepository customerRepository,
    required AuditService auditService,
    required SettingsRepository settingsRepository,
    required PermissionService permissionService,
  })  : _repo = customerRepository,
        _audit = auditService,
        _settingsRepo = settingsRepository,
        _perms = permissionService;

  final CustomerRepository _repo;
  final AuditService _audit;
  final SettingsRepository _settingsRepo;
  final PermissionService _perms;

  /// Creates a new customer, validates input, checks permissions & flags, records opening balance & audit.
  Future<CustomerWithBalance> createCustomer(
    CustomerInput input, {
    required User operator,
  }) async {
    await _ensureCustomersEnabled();
    final role = UserRole.fromValue(operator.role);
    _perms.requirePermission(
      role: role,
      permission: Permission.viewCreateCustomers,
    );

    _validateInput(input);

    // Opening balance requires manager+ permission
    if (input.openingBalance != null && !input.openingBalance!.isZero) {
      if (role != UserRole.manager && role != UserRole.owner) {
        throw const PermissionDeniedException(
          permission: 'opening_balance',
          message: 'تسجيل الرصيد الافتتاحي يتطلب صلاحية مدير أو مالك',
        );
      }
    }

    final customerId = await _repo.createCustomer(input, userId: operator.id);

    await _audit.log(
      userId: operator.id,
      action: 'customer.create',
      entity: 'customer',
      entityId: customerId,
      details: {
        'name': input.name.trim(),
        if (input.phone != null) 'phone': input.phone!.trim(),
        if (input.creditLimit != null) 'credit_limit': input.creditLimit!.piasters,
        if (input.openingBalance != null && !input.openingBalance!.isZero)
          'opening_balance': input.openingBalance!.piasters,
      },
    );

    final created = await _repo.getCustomerWithBalance(customerId);
    if (created == null) {
      throw const NotFoundException(
        entity: 'customer',
        message: 'تعذر استرجاع العميل بعد حفظه',
      );
    }
    return created;
  }

  /// Updates an existing customer with permission and business rule validations.
  Future<CustomerWithBalance> updateCustomer(
    int customerId,
    CustomerInput input, {
    required User operator,
  }) async {
    await _ensureCustomersEnabled();
    final role = UserRole.fromValue(operator.role);

    final existing = await _repo.getCustomerWithBalance(customerId);
    if (existing == null) {
      throw const NotFoundException(
        entity: 'customer',
        message: 'العميل غير موجود',
      );
    }

    // Changing credit limit requires manager+ permission
    if (input.creditLimit?.piasters != existing.creditLimit?.piasters) {
      _perms.requirePermission(
        role: role,
        permission: Permission.editCustomerCreditLimit,
        message: 'تعديل الحد الائتماني يتطلب صلاحية مدير أو مالك',
      );
    } else {
      _perms.requirePermission(
        role: role,
        permission: Permission.viewCreateCustomers,
      );
    }

    _validateInput(input);

    // Golden Rule / Rule §9: Customer cannot be deactivated if balance != 0
    if (existing.isActive && !input.isActive) {
      if (!existing.balance.isZero) {
        throw BusinessRuleException(
          key: 'cannot_deactivate_with_balance',
          message:
              'لا يمكن إيقاف عميل لديه رصيد غير مسوّى (${existing.balance.format()}). يجب تسوية الرصيد أولاً.',
          details: {
            'customerId': customerId,
            'balance': existing.balance.piasters,
          },
        );
      }
    }

    await _repo.updateCustomer(customerId, input);

    await _audit.log(
      userId: operator.id,
      action: 'customer.update',
      entity: 'customer',
      entityId: customerId,
      details: {
        'name': input.name.trim(),
        if (input.phone != null) 'phone': input.phone!.trim(),
        if (input.creditLimit != null) 'credit_limit': input.creditLimit!.piasters,
        'is_active': input.isActive,
      },
    );

    final updated = await _repo.getCustomerWithBalance(customerId);
    if (updated == null) {
      throw const NotFoundException(
        entity: 'customer',
        message: 'تعذر استرجاع العميل بعد تعديله',
      );
    }
    return updated;
  }

  /// Sets active status with balance check.
  Future<void> setCustomerActive(
    int customerId,
    bool isActive, {
    required User operator,
  }) async {
    await _ensureCustomersEnabled();
    final role = UserRole.fromValue(operator.role);

    if (role != UserRole.manager && role != UserRole.owner) {
      throw const PermissionDeniedException(
        permission: 'customer_deactivate',
        message: 'تنشيط أو إيقاف العميل يتطلب صلاحية مدير أو مالك',
      );
    }

    final existing = await _repo.getCustomerWithBalance(customerId);
    if (existing == null) {
      throw const NotFoundException(
        entity: 'customer',
        message: 'العميل غير موجود',
      );
    }

    if (!isActive && !existing.balance.isZero) {
      throw BusinessRuleException(
        key: 'cannot_deactivate_with_balance',
        message:
            'لا يمكن إيقاف عميل لديه رصيد غير مسوّى (${existing.balance.format()}). يجب تسوية الرصيد أولاً.',
        details: {
          'customerId': customerId,
          'balance': existing.balance.piasters,
        },
      );
    }

    await _repo.setCustomerActive(customerId, isActive);

    await _audit.log(
      userId: operator.id,
      action: isActive ? 'customer.activate' : 'customer.deactivate',
      entity: 'customer',
      entityId: customerId,
      details: {
        'customerId': customerId,
        'is_active': isActive,
      },
    );
  }

  /// Quickly creates a customer with minimal fields (from sale checkout or quick picker).
  Future<CustomerWithBalance> quickCreate({
    required String name,
    String? phone,
    Money? creditLimit,
    required User operator,
  }) async {
    return createCustomer(
      CustomerInput(
        name: name,
        phone: phone,
        creditLimit: creditLimit,
      ),
      operator: operator,
    );
  }

  Future<CustomerWithBalance?> getCustomer(int customerId) async {
    await _ensureCustomersEnabled();
    return _repo.getCustomerWithBalance(customerId);
  }

  Future<List<CustomerWithBalance>> searchCustomers(
    String query, {
    bool onlyActive = true,
  }) async {
    await _ensureCustomersEnabled();
    return _repo.getCustomersWithBalance(
      CustomerFilter(query: query, onlyActive: onlyActive),
    );
  }

  void _validateInput(CustomerInput input) {
    if (input.name.trim().isEmpty) {
      throw const ValidationException(
        field: 'name',
        key: 'name_required',
        message: 'اسم العميل مطلوب ولا يمكن تركه فارغاً',
      );
    }

    if (input.creditLimit != null && input.creditLimit!.isNegative) {
      throw const ValidationException(
        field: 'credit_limit',
        key: 'negative_credit_limit',
        message: 'الحد الائتماني لا يمكن أن يكون سالباً',
      );
    }
  }

  Future<void> _ensureCustomersEnabled() async {
    final flags = _settingsRepo.getFeatureFlags();
    if (!flags.customersEnabled) {
      throw const BusinessRuleException(
        key: 'customers_disabled',
        message: 'ميزة إدارة العملاء وحسابات الآجل غير مفعّلة في النظام',
      );
    }
  }
}
