import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/customers/data/customer_repository.dart';
import 'package:kashir_pos/features/customers/data/ledger_repository.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/customers/domain/models/ledger_models.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_service.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_statement_pdf_builder.dart';
import 'package:kashir_pos/features/customers/domain/services/ledger_service.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late CustomerRepository customerRepo;
  late CustomerService customerService;
  late LedgerRepository ledgerRepo;
  late LedgerService ledgerService;

  late User cashierUser;
  late User managerUser;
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
    clock = FakeClock(DateTime.utc(2026, 10, 1, 9, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.customersEnabled, true);

    auditService = AuditService(db: db, clock: clock);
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

    final now = clock.now();

    // Create test users
    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'cashier-uuid',
            name: 'كاشير المحل',
            role: 'cashier',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            createdAt: now,
            updatedAt: now,
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(cashierId)))
        .getSingle();

    final managerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'manager-uuid',
            name: 'المدير المسؤول',
            role: 'manager',
            pinHash: Uint8List.fromList([9, 8, 7, 6]),
            pinSalt: Uint8List.fromList([5, 4, 3, 2]),
            pinIterations: 10,
            createdAt: now,
            updatedAt: now,
          ),
        );
    managerUser = await (db.select(db.users)..where((u) => u.id.equals(managerId)))
        .getSingle();

    // Open active shift
    openShiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-uuid-1',
            deviceId: 'POS-01',
            openedBy: cashierUser.id,
            openedAt: now,
            openingCash: 50000,
            status: 'open',
          ),
        );
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  group('Step 7.5 — Customer Statement (كشف حساب عميل) Tests', () {
    test('F3 timeline produces exact statement lines, running balances, and totals', () async {
      // Setup F3 customer:
      // Initial opening balance: +1,000.00 EGP (Day 1)
      final t0 = DateTime.utc(2026, 10, 1, 10, 0);
      final customer = await customerService.createCustomer(
        CustomerInput(
          name: 'عميل كشف حساب F3',
          phone: '01099887766',
          address: 'الجيزة',
          openingBalance: Money.fromPounds(1000),
          openingBalanceNote: 'رصيد افتتاحي سابق',
        ),
        operator: managerUser,
      );

      // Step 1: Credit invoice total 500.00 (Day 2) -> +500.00 -> running 1,500.00
      final t1 = DateTime.utc(2026, 10, 5, 12, 0);
      final inv1 = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 50000,
        creditPiasters: 50000,
        createdAt: t1,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: inv1,
        creditAmount: Money.fromPounds(500),
        userId: cashierUser.id,
        createdAt: t1,
      );

      // Step 2: Partial invoice total 300.00, paid 100.00, credit 200.00 (Day 3) -> +200.00 -> running 1,700.00
      final t2 = DateTime.utc(2026, 10, 10, 14, 0);
      final inv2 = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 30000,
        paidPiasters: 10000,
        creditPiasters: 20000,
        createdAt: t2,
      );
      await ledgerService.recordInvoiceCredit(
        customerId: customer.id,
        invoiceId: inv2,
        creditAmount: Money.fromPounds(200),
        userId: cashierUser.id,
        createdAt: t2,
      );

      // Step 3: Payment 400.00 (Day 4) -> -400.00 -> running 1,300.00
      final t3 = DateTime.utc(2026, 10, 15, 11, 0);
      await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(400),
        shiftId: openShiftId,
        operator: cashierUser,
        note: 'سداد دفعة نقدية',
        createdAt: t3,
      );

      // Step 4: Return against invoice 1 with debt reduction 100.00 (Day 5) -> -100.00 -> running 1,200.00
      final t4 = DateTime.utc(2026, 10, 20, 16, 0);
      final retInv = await createTestInvoice(
        customerId: customer.id,
        totalPiasters: 10000,
        creditPiasters: 10000,
        createdAt: t4,
      );
      await ledgerService.recordReturnCredit(
        customerId: customer.id,
        returnInvoiceId: retInv,
        debtReduction: Money.fromPounds(100),
        userId: managerUser.id,
        createdAt: t4,
      );

      // Step 5: Void of invoice 2 -> -200.00 (Day 6) -> running 1,000.00
      final t5 = DateTime.utc(2026, 10, 25, 18, 0);
      await ledgerService.recordVoidReversal(
        customerId: customer.id,
        voidedInvoiceId: inv2,
        creditReversal: Money.fromPounds(200),
        userId: managerUser.id,
        createdAt: t5,
      );

      // Query full statement (no date range)
      final statement = await ledgerService.getStatement(customerId: customer.id);

      expect(statement.customerName, 'عميل كشف حساب F3');
      expect(statement.phone, '01099887766');
      expect(statement.openingBalance, const Money.zero()); // Full history has opening balance 0
      expect(statement.closingBalance, Money.fromPounds(1000));
      expect(statement.totalDebits, Money.fromPounds(1700)); // 1000 + 500 + 200 = 1,700
      expect(statement.totalCredits, Money.fromPounds(700)); // 400 + 100 + 200 = 700

      expect(statement.lines.length, 6);

      // Line 0: Opening balance
      expect(statement.lines[0].type, 'opening_balance');
      expect(statement.lines[0].amount, Money.fromPounds(1000));
      expect(statement.lines[0].runningBalance, Money.fromPounds(1000));

      // Line 1: Invoice 1 credit
      expect(statement.lines[1].type, 'invoice');
      expect(statement.lines[1].amount, Money.fromPounds(500));
      expect(statement.lines[1].runningBalance, Money.fromPounds(1500));

      // Line 2: Invoice 2 credit
      expect(statement.lines[2].type, 'invoice');
      expect(statement.lines[2].amount, Money.fromPounds(200));
      expect(statement.lines[2].runningBalance, Money.fromPounds(1700));

      // Line 3: Payment
      expect(statement.lines[3].type, 'payment');
      expect(statement.lines[3].amount, Money.fromPounds(-400));
      expect(statement.lines[3].runningBalance, Money.fromPounds(1300));

      // Line 4: Return debt reduction
      expect(statement.lines[4].type, 'return');
      expect(statement.lines[4].amount, Money.fromPounds(-100));
      expect(statement.lines[4].runningBalance, Money.fromPounds(1200));

      // Line 5: Void reversal
      expect(statement.lines[5].type, 'void');
      expect(statement.lines[5].amount, Money.fromPounds(-200));
      expect(statement.lines[5].runningBalance, Money.fromPounds(1000));
    });

    test('Statement with date range filter calculates prior opening balance accurately', () async {
      final customer = await customerService.createCustomer(
        CustomerInput(
          name: 'عميل تصفية بالتاريخ',
          openingBalance: Money.fromPounds(1000),
        ),
        operator: managerUser,
      );

      // Transaction 1 on 2026/10/05: +500.00
      final t1 = DateTime.utc(2026, 10, 5, 12, 0);
      final inv1 = await createTestInvoice(customerId: customer.id, totalPiasters: 50000, creditPiasters: 50000, createdAt: t1);
      await ledgerService.recordInvoiceCredit(customerId: customer.id, invoiceId: inv1, creditAmount: Money.fromPounds(500), userId: cashierUser.id, createdAt: t1);

      // Transaction 2 on 2026/10/15: payment -400.00
      final t2 = DateTime.utc(2026, 10, 15, 12, 0);
      await ledgerService.recordPayment(customerId: customer.id, amount: Money.fromPounds(400), shiftId: openShiftId, operator: cashierUser, createdAt: t2);

      // Transaction 3 on 2026/10/25: payment -100.00
      final t3 = DateTime.utc(2026, 10, 25, 12, 0);
      await ledgerService.recordPayment(customerId: customer.id, amount: Money.fromPounds(100), shiftId: openShiftId, operator: cashierUser, createdAt: t3);

      // Filter range: from 2026/10/10 to 2026/10/20 (contains only Transaction 2)
      final fromDate = DateTime.utc(2026, 10, 10);
      final toDate = DateTime.utc(2026, 10, 20, 23, 59, 59);

      final statement = await ledgerService.getStatement(
        customerId: customer.id,
        fromDate: fromDate,
        toDate: toDate,
      );

      // Opening balance before 2026/10/10 was 1,000 + 500 = 1,500.00 EGP
      expect(statement.openingBalance, Money.fromPounds(1500));
      expect(statement.lines.length, 1);
      expect(statement.lines[0].type, 'payment');
      expect(statement.lines[0].amount, Money.fromPounds(-400));
      // Running balance after -400 = 1,100.00 EGP
      expect(statement.lines[0].runningBalance, Money.fromPounds(1100));

      expect(statement.totalDebits, const Money.zero());
      expect(statement.totalCredits, Money.fromPounds(400));
      expect(statement.closingBalance, Money.fromPounds(1100));
    });

    test('CustomerStatementPdfBuilder generates valid A4 document with statement tables', () async {
      final fontFile = File('assets/fonts/Cairo.ttf');
      final font = fontFile.existsSync()
          ? pw.Font.ttf(fontFile.readAsBytesSync().buffer.asByteData())
          : pw.Font.helvetica();
      final builder = CustomerStatementPdfBuilder(font: font, fontBold: font);

      const businessInfo = ReceiptBusinessInfo(
        name: 'محل يومية التجاري',
        phone: '01234567890',
        address: 'ميدان التحرير - القاهرة',
        brandFooter: 'برنامج يومية لإدارة نقاط البيع',
      );

      final statement = CustomerStatement(
        customerId: 1,
        customerName: 'الحاج مصطفى عثمان',
        phone: '01012345678',
        address: 'المعادي - القاهرة',
        fromDate: DateTime.utc(2026, 10, 1),
        toDate: DateTime.utc(2026, 10, 31),
        openingBalance: Money.fromPounds(1500),
        closingBalance: Money.fromPounds(1100),
        totalDebits: Money.fromPounds(200),
        totalCredits: Money.fromPounds(600),
        lines: [
          StatementLine(
            id: 1,
            type: 'invoice',
            invoiceNumber: 'INV-000001',
            amount: Money.fromPounds(200),
            runningBalance: Money.fromPounds(1700),
            createdAt: DateTime.utc(2026, 10, 5, 14, 0),
          ),
          StatementLine(
            id: 2,
            type: 'payment',
            amount: Money.fromPounds(-600),
            runningBalance: Money.fromPounds(1100),
            note: 'سداد نقدي',
            createdAt: DateTime.utc(2026, 10, 18, 11, 30),
          ),
        ],
      );

      final bytes = await builder.build(
        statement: statement,
        businessInfo: businessInfo,
        periodLabel: 'شهر أكتوبر 2026',
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
    });
  });
}
