import 'package:drift/drift.dart';

import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../../core/utils/clock.dart';
import '../../data/ledger_repository.dart';
import '../models/debts_overview_models.dart';
import '../models/ledger_models.dart';

class LedgerService {
  LedgerService({
    required LedgerRepository ledgerRepository,
    required AuditService auditService,
    required SettingsRepository settingsRepository,
    required PermissionService permissionService,
    required this.db,
    this.clock = const SystemClock(),
  })  : _repo = ledgerRepository,
        _audit = auditService,
        _settingsRepo = settingsRepository,
        _perms = permissionService;

  final LedgerRepository _repo;
  final AuditService _audit;
  final SettingsRepository _settingsRepo;
  final PermissionService _perms;
  final AppDatabase db;
  final Clock clock;

  AppDatabase get _db => db;

  /// Retrieves derived customer balance.
  Future<Money> getBalance(int customerId) async {
    await _ensureCustomersEnabled();
    return _repo.getBalance(customerId);
  }

  /// Retrieves customer balance information including credit limits.
  Future<CustomerBalanceInfo> getBalanceInfo(int customerId) async {
    await _ensureCustomersEnabled();

    final customer = await (_db.select(_db.customers)
          ..where((c) => c.id.equals(customerId)))
        .getSingleOrNull();

    if (customer == null) {
      throw const NotFoundException(
        entity: 'customer',
        message: 'العميل غير موجود',
      );
    }

    final balance = await _repo.getBalance(customerId);
    final limit =
        customer.creditLimit != null ? Money(customer.creditLimit!) : null;

    return CustomerBalanceInfo(
      customerId: customerId,
      customerName: customer.name,
      balance: balance,
      creditLimit: limit,
    );
  }

  /// Records a customer payment (سداد) into an open shift cash drawer.
  /// Reduces what the customer owes (stored as negative amount in customer_ledger).
  Future<CustomerPaymentResult> recordPayment({
    required int customerId,
    required Money amount,
    required int shiftId,
    required User operator,
    String? note,
    DateTime? createdAt,
  }) async {
    await _ensureCustomersEnabled();

    if (!amount.isPositive) {
      throw const ValidationException(
        field: 'amount',
        key: 'invalid_payment_amount',
        message: 'مبلغ السداد يجب أن يكون أكبر من الصفر',
      );
    }

    // Verify customer exists
    final customer = await (_db.select(_db.customers)
          ..where((c) => c.id.equals(customerId)))
        .getSingleOrNull();

    if (customer == null) {
      throw const NotFoundException(
        entity: 'customer',
        message: 'العميل غير موجود',
      );
    }

    // Golden Rule 7: No cash collection without an open shift
    final shift = await (_db.select(_db.shifts)..where((s) => s.id.equals(shiftId)))
        .getSingleOrNull();

    if (shift == null || shift.status != 'open') {
      throw const BusinessRuleException(
        key: 'shift_not_open',
        message: 'لا يمكن تسجيل سداد نقدي بدون وجود وردية مفتوحة لاستلام النقدية',
      );
    }

    final previousBalance = await _repo.getBalance(customerId);
    final paymentDate = createdAt ?? clock.now();
    final cleanNote = note?.trim().isNotEmpty == true ? note!.trim() : 'سداد نقدي';

    final entryId = await _repo.insertEntry(
      customerId: customerId,
      type: 'payment',
      amount: -amount.piasters, // Negative: reduces customer debt
      shiftId: shiftId,
      paymentMethod: 'cash',
      note: cleanNote,
      userId: operator.id,
      createdAt: paymentDate,
    );

    await _audit.log(
      userId: operator.id,
      action: 'customer.payment',
      entity: 'customer',
      entityId: customerId,
      details: {
        'ledger_id': entryId,
        'amount': amount.piasters,
        'shift_id': shiftId,
        'customer_name': customer.name,
      },
    );

    final newBalanceInfo = await getBalanceInfo(customerId);

    return CustomerPaymentResult(
      customerId: customerId,
      customerName: customer.name,
      balance: newBalanceInfo.balance,
      creditLimit: newBalanceInfo.creditLimit,
      ledgerId: entryId,
      amount: amount,
      previousBalance: previousBalance,
      shiftId: shiftId,
      operatorId: operator.id,
      operatorName: operator.name,
      createdAt: paymentDate,
      customerPhone: customer.phone,
      note: cleanNote,
    );
  }

  /// Records an adjustment entry (تسوية حساب / خصم مديونية / تصحيح رصيد).
  /// Requires manager or owner permission.
  Future<CustomerBalanceInfo> recordAdjustment({
    required int customerId,
    required Money amount,
    required String reason,
    required User operator,
    DateTime? createdAt,
  }) async {
    await _ensureCustomersEnabled();

    final role = UserRole.fromValue(operator.role);
    _perms.requirePermission(
      role: role,
      permission: Permission.editCustomerCreditLimit,
      message: 'تسوية حساب العميل تتطلب صلاحية مدير أو مالك',
    );

    if (amount.isZero) {
      throw const ValidationException(
        field: 'amount',
        key: 'zero_adjustment',
        message: 'مبلغ التسوية لا يمكن أن يكون صفراً',
      );
    }

    if (reason.trim().isEmpty) {
      throw const ValidationException(
        field: 'reason',
        key: 'reason_required',
        message: 'بيان سبب التسوية مطلوب',
      );
    }

    final entryId = await _repo.insertEntry(
      customerId: customerId,
      type: 'adjustment',
      amount: amount.piasters, // Signed: positive = add debt, negative = write-off/discount
      note: reason.trim(),
      userId: operator.id,
      createdAt: createdAt,
    );

    await _audit.log(
      userId: operator.id,
      action: 'customer.adjustment',
      entity: 'customer',
      entityId: customerId,
      details: {
        'ledger_id': entryId,
        'amount': amount.piasters,
        'reason': reason.trim(),
      },
    );

    return getBalanceInfo(customerId);
  }

  /// Records an invoice credit entry (آجل) from checkout.
  Future<int> recordInvoiceCredit({
    required int customerId,
    required int invoiceId,
    required Money creditAmount,
    required int userId,
    DateTime? createdAt,
    DatabaseConnectionUser? executor,
  }) async {
    if (!creditAmount.isPositive) return 0;

    return _repo.insertEntry(
      customerId: customerId,
      type: 'invoice',
      amount: creditAmount.piasters, // Positive: customer owes more
      invoiceId: invoiceId,
      userId: userId,
      createdAt: createdAt,
      executor: executor,
    );
  }

  /// Records debt reduction on a sale return.
  Future<int> recordReturnCredit({
    required int customerId,
    required int returnInvoiceId,
    required Money debtReduction,
    required int userId,
    DateTime? createdAt,
    DatabaseConnectionUser? executor,
  }) async {
    if (!debtReduction.isPositive) return 0;

    return _repo.insertEntry(
      customerId: customerId,
      type: 'return',
      amount: -debtReduction.piasters, // Negative: customer owes less
      invoiceId: returnInvoiceId,
      userId: userId,
      createdAt: createdAt,
      executor: executor,
    );
  }

  /// Records a reversing entry when an invoice with credit is voided.
  Future<int> recordVoidReversal({
    required int customerId,
    required int voidedInvoiceId,
    required Money creditReversal,
    required int userId,
    DateTime? createdAt,
    DatabaseConnectionUser? executor,
  }) async {
    if (!creditReversal.isPositive) return 0;

    return _repo.insertEntry(
      customerId: customerId,
      type: 'void',
      amount: -creditReversal.piasters, // Negative: reverses original invoice credit
      invoiceId: voidedInvoiceId,
      note: 'إلغاء فاتورة مبيعات آجل',
      userId: userId,
      createdAt: createdAt,
      executor: executor,
    );
  }

  /// Generates a customer account statement (كشف حساب).
  Future<CustomerStatement> getStatement({
    required int customerId,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    await _ensureCustomersEnabled();
    return _repo.getStatement(
      customerId: customerId,
      fromDate: fromDate,
      toDate: toDate,
    );
  }

  /// Generates FIFO aging breakdown.
  Future<CustomerAging> getAging(int customerId, {DateTime? asOfDate}) async {
    await _ensureCustomersEnabled();
    return _repo.getAging(customerId, asOfDate: asOfDate);
  }

  /// Generates the complete debts & aging overview.
  Future<DebtsOverviewData> getDebtsOverview({DateTime? asOfDate}) async {
    await _ensureCustomersEnabled();
    return _repo.getDebtsOverview(asOfDate: asOfDate);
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
