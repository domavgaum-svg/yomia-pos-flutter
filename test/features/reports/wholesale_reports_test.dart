import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/reports/data/report_repository.dart';
import 'package:kashir_pos/features/reports/domain/models/report_models.dart';
import 'package:kashir_pos/features/reports/domain/services/report_service.dart';
import 'package:kashir_pos/features/reports/domain/services/wholesale_report_export_builder.dart';
import 'package:kashir_pos/features/reports/presentation/wholesale_reports_screen.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

class _FakeCurrentUserNotifier extends CurrentUserNotifier {
  _FakeCurrentUserNotifier(this._user);
  final User? _user;

  @override
  User? build() => _user;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late ReportRepository reportRepo;
  late ReportService reportService;

  late int ownerId;
  late int shiftId;
  late int unitId;
  late int catId;
  late int prodAId;
  late int prodBId;
  late int customerAId;
  late int customerBId;
  late int supplierId;

  final testDate = DateTime.utc(2026, 11, 4, 12, 0, 0);

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(testDate);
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

    // Unit from default seeds
    final units = await db.select(db.units).get();
    unitId = units.first.id;

    // Category
    catId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            uuid: 'cat-1',
            name: 'زيوت ومواد غذائية',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Products
    prodAId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-a',
            name: 'زيت ذرة كريستال 1 لتر',
            nameSearch: 'زيت ذرة كريستال 1 لتر',
            unitId: unitId,
            categoryId: drift.Value(catId),
            costPrice: const drift.Value(5000), // 50.00 EGP
            sellPrice: 7000, // 70.00 EGP
            wholesalePrice: const drift.Value(6500), // 65.00 EGP
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    prodBId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-b',
            name: 'أرز الضحى 1 كجم',
            nameSearch: 'أرز الضحى 1 كجم',
            unitId: unitId,
            categoryId: drift.Value(catId),
            costPrice: const drift.Value(2500), // 25.00 EGP
            sellPrice: 3500, // 35.00 EGP
            wholesalePrice: const drift.Value(3000), // 30.00 EGP
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Initial stock
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: 'sm-init-1',
            productId: prodAId,
            type: 'opening',
            qtyMilli: 100000, // 100 items
            unitCost: const drift.Value(5000),
            userId: ownerId,
            createdAt: clock.now(),
          ),
        );

    // Customers
    customerAId = await db.into(db.customers).insert(
          CustomersCompanion.insert(
            uuid: 'cust-a',
            name: 'سوبرماركت الأمانة',
            phone: const drift.Value('01011112222'),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    customerBId = await db.into(db.customers).insert(
          CustomersCompanion.insert(
            uuid: 'cust-b',
            name: 'بقالة البركة',
            phone: const drift.Value('01122223333'),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Supplier
    supplierId = await db.into(db.suppliers).insert(
          SuppliersCompanion.insert(
            uuid: 'supp-1',
            name: 'شركة النيل للزيوت',
            phone: const drift.Value('01200001111'),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Shift
    shiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-1',
            deviceId: 'dev-1',
            openedBy: ownerId,
            openedAt: clock.now(),
            openingCash: 10000,
            status: 'open',
          ),
        );

    // Setup transactions for reporting:
    // 1. Invoice 1 (Sale to Customer A): 10 x Prod A @ 65.00 EGP = 650.00 EGP. Paid 200.00, Credit 450.00.
    final inv1Id = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-1',
            number: 'INV-000001',
            type: 'sale',
            shiftId: shiftId,
            userId: ownerId,
            customerId: drift.Value(customerAId),
            status: const drift.Value('completed'),
            subtotal: 65000,
            total: 65000,
            paidAmount: 20000,
            creditAmount: 45000,
            createdAt: clock.now(),
          ),
        );

    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: inv1Id,
            productId: prodAId,
            productName: 'زيت ذرة كريستال 1 لتر',
            unitName: 'قطعة',
            qtyMilli: 10000, // 10 units
            baseQtyMilli: 10000,
            unitPrice: 6500,
            unitCost: 5000, // COGS = 10 * 50 = 500.00 EGP
            lineTotal: 65000,
          ),
        );

    // Ledger for Customer A (Credit purchase)
    await db.into(db.customerLedger).insert(
          CustomerLedgerCompanion.insert(
            customerId: customerAId,
            type: 'invoice',
            amount: 45000,
            userId: ownerId,
            createdAt: clock.now(),
          ),
        );

    // 2. Invoice 2 (Sale to Customer B): 5 x Prod B @ 30.00 EGP = 150.00 EGP. All Credit.
    final inv2Id = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-2',
            number: 'INV-000002',
            type: 'sale',
            shiftId: shiftId,
            userId: ownerId,
            customerId: drift.Value(customerBId),
            status: const drift.Value('completed'),
            subtotal: 15000,
            total: 15000,
            paidAmount: 0,
            creditAmount: 15000,
            createdAt: clock.now(),
          ),
        );

    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: inv2Id,
            productId: prodBId,
            productName: 'أرز الضحى 1 كجم',
            unitName: 'قطعة',
            qtyMilli: 5000,
            baseQtyMilli: 5000,
            unitPrice: 3000,
            unitCost: 2500, // COGS = 5 * 25 = 125.00 EGP
            lineTotal: 15000,
          ),
        );

    await db.into(db.customerLedger).insert(
          CustomerLedgerCompanion.insert(
            customerId: customerBId,
            type: 'invoice',
            amount: 15000,
            userId: ownerId,
            createdAt: clock.now(),
          ),
        );

    // 3. Invoice 3 (Return from Customer A): 1 x Prod A returned @ 65.00 EGP. Refunded to credit (ledger -6500).
    final returnInvId = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-ret-1',
            number: 'R-000001',
            type: 'return',
            originalInvoiceId: drift.Value(inv1Id),
            shiftId: shiftId,
            userId: ownerId,
            customerId: drift.Value(customerAId),
            status: const drift.Value('completed'),
            subtotal: 6500,
            total: 6500,
            paidAmount: 0,
            creditAmount: 6500,
            createdAt: clock.now(),
          ),
        );

    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: returnInvId,
            productId: prodAId,
            productName: 'زيت ذرة كريستال 1 لتر',
            unitName: 'قطعة',
            qtyMilli: 1000,
            baseQtyMilli: 1000,
            unitPrice: 6500,
            unitCost: 5000,
            lineTotal: 6500,
          ),
        );

    await db.into(db.customerLedger).insert(
          CustomerLedgerCompanion.insert(
            customerId: customerAId,
            type: 'return',
            amount: -6500,
            userId: ownerId,
            createdAt: clock.now(),
          ),
        );

    // 4. Voided Invoice (should NOT appear in reports)
    final voidedInvId = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-voided',
            number: 'INV-000003',
            type: 'sale',
            shiftId: shiftId,
            userId: ownerId,
            customerId: drift.Value(customerAId),
            status: const drift.Value('voided'),
            subtotal: 50000,
            total: 50000,
            paidAmount: 50000,
            creditAmount: 0,
            createdAt: clock.now(),
          ),
        );

    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: voidedInvId,
            productId: prodAId,
            productName: 'زيت ذرة كريستال 1 لتر',
            unitName: 'قطعة',
            qtyMilli: 10000,
            baseQtyMilli: 10000,
            unitPrice: 5000,
            unitCost: 4000,
            lineTotal: 50000,
          ),
        );

    // 5. Stock Receipt from Supplier
    final receiptId = await db.into(db.stockReceipts).insert(
          StockReceiptsCompanion.insert(
            uuid: 'rc-1',
            number: 'RC-000001',
            supplierId: drift.Value(supplierId),
            userId: ownerId,
            totalCost: 120000, // 1,200.00 EGP
            note: const drift.Value('توريد زيت ذرة جديد'),
            createdAt: clock.now(),
          ),
        );

    await db.into(db.stockReceiptItems).insert(
          StockReceiptItemsCompanion.insert(
            receiptId: receiptId,
            productId: prodAId,
            qtyMilli: 25000,
            baseQtyMilli: 25000,
            unitCost: 4800,
            lineTotal: 120000,
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('Wholesale Reports - Data Repository Tests', () {
    test('getSalesByCustomer excludes voided and aggregates sales, returns, and live ledger balance', () async {
      final period = reportService.resolvePeriod(ReportPeriodType.today);
      final customerSales = await reportRepo.getSalesByCustomer(period);

      expect(customerSales.length, equals(2));

      // Customer A: Gross = 650.00, Return = 65.00, Net = 585.00, Cash = 200.00, Credit = 450 - 65 = 385.00 EGP
      // Ledger balance = 450.00 - 65.00 = 385.00 EGP (38500 piasters)
      final custA = customerSales.firstWhere((c) => c.customerId == customerAId);
      expect(custA.customerName, equals('سوبرماركت الأمانة'));
      expect(custA.invoicesCount, equals(1));
      expect(custA.grossSales, equals(const Money(65000)));
      expect(custA.returnTotal, equals(const Money(6500)));
      expect(custA.netSales, equals(const Money(58500)));
      expect(custA.cashCollected, equals(const Money(20000)));
      expect(custA.creditSold, equals(const Money(38500)));
      expect(custA.currentBalance, equals(const Money(38500)));

      // Customer B: Gross = 150.00, Return = 0, Net = 150.00, Credit = 150.00
      final custB = customerSales.firstWhere((c) => c.customerId == customerBId);
      expect(custB.customerName, equals('بقالة البركة'));
      expect(custB.grossSales, equals(const Money(15000)));
      expect(custB.netSales, equals(const Money(15000)));
      expect(custB.creditSold, equals(const Money(15000)));
      expect(custB.currentBalance, equals(const Money(15000)));
    });

    test('getSalesByProduct aggregates quantity, revenue, COGS, profit, and margin', () async {
      final period = reportService.resolvePeriod(ReportPeriodType.today);
      final productSales = await reportRepo.getSalesByProduct(period);

      expect(productSales.length, equals(2));

      // Prod A: Sold = 10, Returned = 1 -> Net Qty = 9.
      // Revenue = 65000 - 6500 = 58500. COGS = (10 * 5000) - (1 * 5000) = 45000.
      // Profit = 58500 - 45000 = 13500 (135.00 EGP).
      // Margin = (13500 / 58500) * 100 = 23.076%
      final prodA = productSales.firstWhere((p) => p.productId == prodAId);
      expect(prodA.productName, equals('زيت ذرة كريستال 1 لتر'));
      expect(prodA.soldQty, equals(const Qty(9000)));
      expect(prodA.netRevenue, equals(const Money(58500)));
      expect(prodA.cogs, equals(const Money(45000)));
      expect(prodA.grossProfit, equals(const Money(13500)));
      expect(prodA.profitMarginPercent, closeTo(23.08, 0.1));

      // Prod B: Sold = 5. Revenue = 15000. COGS = 5 * 2500 = 12500. Profit = 2500.
      final prodB = productSales.firstWhere((p) => p.productId == prodBId);
      expect(prodB.soldQty, equals(const Qty(5000)));
      expect(prodB.netRevenue, equals(const Money(15000)));
      expect(prodB.cogs, equals(const Money(12500)));
      expect(prodB.grossProfit, equals(const Money(2500)));
      expect(prodB.profitMarginPercent, closeTo(16.67, 0.1));
    });

    test('getReceiptsSummaryBySupplier aggregates supplier receipts and total cost', () async {
      final period = reportService.resolvePeriod(ReportPeriodType.today);
      final supplierReceipts = await reportRepo.getReceiptsSummaryBySupplier(period);

      expect(supplierReceipts.length, equals(1));
      final s = supplierReceipts.first;
      expect(s.supplierId, equals(supplierId));
      expect(s.supplierName, equals('شركة النيل للزيوت'));
      expect(s.receiptsCount, equals(1));
      expect(s.totalCost, equals(const Money(120000)));
    });

    test('getWholesaleReportsData computes unified summary data correctly', () async {
      final period = reportService.resolvePeriod(ReportPeriodType.today);
      final data = await reportRepo.getWholesaleReportsData(period);

      // Total Net Sales = 58500 + 15000 = 73500 (735.00 EGP)
      // Total COGS = 45000 + 12500 = 57500 (575.00 EGP)
      // Total Gross Profit = 73500 - 57500 = 16000 (160.00 EGP)
      // Overall Margin % = (16000 / 73500) * 100 = 21.768%
      expect(data.totalNetSales, equals(const Money(73500)));
      expect(data.totalCogs, equals(const Money(57500)));
      expect(data.totalGrossProfit, equals(const Money(16000)));
      expect(data.overallMarginPercent, closeTo(21.77, 0.1));

      // Total Receivables = 38500 + 15000 = 53500 (535.00 EGP)
      expect(data.totalReceivables, equals(const Money(53500)));
    });
  });

  group('Wholesale Reports - Service & Permission Tests', () {
    test('Owner role gets full cost prices and gross profit figures', () async {
      final period = reportService.resolvePeriod(ReportPeriodType.today);
      final data = await reportService.getWholesaleReportsData(
        period: period,
        userRole: UserRole.owner,
      );

      expect(data.totalCogs.piasters, greaterThan(0));
      expect(data.totalGrossProfit.piasters, greaterThan(0));
      expect(data.productSales.first.cogs.piasters, greaterThan(0));
    });

    test('Cashier role gets sanitized cost prices and gross profit (redacted to 0)', () async {
      final period = reportService.resolvePeriod(ReportPeriodType.today);
      final data = await reportService.getWholesaleReportsData(
        period: period,
        userRole: UserRole.cashier,
      );

      expect(data.totalCogs, equals(const Money(0)));
      expect(data.totalGrossProfit, equals(const Money(0)));
      expect(data.totalStockValuation, equals(const Money(0)));
      for (final p in data.productSales) {
        expect(p.cogs, equals(const Money(0)));
        expect(p.grossProfit, equals(const Money(0)));
        expect(p.profitMarginPercent, equals(0.0));
      }
      // Sales revenue and receivables remain unredacted
      expect(data.totalNetSales, equals(const Money(73500)));
      expect(data.totalReceivables, equals(const Money(53500)));
    });
  });

  group('Wholesale Reports - CSV & PDF Export Builder Tests', () {
    test('CSV export has UTF-8 BOM, valid headers, and RFC-4180 escaping', () async {
      final period = reportService.resolvePeriod(ReportPeriodType.today);
      final data = await reportRepo.getWholesaleReportsData(period);

      const builder = WholesaleReportExportBuilder.csv();

      // 1. Customer CSV
      final customerCsv = builder.buildCustomerSalesCsv(data.customerSales);
      expect(customerCsv.startsWith('\uFEFF'), isTrue);
      expect(customerCsv.contains('سوبرماركت الأمانة'), isTrue);
      expect(customerCsv.contains('585.00'), isTrue);
      expect(customerCsv.contains('الإجمالي'), isTrue);

      // 2. Product CSV (with costs)
      final productCsv = builder.buildProductProfitCsv(data.productSales, includeCosts: true);
      expect(productCsv.startsWith('\uFEFF'), isTrue);
      expect(productCsv.contains('زيت ذرة كريستال 1 لتر'), isTrue);
      expect(productCsv.contains('تكلفة البضاعة'), isTrue);
      expect(productCsv.contains('مجمل الربح'), isTrue);

      // 3. Product CSV (without costs)
      final productCsvNoCost = builder.buildProductProfitCsv(data.productSales, includeCosts: false);
      expect(productCsvNoCost.contains('تكلفة البضاعة'), isFalse);

      // 4. Supplier CSV
      final supplierCsv = builder.buildSupplierReceiptsCsv(data.supplierReceipts);
      expect(supplierCsv.startsWith('\uFEFF'), isTrue);
      expect(supplierCsv.contains('شركة النيل للزيوت'), isTrue);
      expect(supplierCsv.contains('1200.00'), isTrue);

      // 5. Combined CSV
      final combinedCsv = builder.buildCombinedCsv(data, includeCosts: true);
      expect(combinedCsv.startsWith('\uFEFF'), isTrue);
      expect(combinedCsv.contains('تقرير مبيعات وأرباح الجملة'), isTrue);
      expect(combinedCsv.contains('مبيعات العملاء'), isTrue);
      expect(combinedCsv.contains('مبيعات وأرباح الأصناف'), isTrue);
      expect(combinedCsv.contains('ملخص توريدات الموردين'), isTrue);
    });

    test('buildPdf generates non-empty PDF bytes for wholesale reports', () async {
      final period = reportService.resolvePeriod(ReportPeriodType.today);
      final data = await reportRepo.getWholesaleReportsData(period);

      const builder = WholesaleReportExportBuilder();
      const businessInfo = ReceiptBusinessInfo(
        name: 'مؤسسة التجارة الحديثة',
        phone: '01000000000',
        address: 'القاهرة، مصر',
        brandFooter: 'برنامج يومية لإدارة نقاط البيع والتجارة',
      );

      final pdfBytes = await builder.buildPdf(
        data: data,
        businessInfo: businessInfo,
        includeCosts: true,
      );

      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(500));
    });
  });

  group('Wholesale Reports - Presentation Widget Tests', () {
    testWidgets('WholesaleReportsScreen renders tabs, KPIs, and toggles tabs cleanly', (tester) async {
      final testOwner = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            currentUserProvider.overrideWith(() => _FakeCurrentUserNotifier(testOwner)),
          ],
          child: const MaterialApp(
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: [Locale('ar')],
            locale: Locale('ar'),
            home: WholesaleReportsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify Screen Title
      expect(find.text('تقارير الجملة والأرباح'), findsOneWidget);

      // Verify Period Selector Chips
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('أمس'), findsOneWidget);
      expect(find.text('هذا الأسبوع'), findsOneWidget);
      expect(find.text('هذا الشهر'), findsOneWidget);

      // Verify Tab headers
      expect(find.text('العملاء'), findsOneWidget);
      expect(find.text('الأصناف والربحية'), findsOneWidget);
      expect(find.text('الموردين'), findsOneWidget);
      expect(find.text('رأس المال والديون'), findsOneWidget);

      // Verify Customer tab data
      expect(find.text('سوبرماركت الأمانة'), findsOneWidget);
      expect(find.text('بقالة البركة'), findsOneWidget);

      // Tap on Tab 2: الأصناف والربحية
      await tester.tap(find.text('الأصناف والربحية'));
      await tester.pumpAndSettle();

      expect(find.text('زيت ذرة كريستال 1 لتر'), findsOneWidget);
      expect(find.text('أرز الضحى 1 كجم'), findsOneWidget);

      // Tap on Tab 3: الموردين
      await tester.tap(find.text('الموردين'));
      await tester.pumpAndSettle();

      expect(find.text('شركة النيل للزيوت'), findsOneWidget);

      // Tap on Tab 4: رأس المال والديون
      await tester.tap(find.text('رأس المال والديون'));
      await tester.pumpAndSettle();

      expect(find.text('قيمة بضاعة المخزن (بسعر الشراء)'), findsOneWidget);
      expect(find.text('إجمالي ديون العملاء الآجلة (المستحقات)'), findsOneWidget);

      // Teardown fake_async timer cleanly
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
