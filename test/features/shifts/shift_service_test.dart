import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_actions.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/uuid_generator.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
import 'package:kashir_pos/features/shifts/domain/models/shift_models.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late SettingsRepository settingsRepo;
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late UuidGenerator uuidGenerator;

  late int ownerId;
  late int managerId;
  late int cashier1Id;
  late int cashier2Id;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 8, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setString(SettingsKeys.deviceCode, 'A');
    await settingsRepo.setInt(SettingsKeys.shiftDifferenceAlert, 5000); // 50 EGP

    shiftRepo = ShiftRepository(db: db);
    uuidGenerator = const UuidGenerator();

    shiftService = ShiftService(
      db: db,
      shiftRepo: shiftRepo,
      settingsRepo: settingsRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
      clock: clock,
      uuidGenerator: uuidGenerator,
    );

    // Create test users
    ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner',
            name: 'المالك',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    managerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-manager',
            name: 'المدير',
            role: 'manager',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    cashier1Id = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier-1',
            name: 'كاشير 1',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    cashier2Id = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier-2',
            name: 'كاشير 2',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('ShiftService - Open Shift', () {
    test('Cashier can open shift with opening cash >= 0', () async {
      final shift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000, // 500.00 EGP
        note: 'افتتاح وردية الصباح',
      );

      expect(shift.id, isPositive);
      expect(shift.status, 'open');
      expect(shift.openingCash, 50000);
      expect(shift.openedBy, cashier1Id);
      expect(shift.deviceId, 'A');
      expect(shift.note, 'افتتاح وردية الصباح');

      // Audit log entry
      final audits = await db.select(db.auditLogs).get();
      expect(audits, hasLength(1));
      expect(audits.first.action, AuditActions.shiftOpen);
      expect(audits.first.userId, cashier1Id);
      expect(audits.first.details, contains('50000'));
    });

    test('Negative opening cash throws ValidationException', () async {
      expect(
        () => shiftService.openShift(
          userId: cashier1Id,
          userRole: UserRole.cashier,
          openingCash: -100,
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.field,
          'field',
          'openingCash',
        )),
      );
    });

    test('Opening cash defaults to 0 when no prior shifts exist', () async {
      final shift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
      );

      expect(shift.openingCash, 0);
    });

    test('Opening cash defaults to last closed counted cash', () async {
      // First shift opened with 100, closed with 350
      final shift1 = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 10000,
      );
      await shiftService.closeShift(
        shiftId: shift1.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        countedCash: 35000,
        note: 'زيادة نقدية معتمدة',
      );

      // Second shift opened without passing openingCash
      final shift2 = await shiftService.openShift(
        userId: cashier2Id,
        userRole: UserRole.cashier,
      );

      expect(shift2.openingCash, 35000);
    });

    test('Second open shift on same device fails (BusinessRuleException)', () async {
      await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      expect(
        () => shiftService.openShift(
          userId: cashier2Id,
          userRole: UserRole.cashier,
          openingCash: 20000,
        ),
        throwsA(isA<BusinessRuleException>().having(
          (e) => e.key,
          'key',
          'shift_already_open',
        )),
      );
    });

    test('requireOpenShift succeeds when open, fails when none open', () async {
      expect(
        () => shiftService.requireOpenShift(),
        throwsA(isA<BusinessRuleException>().having(
          (e) => e.key,
          'key',
          'no_open_shift',
        )),
      );

      final opened = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 1000,
      );

      final current = await shiftService.requireOpenShift();
      expect(current.id, opened.id);
    });
  });

  group('ShiftService - Cash Movements', () {
    late Shift openShift;

    setUp(() async {
      openShift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );
    });

    test('Records expense, withdrawal, deposit, supplier_payment', () async {
      final expense = await shiftService.recordCashMovement(
        shiftId: openShift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        type: CashMovementType.expense,
        amount: 2500, // 25.00 EGP
        reason: 'شراء أدوات نظافة',
      );

      expect(expense.id, isPositive);
      expect(expense.type, 'expense');
      expect(expense.amount, 2500);
      expect(expense.reason, 'شراء أدوات نظافة');

      final deposit = await shiftService.recordCashMovement(
        shiftId: openShift.id,
        userId: ownerId,
        userRole: UserRole.owner,
        type: CashMovementType.deposit,
        amount: 10000,
        reason: 'إيداع فكة',
      );
      expect(deposit.type, 'deposit');

      final movements = await shiftService.listMovements(openShift.id);
      expect(movements, hasLength(2));
    });

    test('Amount <= 0 throws ValidationException', () async {
      expect(
        () => shiftService.recordCashMovement(
          shiftId: openShift.id,
          userId: cashier1Id,
          userRole: UserRole.cashier,
          type: CashMovementType.expense,
          amount: 0,
          reason: 'شاي',
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.field,
          'field',
          'amount',
        )),
      );
    });

    test('Empty reason throws ValidationException', () async {
      expect(
        () => shiftService.recordCashMovement(
          shiftId: openShift.id,
          userId: cashier1Id,
          userRole: UserRole.cashier,
          type: CashMovementType.expense,
          amount: 500,
          reason: '   ',
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.field,
          'field',
          'reason',
        )),
      );
    });

    test('Cannot record cash movement into a closed shift', () async {
      await shiftService.closeShift(
        shiftId: openShift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        countedCash: 50000,
      );

      expect(
        () => shiftService.recordCashMovement(
          shiftId: openShift.id,
          userId: cashier1Id,
          userRole: UserRole.cashier,
          type: CashMovementType.expense,
          amount: 1000,
          reason: 'فواتير',
        ),
        throwsA(isA<BusinessRuleException>().having(
          (e) => e.key,
          'key',
          'shift_closed',
        )),
      );
    });
  });

  group('ShiftService - F2 Numeric Fixture & Variants (docs/06 §2 F2)', () {
    /// F2 Exact Specification:
    /// Opening 500.00 (50000);
    /// cash sales total 1,250.50 (125050);
    /// one credit sale 300.00 (30000, paid_amount = 0);
    /// cash debt payment 200.00 (20000);
    /// expense 75.00 (7500);
    /// cash refund on a return 50.00 (5000).
    ///
    /// Expected = 500.00 + 1,250.50 + 200.00 - 75.00 - 50.00 = 1,825.50 (182550 piasters).
    /// Counted 1,820.00 (182000) => Difference = -5.50 (-550 piasters, shortage).
    test('F2 Base: computes expected cash and difference exactly', () async {
      // 1. Open shift with 500.00
      final shift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      // Create a test customer for credit sales & payments
      final customerId = await db.into(db.customers).insert(
            CustomersCompanion.insert(
              uuid: 'cust-f2',
              name: 'عميل آجل تجريبي',
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );

      // 2. Cash sales total 1,250.50 (e.g. 2 sales: 1000.50 + 250.00)
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-sale-1',
              number: 'INV-001',
              type: 'sale',
              shiftId: shift.id,
              userId: cashier1Id,
              subtotal: 100050,
              total: 100050,
              paidAmount: 100050,
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              createdAt: clock.now(),
            ),
          );

      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-sale-2',
              number: 'INV-002',
              type: 'sale',
              shiftId: shift.id,
              userId: cashier1Id,
              subtotal: 25000,
              total: 25000,
              paidAmount: 25000,
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              createdAt: clock.now(),
            ),
          );

      // 3. One credit sale 300.00 (no cash => paid_amount 0, credit 30000)
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-credit-1',
              number: 'INV-003',
              type: 'sale',
              shiftId: shift.id,
              userId: cashier1Id,
              customerId: Value(customerId),
              subtotal: 30000,
              total: 30000,
              paidAmount: 0,
              paymentMethod: const Value('cash'),
              creditAmount: 30000,
              createdAt: clock.now(),
            ),
          );

      // 4. Cash debt payment 200.00 (in customer_ledger type='payment', amount=-20000, payment_method='cash')
      await db.into(db.customerLedger).insert(
            CustomerLedgerCompanion.insert(
              customerId: customerId,
              type: 'payment',
              amount: -20000, // payments reduce customer debt
              shiftId: Value(shift.id),
              paymentMethod: const Value('cash'),
              userId: cashier1Id,
              createdAt: clock.now(),
            ),
          );

      // 5. Expense 75.00
      await shiftService.recordCashMovement(
        shiftId: shift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        type: CashMovementType.expense,
        amount: 7500,
        reason: 'مصاريف تشغيل',
      );

      // 6. Cash refund on a return 50.00 (invoices type='return', paid_amount=5000)
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-ret-1',
              number: 'RET-001',
              type: 'return',
              originalInvoiceId: const Value(1),
              shiftId: shift.id,
              userId: cashier1Id,
              subtotal: 5000,
              total: 5000,
              paidAmount: 5000, // cash refunded
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              createdAt: clock.now(),
            ),
          );

      // VERIFY EXPECTED CASH FORMULA
      final summary = await shiftService.computeExpectedCash(shift.id);

      expect(summary.openingCash, 50000);
      expect(summary.cashSalesTotal, 125050);
      expect(summary.cashReturnsTotal, 5000);
      expect(summary.cashPaymentsTotal, 20000);
      expect(summary.outgoingTotal, 7500);
      expect(summary.depositsTotal, 0);

      // Expected = 50000 + 125050 - 5000 + 20000 + 0 - 7500 = 182550 (1,825.50 EGP)
      expect(summary.expectedCash, 182550);

      // Close shift with counted 1,820.00 (182000 piasters)
      final closed = await shiftService.closeShift(
        shiftId: shift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        countedCash: 182000,
      );

      expect(closed.expectedCash, 182550);
      expect(closed.countedCash, 182000);
      // Difference = 182000 - 182550 = -550 (-5.50 EGP shortage)
      expect(closed.difference, -550);
    });

    test('F2 Variant 1: add deposit 100.00 => expected 1,925.50', () async {
      final shift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      // Sale 1250.50
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-s1',
              number: 'INV-01',
              type: 'sale',
              shiftId: shift.id,
              userId: cashier1Id,
              subtotal: 125050,
              total: 125050,
              paidAmount: 125050,
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              createdAt: clock.now(),
            ),
          );

      // Expense 75.00
      await shiftService.recordCashMovement(
        shiftId: shift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        type: CashMovementType.expense,
        amount: 7500,
        reason: 'مصروف',
      );

      // Return 50.00
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-r1',
              number: 'RET-01',
              type: 'return',
              originalInvoiceId: const Value(1),
              shiftId: shift.id,
              userId: cashier1Id,
              subtotal: 5000,
              total: 5000,
              paidAmount: 5000,
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              createdAt: clock.now(),
            ),
          );

      // Customer payment 200.00
      final custId = await db.into(db.customers).insert(
            CustomersCompanion.insert(
              uuid: 'c-v1',
              name: 'عميل',
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );
      await db.into(db.customerLedger).insert(
            CustomerLedgerCompanion.insert(
              customerId: custId,
              type: 'payment',
              amount: -20000,
              shiftId: Value(shift.id),
              paymentMethod: const Value('cash'),
              userId: cashier1Id,
              createdAt: clock.now(),
            ),
          );

      // Deposit 100.00 (10000 piasters)
      await shiftService.recordCashMovement(
        shiftId: shift.id,
        userId: ownerId,
        userRole: UserRole.owner,
        type: CashMovementType.deposit,
        amount: 10000,
        reason: 'إيداع نقدي إضافي',
      );

      final summary = await shiftService.computeExpectedCash(shift.id);
      // 500.00 + 1250.50 + 200.00 + 100.00 - 75.00 - 50.00 = 1925.50 (192550 piasters)
      expect(summary.expectedCash, 192550);
    });

    test('F2 Variant 2: voided cash sale of 40.00 does not affect expected cash', () async {
      final shift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      // Valid completed sale 100.00
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-ok',
              number: 'INV-10',
              type: 'sale',
              shiftId: shift.id,
              userId: cashier1Id,
              subtotal: 10000,
              total: 10000,
              paidAmount: 10000,
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              status: const Value('completed'),
              createdAt: clock.now(),
            ),
          );

      // Voided sale 40.00 (status = 'voided')
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-void',
              number: 'INV-11',
              type: 'sale',
              shiftId: shift.id,
              userId: cashier1Id,
              subtotal: 4000,
              total: 4000,
              paidAmount: 4000,
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              status: const Value('voided'),
              createdAt: clock.now(),
            ),
          );

      final summary = await shiftService.computeExpectedCash(shift.id);
      // 50000 + 10000 = 60000 (voided 4000 excluded)
      expect(summary.expectedCash, 60000);
      expect(summary.cashSalesTotal, 10000);
    });

    test('F2 Variant 3: partial sale total 300.00 paid 100.00 adds only paid 100.00', () async {
      final shift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      final custId = await db.into(db.customers).insert(
            CustomersCompanion.insert(
              uuid: 'c-partial',
              name: 'عميل جزئي',
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );

      // Total 300.00, paid 100.00, credit 200.00
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-part',
              number: 'INV-12',
              type: 'sale',
              shiftId: shift.id,
              userId: cashier1Id,
              customerId: Value(custId),
              subtotal: 30000,
              total: 30000,
              paidAmount: 10000, // cash actually received
              paymentMethod: const Value('cash'),
              creditAmount: 20000,
              createdAt: clock.now(),
            ),
          );

      final summary = await shiftService.computeExpectedCash(shift.id);
      // 50000 + 10000 = 60000
      expect(summary.expectedCash, 60000);
      expect(summary.cashSalesTotal, 10000);
    });
  });

  group('ShiftService - Close Shift Rules & Permissions', () {
    late Shift openShift;

    setUp(() async {
      openShift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );
    });

    test('Freezes values and status on close', () async {
      final closed = await shiftService.closeShift(
        shiftId: openShift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        countedCash: 50000,
      );

      expect(closed.status, 'closed');
      expect(closed.closedBy, cashier1Id);
      expect(closed.closedAt, isNotNull);
      expect(closed.expectedCash, 50000);
      expect(closed.countedCash, 50000);
      expect(closed.difference, 0);

      // Audit log entry
      final audits = await db.select(db.auditLogs).get();
      final closeAudits = audits.where((a) => a.action == AuditActions.shiftClose);
      expect(closeAudits, hasLength(1));
    });

    test('Second close fails (shift_already_closed)', () async {
      await shiftService.closeShift(
        shiftId: openShift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        countedCash: 50000,
      );

      expect(
        () => shiftService.closeShift(
          shiftId: openShift.id,
          userId: cashier1Id,
          userRole: UserRole.cashier,
          countedCash: 50000,
        ),
        throwsA(isA<BusinessRuleException>().having(
          (e) => e.key,
          'key',
          'shift_already_closed',
        )),
      );
    });

    test('Cashier 2 cannot close shift opened by Cashier 1', () async {
      expect(
        () => shiftService.closeShift(
          shiftId: openShift.id,
          userId: cashier2Id,
          userRole: UserRole.cashier,
          countedCash: 50000,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('Manager or Owner can close shift opened by Cashier 1', () async {
      final closedByManager = await shiftService.closeShift(
        shiftId: openShift.id,
        userId: managerId,
        userRole: UserRole.manager,
        countedCash: 50000,
      );

      expect(closedByManager.status, 'closed');
      expect(closedByManager.closedBy, managerId);
    });

    test('Negative counted cash throws ValidationException', () async {
      expect(
        () => shiftService.closeShift(
          shiftId: openShift.id,
          userId: cashier1Id,
          userRole: UserRole.cashier,
          countedCash: -500,
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.field,
          'field',
          'countedCash',
        )),
      );
    });

    test('Discrepancy >= alert threshold requires note', () async {
      // Threshold is 5000 piasters (50 EGP).
      // Expected is 50000. Counted is 44000 => difference = -6000 (shortage of 60 EGP)
      expect(
        () => shiftService.closeShift(
          shiftId: openShift.id,
          userId: cashier1Id,
          userRole: UserRole.cashier,
          countedCash: 44000,
          note: null,
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'note_required_for_difference',
        )),
      );

      // Providing a valid note succeeds
      final closed = await shiftService.closeShift(
        shiftId: openShift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        countedCash: 44000,
        note: 'عجز ناتج عن خطأ فكة لأحد الزبائن',
      );

      expect(closed.difference, -6000);
      expect(closed.note, 'عجز ناتج عن خطأ فكة لأحد الزبائن');
    });

    test('Discrepancy < alert threshold does not require note', () async {
      // Counted is 49500 => difference = -500 (< 5000)
      final closed = await shiftService.closeShift(
        shiftId: openShift.id,
        userId: cashier1Id,
        userRole: UserRole.cashier,
        countedCash: 49500,
        note: null,
      );

      expect(closed.difference, -500);
      expect(closed.status, 'closed');
    });
  });

  group('ShiftService - 24 Hours Banner Check', () {
    test('Over 24 hours calculation is accurate', () async {
      final shift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      // Right after opening (0 hours elapsed)
      expect(await shiftService.isShiftOver24h(shift.id), isFalse);
      expect(await shiftService.isCurrentShiftOver24h(), isFalse);

      // 12 hours later
      clock.advance(const Duration(hours: 12));
      expect(await shiftService.isShiftOver24h(shift.id), isFalse);

      // Exactly 24 hours later
      clock.advance(const Duration(hours: 12));
      expect(await shiftService.isShiftOver24h(shift.id), isTrue);
      expect(await shiftService.isCurrentShiftOver24h(), isTrue);

      // 30 hours later
      clock.advance(const Duration(hours: 6));
      expect(await shiftService.isShiftOver24h(shift.id), isTrue);
    });
  });

  group('ShiftService - Transaction Atomicity (docs/06 §4)', () {
    test('closeShift rolls back completely if an error occurs during transaction', () async {
      final shift = await shiftService.openShift(
        userId: cashier1Id,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      // Create a failing audit service that throws on log()
      final failingAuditService = _FailingAuditService(db: db, clock: clock);

      final failingShiftService = ShiftService(
        db: db,
        shiftRepo: shiftRepo,
        settingsRepo: settingsRepo,
        auditService: failingAuditService,
        permissionService: const PermissionService(),
        clock: clock,
        uuidGenerator: uuidGenerator,
      );

      // Attempt to close shift
      expect(
        () => failingShiftService.closeShift(
          shiftId: shift.id,
          userId: cashier1Id,
          userRole: UserRole.cashier,
          countedCash: 50000,
        ),
        throwsA(isA<Exception>()),
      );

      // VERIFY DB ATOMICITY:
      // The shift must still be 'open' with no closed fields set!
      final shiftAfterFailedClose = await shiftRepo.findById(shift.id);
      expect(shiftAfterFailedClose!.status, 'open');
      expect(shiftAfterFailedClose.closedAt, isNull);
      expect(shiftAfterFailedClose.closedBy, isNull);
      expect(shiftAfterFailedClose.countedCash, isNull);
      expect(shiftAfterFailedClose.difference, isNull);
    });
  });
}

class _FailingAuditService extends AuditService {
  _FailingAuditService({required super.db, required super.clock});

  @override
  Future<int> log({
    required String action,
    int? userId,
    String? entity,
    int? entityId,
    Map<String, dynamic>? details,
    DatabaseConnectionUser? executor,
  }) async {
    throw Exception('Simulated DB / Audit crash during transaction');
  }
}
