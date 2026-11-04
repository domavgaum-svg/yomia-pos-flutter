import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/reports/data/report_repository.dart';
import 'package:kashir_pos/features/reports/domain/models/report_models.dart';
import 'package:kashir_pos/features/reports/domain/services/report_period_helper.dart';
import 'package:kashir_pos/features/reports/domain/services/report_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late ReportRepository reportRepo;
  late ReportService reportService;

  late int ownerId;
  late int cashierId;
  late int shiftId;
  late int unitId;
  late int prodAId;
  late int prodBId;
  late int prodCId;
  late int customerId;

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
    ownerId = await db.into(db.users).insert(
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

    // Shift
    shiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-1',
            deviceId: 'dev-1',
            openedBy: cashierId,
            openedAt: clock.now(),
            openingCash: 50000,
            status: 'open',
          ),
        );

    // Unit
    final units = await db.select(db.units).get();
    unitId = units.first.id;

    // Customer
    customerId = await db.into(db.customers).insert(
          CustomersCompanion.insert(
            uuid: 'cust-1',
            name: 'عميل آجل',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Products: A (sell: 100, cost: 60), B (sell: 250, cost: 150), C (sell: 80, cost: 50)
    prodAId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'p-a',
            name: 'منتج أ',
            nameSearch: 'منتج أ',
            unitId: unitId,
            sellPrice: 10000,
            costPrice: const drift.Value(6000),
            trackStock: const drift.Value(true),
            minStockMilli: const drift.Value(5000),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    prodBId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'p-b',
            name: 'منتج ب',
            nameSearch: 'منتج ب',
            unitId: unitId,
            sellPrice: 25000,
            costPrice: const drift.Value(15000),
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    prodCId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'p-c',
            name: 'منتج ج',
            nameSearch: 'منتج ج',
            unitId: unitId,
            sellPrice: 8000,
            costPrice: const drift.Value(5000),
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Stock opening movements
    for (final pid in [prodAId, prodBId, prodCId]) {
      await db.into(db.stockMovements).insert(
            StockMovementsCompanion.insert(
              uuid: 'sm-init-$pid',
              productId: pid,
              qtyMilli: 20000, // 20 units
              type: 'opening',
              userId: ownerId,
              createdAt: clock.now(),
            ),
          );
    }
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedF6Invoices() async {
    final now = clock.now();

    // inv1: total 100.00 cash (cost 60.00)
    final inv1Id = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-1',
            number: 'INV-001',
            type: 'sale',
            shiftId: shiftId,
            userId: cashierId,
            subtotal: 10000,
            total: 10000,
            paidAmount: 10000,
            creditAmount: 0,
            status: const drift.Value('completed'),
            createdAt: now,
          ),
        );
    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: inv1Id,
            productId: prodAId,
            productName: 'منتج أ',
            unitName: 'قطعة',
            qtyMilli: 1000,
            baseQtyMilli: 1000,
            unitPrice: 10000,
            unitCost: 6000,
            lineTotal: 10000,
          ),
        );

    // inv2: total 250.00 credit (cost 150.00)
    final inv2Id = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-2',
            number: 'INV-002',
            type: 'sale',
            shiftId: shiftId,
            userId: cashierId,
            customerId: drift.Value(customerId),
            subtotal: 25000,
            total: 25000,
            paidAmount: 0,
            creditAmount: 25000,
            status: const drift.Value('completed'),
            createdAt: now.add(const Duration(hours: 1)),
          ),
        );
    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: inv2Id,
            productId: prodBId,
            productName: 'منتج ب',
            unitName: 'قطعة',
            qtyMilli: 1000,
            baseQtyMilli: 1000,
            unitPrice: 25000,
            unitCost: 15000,
            lineTotal: 25000,
          ),
        );

    // inv3: total 80.00 cash (cost 50.00)
    final inv3Id = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-3',
            number: 'INV-003',
            type: 'sale',
            shiftId: shiftId,
            userId: cashierId,
            subtotal: 8000,
            total: 8000,
            paidAmount: 8000,
            creditAmount: 0,
            status: const drift.Value('completed'),
            createdAt: now.add(const Duration(hours: 2)),
          ),
        );
    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: inv3Id,
            productId: prodCId,
            productName: 'منتج ج',
            unitName: 'قطعة',
            qtyMilli: 1000,
            baseQtyMilli: 1000,
            unitPrice: 8000,
            unitCost: 5000,
            lineTotal: 8000,
          ),
        );

    // return: total 30.00 cash (cost 18.00)
    final retId = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'ret-1',
            number: 'R-001',
            type: 'return',
            originalInvoiceId: drift.Value(inv1Id),
            shiftId: shiftId,
            userId: cashierId,
            subtotal: 3000,
            total: 3000,
            paidAmount: 3000,
            creditAmount: 0,
            status: const drift.Value('completed'),
            createdAt: now.add(const Duration(hours: 3)),
          ),
        );
    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: retId,
            productId: prodAId,
            productName: 'منتج أ',
            unitName: 'قطعة',
            qtyMilli: 300,
            baseQtyMilli: 300,
            unitPrice: 10000,
            unitCost: 6000,
            lineTotal: 3000,
          ),
        );

    // voided sale: 500.00 (must be excluded!)
    final voidId = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'void-1',
            number: 'INV-VOID',
            type: 'sale',
            shiftId: shiftId,
            userId: cashierId,
            subtotal: 50000,
            total: 50000,
            paidAmount: 50000,
            creditAmount: 0,
            status: const drift.Value('voided'),
            createdAt: now.add(const Duration(hours: 4)),
          ),
        );
    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: voidId,
            productId: prodBId,
            productName: 'منتج ب',
            unitName: 'قطعة',
            qtyMilli: 2000,
            baseQtyMilli: 2000,
            unitPrice: 25000,
            unitCost: 15000,
            lineTotal: 50000,
          ),
        );

    // Cash movement: expense 20.00
    await db.into(db.cashMovements).insert(
          CashMovementsCompanion.insert(
            uuid: 'cm-exp',
            shiftId: shiftId,
            userId: cashierId,
            type: 'expense',
            amount: 2000,
            reason: 'فاتورة كهرباء',
            createdAt: now.add(const Duration(hours: 1)),
          ),
        );

    // Customer ledger: credit charge 250.00 (from inv2)
    await db.into(db.customerLedger).insert(
          CustomerLedgerCompanion.insert(
            customerId: customerId,
            shiftId: drift.Value(shiftId),
            userId: cashierId,
            type: 'invoice',
            amount: 25000,
            createdAt: now.add(const Duration(hours: 1)),
          ),
        );

    // Customer ledger: payment 50.00 debt collected
    await db.into(db.customerLedger).insert(
          CustomerLedgerCompanion.insert(
            customerId: customerId,
            shiftId: drift.Value(shiftId),
            userId: cashierId,
            type: 'payment',
            amount: -5000, // payment is negative
            createdAt: now.add(const Duration(hours: 2)),
          ),
        );
  }

  group('ReportPeriodHelper & Business Day Rules', () {
    test('Default start hour (00:00) computes standard calendar boundaries', () {
      const helper = ReportPeriodHelper(businessDayStartHour: 0);
      final ref = DateTime(2026, 10, 24, 15, 30, 0);

      final today = helper.resolvePeriod(ReportPeriodType.today, now: ref);
      expect(today.start.toLocal(), DateTime(2026, 10, 24, 0, 0, 0));
      expect(today.end.toLocal(), DateTime(2026, 10, 25, 0, 0, 0));

      final yesterday = helper.resolvePeriod(ReportPeriodType.yesterday, now: ref);
      expect(yesterday.start.toLocal(), DateTime(2026, 10, 23, 0, 0, 0));
      expect(yesterday.end.toLocal(), DateTime(2026, 10, 24, 0, 0, 0));
    });

    test('Non-zero businessDayStartHour (04:00 AM) shifts night hours to previous business day', () {
      const helper = ReportPeriodHelper(businessDayStartHour: 4);

      // Case 1: 02:00 AM on 10/24 is part of 10/23's business day
      final nightTime = DateTime(2026, 10, 24, 2, 0, 0);
      final periodForNight = helper.resolvePeriod(ReportPeriodType.today, now: nightTime);
      expect(periodForNight.start.toLocal(), DateTime(2026, 10, 23, 4, 0, 0));
      expect(periodForNight.end.toLocal(), DateTime(2026, 10, 24, 4, 0, 0));

      // Case 2: 05:00 AM on 10/24 is part of 10/24's business day
      final morningTime = DateTime(2026, 10, 24, 5, 0, 0);
      final periodForMorning = helper.resolvePeriod(ReportPeriodType.today, now: morningTime);
      expect(periodForMorning.start.toLocal(), DateTime(2026, 10, 24, 4, 0, 0));
      expect(periodForMorning.end.toLocal(), DateTime(2026, 10, 25, 4, 0, 0));
    });

    test('thisWeek starts on Saturday in Egypt', () {
      const helper = ReportPeriodHelper(businessDayStartHour: 0);
      // 2026-10-24 is Saturday (weekday = 6)
      final ref = DateTime(2026, 10, 24, 12, 0, 0);
      final week = helper.resolvePeriod(ReportPeriodType.thisWeek, now: ref);

      expect(week.start.toLocal().weekday, DateTime.saturday);
      expect(week.end.toLocal().difference(week.start.toLocal()).inDays, 7);
    });
  });

  group('F6 Numeric Fixtures — Dashboard Day Verification', () {
    test('Matches F6 specification exactly', () async {
      await seedF6Invoices();

      // Query dashboard metrics for today
      final metrics = await reportService.getDashboardMetrics(
        periodType: ReportPeriodType.today,
        userRole: UserRole.owner,
      );

      // Verify F6 Invariants:
      // 1. Gross sales = 100.00 + 250.00 + 80.00 = 430.00 (43000 piasters)
      expect(metrics.grossSales.piasters, 43000);

      // 2. Returns total = 30.00 (3000 piasters)
      expect(metrics.returnTotal.piasters, 3000);

      // 3. Net sales = 430.00 - 30.00 = 400.00 (40000 piasters)
      expect(metrics.netSales.piasters, 40000);

      // 4. Invoices count = 3 sales (returns and voided excluded from sales count)
      expect(metrics.invoicesCount, 3);

      // 5. Average invoice = 430.00 / 3 = 143.33 (14333 piasters)
      expect(metrics.averageInvoice.piasters, 14333);

      // 6. Cash collected on sales = (100.00 + 80.00) - 30.00 (refund) = 150.00 (15000 piasters)
      expect(metrics.cashCollectedOnSales.piasters, 15000);

      // 7. Credit sold = 250.00 (25000 piasters)
      expect(metrics.creditSold.piasters, 25000);

      // 8. Debt collected from customers = 50.00 (5000 piasters)
      expect(metrics.debtCollected.piasters, 5000);

      // 9. Expenses = 20.00 (2000 piasters)
      expect(metrics.expenses.piasters, 2000);

      // 10. Cost of goods sold:
      // Sales COGS:
      // - inv1: 1.000 * 60.00 = 60.00
      // - inv2: 1.000 * 150.00 = 150.00
      // - inv3: 1.000 * 50.00 = 50.00
      // Sum sales cogs = 260.00
      // Return COGS:
      // - ret1: 0.300 * 60.00 = 18.00
      // Net COGS = 260.00 - 18.00 = 242.00 (24200 piasters)
      expect(metrics.cogs.piasters, 24200);

      // 11. Gross profit = Net sales (400.00) - COGS (242.00) = 158.00 (15800 piasters)
      expect(metrics.grossProfit.piasters, 15800);

      // 12. Estimated net profit = Gross profit (158.00) - Expenses (20.00) = 138.00 (13800 piasters)
      expect(metrics.estimatedNetProfit.piasters, 13800);

      // 13. Customer receivables: 250.00 - 50.00 = 200.00 (20000 piasters)
      expect(metrics.totalReceivables.piasters, 20000);

      // 14. Voided 500.00 invoice was completely excluded from all figures!
      expect(metrics.grossSales.piasters < 90000, isTrue);
    });

    test('Empty period produces zeros without exceptions or NaN', () async {
      // Custom period in 2020 where nothing exists
      final emptyMetrics = await reportService.getDashboardMetrics(
        periodType: ReportPeriodType.custom,
        customStart: DateTime(2020, 1, 1),
        customEnd: DateTime(2020, 1, 2),
      );

      expect(emptyMetrics.grossSales.piasters, 0);
      expect(emptyMetrics.returnTotal.piasters, 0);
      expect(emptyMetrics.netSales.piasters, 0);
      expect(emptyMetrics.invoicesCount, 0);
      expect(emptyMetrics.averageInvoice.piasters, 0);
      expect(emptyMetrics.cogs.piasters, 0);
      expect(emptyMetrics.grossProfit.piasters, 0);
      expect(emptyMetrics.estimatedNetProfit.piasters, 0);
    });

    test('Cashier role without permission has COGS and profits redacted to 0', () async {
      await seedF6Invoices();

      final metrics = await reportService.getDashboardMetrics(
        periodType: ReportPeriodType.today,
        userRole: UserRole.cashier,
      );

      // Sales metrics remain visible
      expect(metrics.grossSales.piasters, 43000);
      expect(metrics.netSales.piasters, 40000);

      // Sensitive financial metrics are safely redacted to zero
      expect(metrics.cogs.piasters, 0);
      expect(metrics.grossProfit.piasters, 0);
      expect(metrics.estimatedNetProfit.piasters, 0);
      expect(metrics.stockValuationCost.piasters, 0);
    });
  });

  group('Series & Top Products Aggregations', () {
    test('Hourly sales buckets sum to gross sales minus returns', () async {
      await seedF6Invoices();

      final series = await reportService.getHourlySalesSeries(
        periodType: ReportPeriodType.today,
      );

      expect(series.length, 24);
      final sumSeries = series.fold<int>(0, (sum, p) => sum + p.salesAmount.piasters);
      // Should equal net sales
      final metrics = await reportService.getDashboardMetrics(
        periodType: ReportPeriodType.today,
      );
      expect(sumSeries, metrics.netSales.piasters);
    });

    test('Top products list is ranked by revenue', () async {
      await seedF6Invoices();

      final top = await reportService.getTopProducts(
        periodType: ReportPeriodType.today,
        limit: 5,
      );

      expect(top.isNotEmpty, isTrue);
      // Highest revenue item first
      expect(top.first.productName, 'منتج ب'); // 250.00 EGP
      expect(top.first.revenue.piasters, 25000);
    });

    test('getExceptionsReport captures voided, returned, discounted invoices and shift cash discrepancies', () async {
      await seedF6Invoices();

      // 1. Add a voided invoice
      final voidedInvId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-voided-1',
              number: 'INV-VOID-001',
              type: 'sale',
              shiftId: shiftId,
              userId: cashierId,
              status: const drift.Value('voided'),
              subtotal: 10000,
              total: 10000,
              paidAmount: 10000,
              creditAmount: 0,
              createdAt: clock.now(),
              voidedAt: drift.Value(clock.now()),
              voidedBy: drift.Value(ownerId),
              voidReason: const drift.Value('خطأ في إدخال الصنف بالخطأ'),
            ),
          );

      // 2. Add a return invoice
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-ret-1',
              number: 'RET-001',
              type: 'return',
              originalInvoiceId: drift.Value(voidedInvId),
              shiftId: shiftId,
              userId: cashierId,
              subtotal: 3000,
              total: 3000,
              paidAmount: 3000,
              creditAmount: 0,
              createdAt: clock.now(),
              note: const drift.Value('علبة معيبة'),
            ),
          );

      // 3. Add a discounted invoice
      await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-disc-1',
              number: 'INV-DISC-001',
              type: 'sale',
              shiftId: shiftId,
              userId: cashierId,
              subtotal: 5000,
              discountAmount: const drift.Value(1000),
              total: 4000,
              paidAmount: 4000,
              creditAmount: 0,
              createdAt: clock.now(),
            ),
          );

      // 4. Add a closed shift with discrepancy
      await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'shift-diff-1',
              deviceId: 'dev-1',
              openedBy: cashierId,
              closedBy: drift.Value(ownerId),
              openedAt: clock.now().subtract(const Duration(hours: 8)),
              closedAt: drift.Value(clock.now().subtract(const Duration(hours: 1))),
              openingCash: 50000,
              expectedCash: const drift.Value(85000),
              countedCash: const drift.Value(80000),
              difference: const drift.Value(-5000),
              status: 'closed',
            ),
          );

      final report = await reportRepo.getExceptionsReport();

      expect(report.voidedInvoices.length, 2);
      expect(report.voidedInvoices.any((v) => v.number == 'INV-VOID-001'), isTrue);
      final testVoided = report.voidedInvoices.firstWhere((v) => v.number == 'INV-VOID-001');
      expect(testVoided.voidReason, 'خطأ في إدخال الصنف بالخطأ');
      expect(testVoided.voidedByName, 'أحمد المالك');

      expect(report.returnedInvoices.length, 2);
      expect(report.returnedInvoices.any((r) => r.number == 'RET-001'), isTrue);
      expect(report.returnedInvoices.firstWhere((r) => r.number == 'RET-001').originalNumber, 'INV-VOID-001');
      expect(report.returnedInvoices.firstWhere((r) => r.number == 'RET-001').totalRefund.piasters, 3000);

      expect(report.discountedInvoices.length, 1);
      expect(report.discountedInvoices.first.number, 'INV-DISC-001');
      expect(report.discountedInvoices.first.discountAmount.piasters, 1000);
      expect(report.discountedInvoices.first.discountPercent, 20.0);

      expect(report.shiftsWithDifference.length, 1);
      expect(report.shiftsWithDifference.first.difference.piasters, -5000);
      expect(report.shiftsWithDifference.first.isShortage, isTrue);
      expect(report.totalExceptionsCount, 6);
    });
  });
}
