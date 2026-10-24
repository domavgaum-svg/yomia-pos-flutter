import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/reports/data/report_repository.dart';
import 'package:kashir_pos/features/reports/domain/models/report_models.dart';
import 'package:kashir_pos/features/reports/domain/services/report_pdf_builder.dart';
import 'package:kashir_pos/features/reports/domain/services/report_service.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart'
    show ReceiptBusinessInfo;
import 'package:kashir_pos/features/shifts/presentation/widgets/z_report_sheet.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late ReportRepository reportRepo;
  late ReportService reportService;
  late pw.Font cairoFont;

  late int cashierId;
  late int unitId;
  late int prodId;
  late int customerId;

  setUpAll(() {
    final fontFile = File('assets/fonts/Cairo.ttf');
    final fontBytes = fontFile.readAsBytesSync();
    cairoFont = pw.Font.ttf(fontBytes.buffer.asByteData());
  });

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    reportRepo = ReportRepository(db: db);
    reportService = ReportService(
      reportRepo: reportRepo,
      settingsRepo: settingsRepo,
      clock: clock,
    );

    // Users
    await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'u-owner',
            name: 'أحمد المالك',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'u-cashier',
            name: 'محمود كاشير',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    final units = await db.select(db.units).get();
    unitId = units.first.id;

    prodId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-1',
            name: 'جبنة بيضاء 500 جم',
            nameSearch: 'جبنة بيضاء 500 جم',
            unitId: unitId,
            sellPrice: 2500, // 25.00 EGP
            costPrice: const drift.Value(1800), // 18.00 EGP
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    customerId = await db.into(db.customers).insert(
          CustomersCompanion.insert(
            uuid: 'cust-1',
            name: 'عميل آجل ممتاز',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('Shift Z-Report Data Reconciliation (Fixture F2)', () {
    test('Calculates exact cash reconciliation and breakdowns per §12', () async {
      // Create closed shift matching Fixture F2:
      // Opening: 200.00 EGP (20,000 piasters)
      // Sales cash: 235.50 EGP (23,550 piasters)
      // Deposit: 1,500.00 EGP (150,000 piasters)
      // Expense: 60.00 EGP (6,000 piasters)
      // Withdrawal: 50.00 EGP (5,000 piasters)
      // Return: 40.00 EGP (4,000 piasters)
      // Debt collection: 40.00 EGP (4,000 piasters)
      // Expected: 20,000 + 23,550 + 150,000 - 6,000 - 5,000 - 4,000 + 4,000 = 182,550 (1,825.50 EGP)
      // Counted: 182,000 (1,820.00 EGP)
      // Diff: -550 (-5.50 EGP shortage)

      final shiftId = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'shift-f2',
              deviceId: 'dev-1',
              openedBy: cashierId,
              openedAt: clock.now().subtract(const Duration(hours: 6)),
              closedBy: drift.Value(cashierId),
              closedAt: drift.Value(clock.now()),
              openingCash: 20000,
              countedCash: const drift.Value(182000),
              expectedCash: const drift.Value(182550),
              difference: const drift.Value(-550),
              status: 'closed',
            ),
          );

      // 1. Sale Invoice (Cash 235.50 EGP)
      final invSaleId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-sale-1',
              number: 'INV-001',
              type: 'sale',
              shiftId: shiftId,
              userId: cashierId,
              status: const drift.Value('completed'),
              subtotal: 23550,
              total: 23550,
              paidAmount: 23550,
              paymentMethod: const drift.Value('cash'),
              creditAmount: 0,
              createdAt: clock.now().subtract(const Duration(hours: 4)),
            ),
          );

      await db.into(db.invoiceItems).insert(
            InvoiceItemsCompanion.insert(
              invoiceId: invSaleId,
              productId: prodId,
              productName: 'جبنة بيضاء 500 جم',
              unitName: 'قطعة',
              qtyMilli: 10000, // 10 pieces
              baseQtyMilli: 10000,
              unitPrice: 2355,
              unitCost: 1500,
              lineTotal: 23550,
            ),
          );

      // 2. Return Invoice (Refund 40.00 EGP)
      final invReturnId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-ret-1',
              number: 'RET-001',
              type: 'return',
              originalInvoiceId: const drift.Value(1),
              shiftId: shiftId,
              userId: cashierId,
              status: const drift.Value('completed'),
              subtotal: 4000,
              total: 4000,
              paidAmount: 4000,
              paymentMethod: const drift.Value('cash'),
              creditAmount: 0,
              createdAt: clock.now().subtract(const Duration(hours: 3)),
            ),
          );

      await db.into(db.invoiceItems).insert(
            InvoiceItemsCompanion.insert(
              invoiceId: invReturnId,
              productId: prodId,
              productName: 'جبنة بيضاء 500 جم',
              unitName: 'قطعة',
              qtyMilli: 2000,
              baseQtyMilli: 2000,
              unitPrice: 2000,
              unitCost: 1500,
              lineTotal: 4000,
            ),
          );

      // 3. Cash Movements (Deposit 1500.00, Expense 60.00, Withdrawal 50.00)
      await db.into(db.cashMovements).insert(
            CashMovementsCompanion.insert(
              uuid: 'cm-dep',
              shiftId: shiftId,
              userId: cashierId,
              type: 'deposit',
              amount: 150000,
              reason: 'إيداع فكة',
              createdAt: clock.now().subtract(const Duration(hours: 5)),
            ),
          );

      await db.into(db.cashMovements).insert(
            CashMovementsCompanion.insert(
              uuid: 'cm-exp',
              shiftId: shiftId,
              userId: cashierId,
              type: 'expense',
              amount: 6000,
              reason: 'فواتير نظافة',
              createdAt: clock.now().subtract(const Duration(hours: 2)),
            ),
          );

      await db.into(db.cashMovements).insert(
            CashMovementsCompanion.insert(
              uuid: 'cm-wth',
              shiftId: shiftId,
              userId: cashierId,
              type: 'withdrawal',
              amount: 5000,
              reason: 'مسحوبات المالك',
              createdAt: clock.now().subtract(const Duration(hours: 1)),
            ),
          );

      // 4. Customer Ledger Debt Collection (40.00 EGP cash payment)
      await db.into(db.customerLedger).insert(
            CustomerLedgerCompanion.insert(
              customerId: customerId,
              type: 'payment',
              amount: -4000,
              shiftId: drift.Value(shiftId),
              paymentMethod: const drift.Value('cash'),
              userId: cashierId,
              createdAt: clock.now().subtract(const Duration(minutes: 30)),
            ),
          );

      // Query Shift Z-Report Data
      final data = await reportRepo.getShiftReportData(shiftId);

      expect(data, isNotNull);
      expect(data.shiftId, shiftId);
      expect(data.openingCash.piasters, 20000);
      expect(data.salesCount, 1);
      expect(data.grossSales.piasters, 23550);
      expect(data.cashCollectedOnSales.piasters, 23550);
      expect(data.creditSold.piasters, 0);

      expect(data.returnsCount, 1);
      expect(data.returnTotal.piasters, 4000);
      expect(data.cashRefundedOnReturns.piasters, 4000);

      expect(data.totalDeposits.piasters, 150000);
      expect(data.totalExpenses.piasters, 6000);
      expect(data.totalWithdrawals.piasters, 5000);

      expect(data.totalDebtCollected.piasters, 4000);
      expect(data.debtPayments.length, 1);
      expect(data.debtPayments.first.customerName, 'عميل آجل ممتاز');

      expect(data.expectedCash.piasters, 182550);
      expect(data.countedCash?.piasters, 182000);
      expect(data.difference?.piasters, -550);

      expect(data.topProducts.length, 1);
      expect(data.topProducts.first.productName, 'جبنة بيضاء 500 جم');
    });

    test('Day Report aggregates shifts and overall metrics per §12', () async {
      // Insert another shift for today
      await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'shift-day-test',
              deviceId: 'dev-1',
              openedBy: cashierId,
              openedAt: clock.now().subtract(const Duration(hours: 1)),
              status: 'open',
              openingCash: 10000,
            ),
          );

      final dayReport = await reportService.getDayReportData(
        periodType: ReportPeriodType.today,
        userRole: UserRole.owner,
      );

      expect(dayReport.shifts.isNotEmpty, isTrue);
      expect(dayReport.metrics, isNotNull);
      expect(dayReport.period.type, ReportPeriodType.today);
    });
  });

  group('ReportPdfBuilder (Thermal 80mm & A4)', () {
    late ReportPdfBuilder builder;
    final businessInfo = const ReceiptBusinessInfo(
      name: 'سوبرماركت البركة',
      address: 'القاهرة، مصر',
      phone: '01001234567',
    );

    setUp(() {
      builder = ReportPdfBuilder(
        font: cairoFont,
        fontBold: cairoFont,
      );
    });

    test('buildShiftZReportPdf generates valid PDF bytes for 80mm and A4', () async {
      final sampleData = ZReportData(
        shiftId: 42,
        deviceId: 'dev-1',
        openerName: 'أحمد كاشير',
        openedAt: DateTime(2026, 10, 24, 8, 0),
        closedAt: DateTime(2026, 10, 24, 16, 0),
        status: 'closed',
        openingCash: const Money(20000),
        salesCount: 15,
        grossSales: const Money(150000),
        cashCollectedOnSales: const Money(120000),
        creditSold: const Money(30000),
        partialSalesCount: 0,
        returnsCount: 2,
        returnTotal: const Money(10000),
        cashRefundedOnReturns: const Money(10000),
        voidsCount: 1,
        voidsTotal: const Money(5000),
        expenses: [
          CashMovementItem(
            amount: const Money(6000),
            reason: 'نظافة ومستلزمات',
            createdAt: DateTime(2026, 10, 24, 10, 0),
          ),
        ],
        withdrawals: [
          CashMovementItem(
            amount: const Money(5000),
            reason: 'مسحوبات مالك',
            createdAt: DateTime(2026, 10, 24, 11, 0),
          ),
        ],
        deposits: [
          CashMovementItem(
            amount: const Money(150000),
            reason: 'إيداع عهدة',
            createdAt: DateTime(2026, 10, 24, 8, 30),
          ),
        ],
        debtPayments: [
          DebtPaymentItem(
            amount: const Money(4000),
            customerName: 'عميل تجريبي',
            createdAt: DateTime(2026, 10, 24, 12, 0),
          ),
        ],
        expectedCash: const Money(343000),
        countedCash: const Money(342500),
        difference: const Money(-500),
        note: 'عجز بسيط 5 جنيه',
        topProducts: [
          const TopProductMetric(
            productId: 1,
            productName: 'منتج ممتاز',
            unitName: 'قطعة',
            soldQtyMilli: 25000,
            revenue: Money(50000),
          ),
        ],
      );

      // Thermal 80mm
      final thermalBytes = await builder.buildShiftZReportPdf(
        data: sampleData,
        businessInfo: businessInfo,
        layout: ReportPdfLayout.thermal80mm,
      );

      expect(thermalBytes, isNotEmpty);
      expect(thermalBytes.length, greaterThan(1000));
      // Standard PDF magic header %PDF-
      expect(
        thermalBytes.sublist(0, 5),
        equals([0x25, 0x50, 0x44, 0x46, 0x2D]),
      );

      // A4
      final a4Bytes = await builder.buildShiftZReportPdf(
        data: sampleData,
        businessInfo: businessInfo,
        layout: ReportPdfLayout.a4,
      );

      expect(a4Bytes, isNotEmpty);
      expect(a4Bytes.length, greaterThan(1000));
      expect(
        a4Bytes.sublist(0, 5),
        equals([0x25, 0x50, 0x44, 0x46, 0x2D]),
      );
    });

    test('buildDayReportPdf generates valid PDF bytes for 80mm and A4', () async {
      final period = BusinessPeriod(
        start: DateTime(2026, 10, 24, 0, 0),
        end: DateTime(2026, 10, 24, 23, 59, 59),
        type: ReportPeriodType.today,
        label: 'اليوم',
      );

      final sampleDayData = DayReportData(
        period: period,
        metrics: DashboardMetrics(
          period: period,
          grossSales: const Money(450000),
          returnTotal: const Money(20000),
          netSales: const Money(430000),
          invoicesCount: 40,
          averageInvoice: const Money(10750),
          cashCollectedOnSales: const Money(350000),
          creditSold: const Money(80000),
          debtCollected: const Money(0),
          expenses: const Money(15000),
          withdrawals: const Money(0),
          deposits: const Money(0),
          cogs: const Money(300000),
          grossProfit: const Money(130000),
          estimatedNetProfit: const Money(115000),
          lowStockCount: 0,
          negativeStockCount: 0,
          totalProductsCount: 10,
          stockValuationCost: const Money(5000000),
          totalReceivables: const Money(0),
        ),
        shifts: [
          ShiftReportItem(
            shiftId: 1,
            openerName: 'أحمد كاشير',
            openedAt: DateTime(2026, 10, 24, 8, 0),
            closedAt: DateTime(2026, 10, 24, 16, 0),
            salesTotal: const Money(200000),
            expectedCash: const Money(200000),
            status: 'closed',
            difference: const Money(0),
          ),
        ],
        topProducts: [
          const TopProductMetric(
            productId: 1,
            productName: 'جبنة بيضاء',
            unitName: 'علبة',
            soldQtyMilli: 50000,
            revenue: Money(125000),
          ),
        ],
        expenses: [
          CashMovementItem(
            amount: const Money(15000),
            reason: 'إيجار ونظافة',
            createdAt: DateTime(2026, 10, 24, 14, 0),
          ),
        ],
      );

      final thermalBytes = await builder.buildDayReportPdf(
        data: sampleDayData,
        businessInfo: businessInfo,
        layout: ReportPdfLayout.thermal80mm,
      );

      expect(thermalBytes, isNotEmpty);
      expect(thermalBytes.length, greaterThan(1000));
      expect(
        thermalBytes.sublist(0, 5),
        equals([0x25, 0x50, 0x44, 0x46, 0x2D]),
      );

      final a4Bytes = await builder.buildDayReportPdf(
        data: sampleDayData,
        businessInfo: businessInfo,
        layout: ReportPdfLayout.a4,
      );

      expect(a4Bytes, isNotEmpty);
      expect(a4Bytes.length, greaterThan(1000));
      expect(
        a4Bytes.sublist(0, 5),
        equals([0x25, 0x50, 0x44, 0x46, 0x2D]),
      );
    });
  });

  group('ZReportSheet Widget', () {
    testWidgets('renders reconciliation info and print/share buttons', (tester) async {
      final sampleShift = Shift(
        id: 7,
        uuid: 'shift-widget-test',
        deviceId: 'dev-1',
        openedBy: 1,
        openedAt: DateTime(2026, 10, 24, 8, 0),
        closedBy: 1,
        closedAt: DateTime(2026, 10, 24, 16, 0),
        openingCash: 20000,
        expectedCash: 35000,
        countedCash: 35000,
        difference: 0,
        status: 'closed',
        note: 'تم إغلاق الوردية بدون أي عجز',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            clockProvider.overrideWithValue(clock),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ZReportSheet(shift: sampleShift),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('تقرير الوردية (Z-Report)'), findsOneWidget);
      expect(find.text('الدرج متطابق تماماً'), findsOneWidget);
      expect(find.text('مشاركة PDF'), findsOneWidget);
      expect(find.text('طباعة التقرير'), findsOneWidget);
      expect(find.text('ملاحظات الإغلاق: تم إغلاق الوردية بدون أي عجز'), findsOneWidget);
    });
  });
}
