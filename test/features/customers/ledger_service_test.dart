import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/customers/data/customer_repository.dart';
import 'package:kashir_pos/features/customers/data/ledger_repository.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_service.dart';
import 'package:kashir_pos/features/customers/domain/services/ledger_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late SettingsRepository settingsRepo;
  late CustomerRepository customerRepo;
  late LedgerRepository ledgerRepo;
  late CustomerService customerService;
  late LedgerService ledgerService;

  late User managerUser;
  late User cashierUser;
  late int openShiftId;

  var nextInvoiceNumber = 1;

  Future<int> createTestInvoice({
    int? customerId,
    int totalPiasters = 10000,
    int paidPiasters = 0,
    int creditPiasters = 10000,
    DateTime? createdAt,
  }) async {
    final num = (nextInvoiceNumber++).toString().padLeft(6, '0');
    return db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-uuid-$num',
            number: 'INV-$num',
            type: 'sale',
            shiftId: openShiftId,
            userId: cashierUser.id,
            customerId: Value(customerId),
            status: const Value('completed'),
            subtotal: totalPiasters,
            discountAmount: const Value(0),
            taxAmount: const Value(0),
            total: totalPiasters,
            paidAmount: paidPiasters,
            creditAmount: creditPiasters,
            paymentMethod: const Value('cash'),
            createdAt: createdAt ?? clock.now(),
          ),
        );
  }

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.customersEnabled, true);

    customerRepo = CustomerRepository(db: db, clock: clock);
    ledgerRepo = LedgerRepository(db: db, clock: clock);

    customerService = CustomerService(
      customerRepository: customerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );

    ledgerService = LedgerService(
      ledgerRepository: ledgerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
      db: db,
      clock: clock,
    );

    // Create test users
    final now = clock.now();
    final managerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'manager-uuid',
            name: 'المدير طارق',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            role: 'manager',
            createdAt: now,
            updatedAt: now,
          ),
        );
    managerUser = await (db.select(db.users)..where((u) => u.id.equals(managerId)))
        .getSingle();

    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'cashier-uuid',
            name: 'الكاشير حازم',
            pinHash: Uint8List.fromList([9, 8, 7, 6]),
            pinSalt: Uint8List.fromList([5, 4, 3, 2]),
            pinIterations: 10,
            role: 'cashier',
            createdAt: now,
            updatedAt: now,
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(cashierId)))
        .getSingle();

    // Create an open shift for payments
    openShiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-uuid',
            deviceId: 'POS-01',
            openedBy: cashierUser.id,
            openedAt: now,
            openingCash: 50000, // 500.00 EGP
            status: 'open',
          ),
        );
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  group('LedgerService & F3 Fixture Verification', () {
    test('F3 fixture exact verification across all 5 steps', () async {
      // Customer starts with opening balance +1,000.00 EGP
      final customer = await customerService.createCustomer(
        CustomerInput(
          name: 'عميل اختبار F3',
          creditLimit: Money.fromPounds(2000),
          openingBalance: Money.fromPounds(1000),
          openingBalanceNote: 'رصيد افتتاحي من الدفتر القديم',
        ),
        operator: managerUser,
      );

      var balance = await ledgerService.getBalance(customer.id);
      expect(balance, Money.fromPounds(1000), reason: 'Initial opening balance');

      // 1. Credit invoice total 500.00, paid 0 -> ledger +500.00 -> 1,500.00
      final inv1 = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 50000,
        creditPiasters: 50000,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: inv1,
        creditAmount: Money.fromPounds(500),
        userId: cashierUser.id,
      );
      balance = await ledgerService.getBalance(customer.id);
      expect(balance, Money.fromPounds(1500), reason: 'After credit invoice 1');

      // 2. Partial invoice total 300.00, paid 100.00 -> credit 200.00 -> 1,700.00
      final inv2 = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 30000,
        paidPiasters: 10000,
        creditPiasters: 20000,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: inv2,
        creditAmount: Money.fromPounds(200),
        userId: cashierUser.id,
      );
      balance = await ledgerService.getBalance(customer.id);
      expect(balance, Money.fromPounds(1700), reason: 'After partial invoice 2');

      // 3. Payment 400.00 -> -400.00 -> 1,300.00
      await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(400),
        shiftId: openShiftId,
        operator: cashierUser,
      );
      balance = await ledgerService.getBalance(customer.id);
      expect(balance, Money.fromPounds(1300), reason: 'After payment 400.00');

      // 4. Return against invoice 1 with debt reduction 100.00 -> -100.00 -> 1,200.00
      final invReturn = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 10000,
        creditPiasters: 10000,
      );
      await ledgerService.recordReturnCredit(
        customerId: customer.id,
        returnInvoiceId: invReturn,
        debtReduction: Money.fromPounds(100),
        userId: managerUser.id,
      );
      balance = await ledgerService.getBalance(customer.id);
      expect(balance, Money.fromPounds(1200), reason: 'After return debt reduction 100.00');

      // 5. Void of invoice 2 (open shift) -> void entry -200.00 -> 1,000.00
      await ledgerService.recordVoidReversal(
        customerId: customer.id,
        voidedInvoiceId: inv2,
        creditReversal: Money.fromPounds(200),
        userId: managerUser.id,
      );
      balance = await ledgerService.getBalance(customer.id);
      expect(balance, Money.fromPounds(1000), reason: 'After void of invoice 2');
    });

    test('Credit limit check with warning and remaining credit calculations', () async {
      final customer = await customerService.createCustomer(
        CustomerInput(
          name: 'عميل حد ائتماني',
          creditLimit: Money.fromPounds(1000),
          openingBalance: Money.fromPounds(800),
        ),
        operator: managerUser,
      );

      var info = await ledgerService.getBalanceInfo(customer.id);
      expect(info.balance, Money.fromPounds(800));
      expect(info.isOverLimit, isFalse);
      expect(info.remainingCredit, Money.fromPounds(200));

      // Add 300.00 credit -> balance becomes 1,100.00 > 1,000.00 limit
      final invLimit = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 30000,
        creditPiasters: 30000,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: invLimit,
        creditAmount: Money.fromPounds(300),
        userId: cashierUser.id,
      );

      info = await ledgerService.getBalanceInfo(customer.id);
      expect(info.balance, Money.fromPounds(1100));
      expect(info.isOverLimit, isTrue);
      expect(info.remainingCredit, const Money.zero());
    });

    test('FIFO Aging Calculation exact scenario from docs/07 §7.2', () async {
      final customer = await customerService.createCustomer(
        const CustomerInput(name: 'عميل تعمير ديون'),
        operator: managerUser,
      );

      final now = clock.now();

      // Invoice 1: 300.00 EGP created 40 days ago
      final date40DaysAgo = now.subtract(const Duration(days: 40));
      final invAging1 = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 30000,
        creditPiasters: 30000,
        createdAt: date40DaysAgo,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: invAging1,
        creditAmount: Money.fromPounds(300),
        userId: cashierUser.id,
        createdAt: date40DaysAgo,
      );

      // Invoice 2: 200.00 EGP created 10 days ago
      final date10DaysAgo = now.subtract(const Duration(days: 10));
      final invAging2 = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 20000,
        creditPiasters: 20000,
        createdAt: date10DaysAgo,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: invAging2,
        creditAmount: Money.fromPounds(200),
        userId: cashierUser.id,
        createdAt: date10DaysAgo,
      );

      // Payment: 350.00 EGP created 5 days ago
      final date5DaysAgo = now.subtract(const Duration(days: 5));
      await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(350),
        shiftId: openShiftId,
        operator: cashierUser,
        createdAt: date5DaysAgo,
      );

      // Total balance = 300 + 200 - 350 = 150.00 EGP
      // FIFO: 350 pays off Invoice 1 (300) completely + 50 from Invoice 2.
      // Remaining 150 is from Invoice 2 (10 days old, bucket 0-30).
      final aging = await ledgerService.getAging(customer.id, asOfDate: now);

      expect(aging.currentBalance, Money.fromPounds(150));
      expect(aging.bucket0to30, Money.fromPounds(150));
      expect(aging.bucket31to60, const Money.zero());
      expect(aging.bucket61to90, const Money.zero());
      expect(aging.bucket90Plus, const Money.zero());
      expect(aging.totalAged, Money.fromPounds(150));
      expect(aging.unallocatedCredit, const Money.zero());
    });

    test('Customer Statement (كشف حساب) produces accurate running balances and date range', () async {
      final customer = await customerService.createCustomer(
        const CustomerInput(name: 'عميل كشف حساب'),
        operator: managerUser,
      );

      final t1 = DateTime.utc(2026, 10, 1, 10, 0);
      final t2 = DateTime.utc(2026, 10, 5, 11, 0);
      final t3 = DateTime.utc(2026, 10, 10, 12, 0);
      final t4 = DateTime.utc(2026, 10, 15, 14, 0);

      // t1: Invoice 1,000.00 EGP
      final invStmt1 = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 100000,
        creditPiasters: 100000,
        createdAt: t1,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: invStmt1,
        creditAmount: Money.fromPounds(1000),
        userId: cashierUser.id,
        createdAt: t1,
      );

      // t2: Payment 300.00 EGP
      await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(300),
        shiftId: openShiftId,
        operator: cashierUser,
        createdAt: t2,
      );

      // t3: Invoice 500.00 EGP
      final invStmt2 = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 50000,
        creditPiasters: 50000,
        createdAt: t3,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: invStmt2,
        creditAmount: Money.fromPounds(500),
        userId: cashierUser.id,
        createdAt: t3,
      );

      // t4: Payment 200.00 EGP
      await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(200),
        shiftId: openShiftId,
        operator: cashierUser,
        createdAt: t4,
      );

      // Full Statement
      final fullStatement = await ledgerService.getStatement(customerId: customer.id);
      expect(fullStatement.lines.length, 4);
      expect(fullStatement.openingBalance, const Money.zero());
      expect(fullStatement.lines[0].runningBalance, Money.fromPounds(1000));
      expect(fullStatement.lines[1].runningBalance, Money.fromPounds(700));
      expect(fullStatement.lines[2].runningBalance, Money.fromPounds(1200));
      expect(fullStatement.lines[3].runningBalance, Money.fromPounds(1000));
      expect(fullStatement.closingBalance, Money.fromPounds(1000));
      expect(fullStatement.totalDebits, Money.fromPounds(1500));
      expect(fullStatement.totalCredits, Money.fromPounds(500));

      // Filtered Statement starting at t3
      final rangeStatement = await ledgerService.getStatement(
        customerId: customer.id,
        fromDate: DateTime.utc(2026, 10, 8),
      );
      expect(rangeStatement.openingBalance, Money.fromPounds(700));
      expect(rangeStatement.lines.length, 2);
      expect(rangeStatement.lines[0].runningBalance, Money.fromPounds(1200));
      expect(rangeStatement.lines[1].runningBalance, Money.fromPounds(1000));
      expect(rangeStatement.closingBalance, Money.fromPounds(1000));
    });

    test('Payment requires an open shift; throws if shift is closed', () async {
      final customer = await customerService.createCustomer(
        const CustomerInput(name: 'عميل سداد بدون وردية'),
        operator: managerUser,
      );

      // Create a closed shift
      final closedShiftId = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'closed-shift-uuid',
              deviceId: 'POS-02',
              openedBy: cashierUser.id,
              openedAt: clock.now().subtract(const Duration(days: 1)),
              closedAt: Value(clock.now().subtract(const Duration(hours: 12))),
              openingCash: 10000,
              status: 'closed',
            ),
          );

      expect(
        () => ledgerService.recordPayment(
          customerId: customer.id,
          amount: Money.fromPounds(200),
          shiftId: closedShiftId,
          operator: cashierUser,
        ),
        throwsA(isA<BusinessRuleException>()),
      );
    });

    test('Adjustment requires manager/owner role; cashier throws PermissionDeniedException', () async {
      final customer = await customerService.createCustomer(
        const CustomerInput(name: 'عميل تسوية'),
        operator: managerUser,
      );

      // Cashier attempt
      expect(
        () => ledgerService.recordAdjustment(
          customerId: customer.id,
          amount: Money.fromPounds(50),
          reason: 'تسوية رصيد',
          operator: cashierUser,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      // Manager attempt succeeds
      final info = await ledgerService.recordAdjustment(
        customerId: customer.id,
        amount: Money.fromPounds(50),
        reason: 'خصم تسوية معتمدة',
        operator: managerUser,
      );
      expect(info.balance, Money.fromPounds(50));
    });

    test('Statement performance on 1,000 ledger entries executes in < 100 ms', () async {
      final customer = await customerService.createCustomer(
        const CustomerInput(name: 'عميل حركات كبيرة'),
        operator: managerUser,
      );

      // Insert 1,000 ledger entries in a single transaction
      final startTime = clock.now();
      await db.transaction(() async {
        for (var i = 1; i <= 1000; i++) {
          final isCredit = i % 2 == 0;
          await ledgerRepo.insertEntry(
            customerId: customer.id,
            type: isCredit ? 'invoice' : 'payment',
            amount: isCredit ? 1000 : -1000,
            shiftId: isCredit ? null : openShiftId,
            userId: cashierUser.id,
            createdAt: startTime.add(Duration(minutes: i)),
          );
        }
      });

      // Measure statement retrieval and running balance computation
      final stopwatch = Stopwatch()..start();
      final statement = await ledgerService.getStatement(customerId: customer.id);
      stopwatch.stop();

      expect(statement.lines.length, 1000);
      expect(statement.closingBalance, const Money.zero());
      expect(
        stopwatch.elapsedMilliseconds,
        lessThan(100),
        reason: 'Large customer statement (1,000 entries) should compute in < 100 ms',
      );
    });
  });
}
