import 'dart:convert';
import 'dart:io';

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
import 'package:kashir_pos/features/customers/domain/models/ledger_models.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_service.dart';
import 'package:kashir_pos/features/customers/domain/services/ledger_service.dart';
import 'package:kashir_pos/features/customers/domain/services/payment_receipt_pdf_builder.dart';
import 'package:kashir_pos/features/reports/data/report_repository.dart';
import 'package:kashir_pos/features/reports/domain/models/report_models.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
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
  late ShiftRepository shiftRepo;
  late ReportRepository reportRepo;

  late User cashierUser;
  late User managerUser;
  late int openShiftId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.customersEnabled, true);

    auditService = AuditService(db: db, clock: clock);
    customerRepo = CustomerRepository(db: db, clock: clock);
    ledgerRepo = LedgerRepository(db: db, clock: clock);
    shiftRepo = ShiftRepository(db: db);
    reportRepo = ReportRepository(db: db);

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

    // Insert users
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
            openingCash: 50000, // 500.00 EGP
            status: 'open',
          ),
        );
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  group('Step 7.4 — Customer Payments & Shift Expected Cash (docs/03 §9 & docs/07 §7.4)', () {
    test('F2 Variant with customer payment: expected cash includes customer payments correctly', () async {
      final now = clock.now();

      // 1. Base Shift: opening cash 500.00 EGP (50,000 piasters)
      // 2. Cash sales: 1,450.50 EGP (145,050 piasters)
      final sale1Id = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'sale-1',
              number: 'INV-101',
              type: 'sale',
              status: const Value('completed'),
              shiftId: openShiftId,
              userId: cashierUser.id,
              subtotal: 145050,
              total: 145050,
              paidAmount: 145050,
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              createdAt: now,
            ),
          );

      // 3. Cash returns: 125.00 EGP (12,500 piasters)
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'return-1',
              number: 'RET-101',
              type: 'return',
              originalInvoiceId: Value(sale1Id),
              status: const Value('completed'),
              shiftId: openShiftId,
              userId: managerUser.id,
              subtotal: 12500,
              total: 12500,
              paidAmount: 12500, // cash refunded to customer
              paymentMethod: const Value('cash'),
              creditAmount: 0,
              createdAt: now,
            ),
          );

      // 4. Create customer with 1,000.00 EGP debt
      final customer = await customerService.createCustomer(
        CustomerInput(
          name: 'عميل سداد F2',
          phone: '01012345678',
          openingBalance: Money.fromPounds(1000),
          openingBalanceNote: 'رصيد سابق',
        ),
        operator: managerUser,
      );

      // 5. Customer pays 300.00 EGP (30,000 piasters) in cash during this shift
      final paymentResult = await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(300),
        shiftId: openShiftId,
        operator: cashierUser,
        note: 'سداد دفعة من الحساب',
      );

      expect(paymentResult.amount, Money.fromPounds(300));
      expect(paymentResult.previousBalance, Money.fromPounds(1000));
      expect(paymentResult.balance, Money.fromPounds(700)); // 1,000 - 300 = 700

      // 6. Verify Expected Cash:
      // Expected = 50,000 (opening)
      //          + 145,050 (cash sales)
      //          - 12,500 (cash returns)
      //          + 30,000 (customer payment in cash)
      //          = 212,550 piasters (2,125.50 EGP)
      final shiftSummary = await shiftRepo.computeExpectedCash(openShiftId);
      expect(shiftSummary.openingCash, 50000);
      expect(shiftSummary.cashSalesTotal, 145050);
      expect(shiftSummary.cashReturnsTotal, 12500);
      expect(shiftSummary.cashPaymentsTotal, 30000);
      expect(shiftSummary.expectedCash, 212550);
    });

    test('Customer payment without an open shift is strictly blocked (Golden Rule 7)', () async {
      // Close the shift
      await (db.update(db.shifts)..where((s) => s.id.equals(openShiftId))).write(
        const ShiftsCompanion(status: Value('closed')),
      );

      final customer = await customerService.createCustomer(
        CustomerInput(name: 'عميل بدون وردية', openingBalance: Money.fromPounds(500)),
        operator: managerUser,
      );

      expect(
        () => ledgerService.recordPayment(
          customerId: customer.id,
          amount: Money.fromPounds(100),
          shiftId: openShiftId,
          operator: cashierUser,
        ),
        throwsA(isA<BusinessRuleException>().having(
          (e) => e.key,
          'key',
          'shift_not_open',
        )),
      );
    });

    test('Over-payment results in negative balance (credit in customer favour)', () async {
      final customer = await customerService.createCustomer(
        CustomerInput(name: 'عميل سداد فائض', openingBalance: Money.fromPounds(200)),
        operator: managerUser,
      );

      // Customer owes 200.00 EGP, but pays 350.00 EGP
      final result = await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(350),
        shiftId: openShiftId,
        operator: cashierUser,
      );

      // Previous balance: 200.00 EGP
      expect(result.previousBalance, Money.fromPounds(200));
      // New balance: -150.00 EGP (store credit for customer)
      expect(result.balance, Money.fromPounds(-150));
      expect(result.hasCredit, isTrue);
      expect(result.hasDebt, isFalse);

      final balance = await ledgerService.getBalance(customer.id);
      expect(balance, Money.fromPounds(-150));
    });

    test('Zero or negative payment amount is rejected with ValidationException', () async {
      final customer = await customerService.createCustomer(
        CustomerInput(name: 'عميل قيمة غير صحيحة', openingBalance: Money.fromPounds(100)),
        operator: managerUser,
      );

      expect(
        () => ledgerService.recordPayment(
          customerId: customer.id,
          amount: const Money.zero(),
          shiftId: openShiftId,
          operator: cashierUser,
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'invalid_payment_amount',
        )),
      );

      expect(
        () => ledgerService.recordPayment(
          customerId: customer.id,
          amount: Money.fromPounds(-50),
          shiftId: openShiftId,
          operator: cashierUser,
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Customer payment appears in ReportRepository debtCollected and Z-Report', () async {
      final customer = await customerService.createCustomer(
        CustomerInput(name: 'عميل تقارير', openingBalance: Money.fromPounds(500)),
        operator: managerUser,
      );

      await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(250),
        shiftId: openShiftId,
        operator: cashierUser,
        note: 'سداد نقدي في الوردية',
      );

      // Z-Report Data
      final zReport = await reportRepo.getShiftReportData(openShiftId);
      expect(zReport.totalDebtCollected, Money.fromPounds(250));
      expect(zReport.debtPayments.length, 1);
      expect(zReport.debtPayments.first.customerName, 'عميل تقارير');
      expect(zReport.debtPayments.first.amount, Money.fromPounds(250));

      // Day summary
      final now = clock.now();
      final period = BusinessPeriod(
        type: ReportPeriodType.today,
        start: DateTime(now.year, now.month, now.day),
        end: DateTime(now.year, now.month, now.day, 23, 59, 59),
        label: 'اليوم',
      );
      final metrics = await reportRepo.computeDashboardMetrics(period);
      expect(metrics.debtCollected, Money.fromPounds(250));
    });

    test('Audit log records customer.payment action', () async {
      final customer = await customerService.createCustomer(
        CustomerInput(name: 'عميل سجل التدقيق', openingBalance: Money.fromPounds(300)),
        operator: managerUser,
      );

      final payment = await ledgerService.recordPayment(
        customerId: customer.id,
        amount: Money.fromPounds(150),
        shiftId: openShiftId,
        operator: cashierUser,
      );

      final logs = await (db.select(db.auditLogs)
            ..where((a) => a.action.equals('customer.payment')))
          .get();

      expect(logs.length, 1);
      final log = logs.first;
      expect(log.userId, cashierUser.id);
      expect(log.entity, 'customer');
      expect(log.entityId, customer.id);

      final details = jsonDecode(log.details!) as Map<String, dynamic>;
      expect(details['ledger_id'], payment.ledgerId);
      expect(details['amount'], 15000);
      expect(details['shift_id'], openShiftId);
      expect(details['customer_name'], 'عميل سجل التدقيق');
    });

    test('PaymentReceiptPdfBuilder builds valid thermal 80mm and A4 PDFs', () async {
      final fontFile = File('assets/fonts/Cairo.ttf');
      final font = fontFile.existsSync()
          ? pw.Font.ttf(fontFile.readAsBytesSync().buffer.asByteData())
          : pw.Font.helvetica();
      final builder = PaymentReceiptPdfBuilder(font: font, fontBold: font);

      const businessInfo = ReceiptBusinessInfo(
        name: 'سوبرماركت يومية',
        phone: '01000000000',
        address: 'القاهرة - مصر',
        footer: 'شكراً لتعاملكم معنا',
      );

      final payment = CustomerPaymentResult(
        customerId: 1,
        customerName: 'عميل إيصال تجريبي',
        customerPhone: '01122334455',
        balance: Money.fromPounds(200),
        ledgerId: 42,
        amount: Money.fromPounds(300),
        previousBalance: Money.fromPounds(500),
        shiftId: openShiftId,
        operatorId: cashierUser.id,
        operatorName: cashierUser.name,
        createdAt: clock.now(),
        note: 'سداد نقدي تجريبي',
      );

      // Thermal 80mm
      final thermalBytes = await builder.build(
        payment: payment,
        businessInfo: businessInfo,
        layout: ReceiptLayout.thermal80mm,
      );
      expect(thermalBytes, isNotEmpty);
      expect(String.fromCharCodes(thermalBytes.sublist(0, 5)), '%PDF-');

      // A4 format
      final a4Bytes = await builder.build(
        payment: payment,
        businessInfo: businessInfo,
        layout: ReceiptLayout.a4,
      );
      expect(a4Bytes, isNotEmpty);
      expect(String.fromCharCodes(a4Bytes.sublist(0, 5)), '%PDF-');
    });
  });
}
