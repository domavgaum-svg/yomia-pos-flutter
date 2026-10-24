// ignore_for_file: avoid_print
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/db/seed/database_seeder.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/uuid_generator.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/reports/data/report_repository.dart';
import 'package:kashir_pos/features/reports/domain/models/report_models.dart';
import 'package:kashir_pos/features/reports/domain/services/report_period_helper.dart';
import 'package:kashir_pos/features/sales/data/invoice_repository.dart';
import 'package:kashir_pos/features/sales/domain/models/cart.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/domain/services/cart_calculator.dart';
import 'package:kashir_pos/features/sales/domain/services/invoice_service.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';

import '../helpers/test_db.dart';

void main() {
  group('Step 6.1 — Performance Benchmarks (docs/00 §7 & docs/06 §7)', () {
    late AppDatabase db;
    late DatabaseSeeder seeder;
    late ProductRepository productRepo;
    late ReportRepository reportRepo;
    late InvoiceRepository invoiceRepo;
    late InvoiceService invoiceService;
    late ShiftRepository shiftRepo;
    late ShiftService shiftService;
    late StockRepository stockRepo;
    late SettingsRepository settingsRepo;
    late AuditService auditService;
    late CounterService counterService;
    const clock = SystemClock();

    setUpAll(() async {
      final swInit = Stopwatch()..start();
      db = TestDb.create();
      swInit.stop();
      print('⏱️ DB initialization time: ${swInit.elapsedMilliseconds} ms');

      seeder = DatabaseSeeder(db);
      productRepo = ProductRepository(db: db);
      reportRepo = ReportRepository(db: db);
      invoiceRepo = InvoiceRepository(db: db);
      shiftRepo = ShiftRepository(db: db);
      stockRepo = StockRepository(db: db);
      settingsRepo = SettingsRepository(db: db);
      await settingsRepo.init();
      await settingsRepo.setBool(SettingsKeys.allowNegativeStock, true);
      await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, true);

      auditService = AuditService(db: db);
      counterService = CounterService(db);

      shiftService = ShiftService(
        db: db,
        shiftRepo: shiftRepo,
        settingsRepo: settingsRepo,
        auditService: auditService,
        permissionService: const PermissionService(),
        clock: clock,
        uuidGenerator: const UuidGenerator(),
      );

      invoiceService = InvoiceService(
        db: db,
        invoiceRepo: invoiceRepo,
        stockRepo: stockRepo,
        shiftService: shiftService,
        counterService: counterService,
        cartCalculator: const CartCalculator(),
        settingsRepo: settingsRepo,
        auditService: auditService,
        permissionService: const PermissionService(),
        clock: clock,
        uuidGenerator: const UuidGenerator(),
      );

      // Seed 10,000 products, 2,000 customers, 5,000 invoices with items & movements
      final swSeed = Stopwatch()..start();
      await seeder.seed(
        const SeedOptions(
          productsCount: 10000,
          customersCount: 2000,
          invoicesCount: 5000,
          movementsCount: 30000,
        ),
      );
      swSeed.stop();
      print('⏱️ Database seeding time (10k products, 2k customers, 5k invoices): ${swSeed.elapsedMilliseconds} ms');
    });

    tearDownAll(() async {
      await db.close();
    });

    test('Benchmark: Product search over 10,000 products completes in <= 200 ms', () async {
      // Warm-up query
      await productRepo.queryProducts(const ProductFilter(query: 'شاي', limit: 30));

      // Test 1: Arabic name search
      final swSearch = Stopwatch()..start();
      final resultsName = await productRepo.queryProducts(const ProductFilter(query: 'أرز مصري', limit: 30));
      swSearch.stop();
      print('⏱️ Product name search results (${resultsName.length}): ${swSearch.elapsedMilliseconds} ms');
      expect(swSearch.elapsedMilliseconds, lessThanOrEqualTo(200));

      // Test 2: Multi-token Arabic search
      final swMulti = Stopwatch()..start();
      final resultsMulti = await productRepo.queryProducts(const ProductFilter(query: 'جبنة بيضاء', limit: 30));
      swMulti.stop();
      print('⏱️ Multi-token search results (${resultsMulti.length}): ${swMulti.elapsedMilliseconds} ms');
      expect(swMulti.elapsedMilliseconds, lessThanOrEqualTo(200));

      // Test 3: Barcode prefix search in products list
      final swBarcodeFilter = Stopwatch()..start();
      final resultsBarcode = await productRepo.queryProducts(const ProductFilter(query: '622', limit: 30));
      swBarcodeFilter.stop();
      print('⏱️ Barcode prefix search results (${resultsBarcode.length}): ${swBarcodeFilter.elapsedMilliseconds} ms');
      expect(swBarcodeFilter.elapsedMilliseconds, lessThanOrEqualTo(200));
    });

    test('Benchmark: Direct barcode lookup over 10,000 products completes in <= 150 ms', () async {
      // Lookup existing barcode from the seeded database
      final sampleBarcode = await (db.select(db.productBarcodes)..limit(1)).getSingle();
      final testBarcode = sampleBarcode.barcode;

      final swLookup = Stopwatch()..start();
      final match = await productRepo.lookupBarcode(testBarcode);
      swLookup.stop();
      print('⏱️ Barcode lookup ($testBarcode -> ${match?.product.product.name}): ${swLookup.elapsedMilliseconds} ms');
      expect(swLookup.elapsedMilliseconds, lessThanOrEqualTo(150));
      expect(match, isNotNull);
    });

    test('Benchmark: Checkout transaction completes in <= 500 ms', () async {
      // 1. Open an active shift for cashier
      final users = await db.select(db.users).get();
      final cashier = users.firstWhere((u) => u.role == 'cashier', orElse: () => users.first);

      final shift = await shiftService.openShift(
        userId: cashier.id,
        openingCash: 50000,
        userRole: UserRole.cashier,
      );

      // 2. Build a cart with 3 items
      final allProds = await (db.select(db.products)..limit(3)).get();
      final lines = allProds.map((p) {
        return CartLine(
          id: 'line-${p.id}',
          productId: p.id,
          productName: p.name,
          unitName: 'قطعة',
          unitPrice: Money(p.sellPrice),
          unitCost: Money(p.costPrice),
          qty: const Qty(2000),
        );
      }).toList();

      final cart = Cart(
        id: 'cart-bench-1',
        lines: lines,
        createdAt: DateTime.now(),
      );

      final cartTotals = const CartCalculator().computeTotals(lines: cart.lines);

      // 3. Benchmark createSale execution
      final swCheckout = Stopwatch()..start();
      final invoice = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashier.id,
          shiftId: shift.id,
          paidAmountPiasters: cartTotals.total.piasters,
        ),
      );
      swCheckout.stop();
      print('⏱️ Checkout transaction (${invoice.invoice.number}): ${swCheckout.elapsedMilliseconds} ms');
      expect(swCheckout.elapsedMilliseconds, lessThanOrEqualTo(500));
      expect(invoice.invoice.id, greaterThan(0));

      // Clean up shift
      await shiftService.closeShift(
        shiftId: shift.id,
        userId: cashier.id,
        userRole: UserRole.cashier,
        countedCash: 50000 + cartTotals.total.piasters,
      );
    });

    test('Benchmark: Dashboard day & month queries complete in <= 1,000 ms', () async {
      final now = DateTime.now().toUtc();
      final periodHelper = const ReportPeriodHelper(businessDayStartHour: 0);
      final dayPeriod = periodHelper.resolvePeriod(ReportPeriodType.today, now: now);
      final monthPeriod = periodHelper.resolvePeriod(ReportPeriodType.thisMonth, now: now);

      // Test Day KPI
      final swDay = Stopwatch()..start();
      final dayMetrics = await reportRepo.computeDashboardMetrics(dayPeriod);
      swDay.stop();
      print('⏱️ Dashboard day metrics (net sales: ${dayMetrics.netSales.format()}): ${swDay.elapsedMilliseconds} ms');
      expect(swDay.elapsedMilliseconds, lessThanOrEqualTo(1000));

      // Test Month KPI
      final swMonth = Stopwatch()..start();
      final monthMetrics = await reportRepo.computeDashboardMetrics(monthPeriod);
      swMonth.stop();
      print('⏱️ Dashboard month metrics (invoices count: ${monthMetrics.invoicesCount}): ${swMonth.elapsedMilliseconds} ms');
      expect(swMonth.elapsedMilliseconds, lessThanOrEqualTo(1000));
    });

    test('Benchmark: Customer statement with 1,000 ledger entries completes in <= 100 ms', () async {
      final now = DateTime.now().toUtc();

      // 1. Create a customer dedicated to ledger scale testing
      final testCustId = await db.into(db.customers).insert(
            CustomersCompanion.insert(
              uuid: 'bench-cust-1000',
              name: 'عميل اختبار الأداء الألفي',
              creditLimit: const Value(5000000), // 50,000 EGP
              createdAt: now,
              updatedAt: now,
            ),
          );

      // 2. Insert 1,000 ledger records
      await db.batch((b) {
        for (int i = 0; i < 1000; i++) {
          final isCredit = i % 2 == 0;
          b.insert(
            db.customerLedger,
            CustomerLedgerCompanion.insert(
              customerId: testCustId,
              amount: isCredit ? 15000 : -10000, // +150 or -100 EGP
              type: isCredit ? 'invoice' : 'payment',
              createdAt: now.subtract(Duration(hours: 1000 - i)),
              shiftId: isCredit ? const Value.absent() : const Value(1),
              userId: 1,
            ),
          );
        }
      });

      // 3. Benchmark balance query
      final swBalance = Stopwatch()..start();
      final balance = await invoiceRepo.getCustomerBalance(testCustId);
      swBalance.stop();
      print('⏱️ Customer balance query (balance: ${Money(balance).format()}): ${swBalance.elapsedMilliseconds} ms');
      expect(swBalance.elapsedMilliseconds, lessThanOrEqualTo(100));

      // 4. Benchmark statement query (running statement over 1,000 rows)
      final swStatement = Stopwatch()..start();
      final ledgerRows = await (db.select(db.customerLedger)
            ..where((t) => t.customerId.equals(testCustId))
            ..orderBy([(t) => OrderingTerm(expression: t.createdAt)]))
          .get();
      int runningBalance = 0;
      for (final row in ledgerRows) {
        runningBalance += row.amount;
      }
      swStatement.stop();
      print('⏱️ 1,000 ledger entries running statement: ${swStatement.elapsedMilliseconds} ms (final balance: $runningBalance)');
      expect(swStatement.elapsedMilliseconds, lessThanOrEqualTo(100));
    });

    test('Benchmark: EXPLAIN QUERY PLAN verifies critical indexes are utilized', () async {
      // 1. Barcode lookup must use idx_product_barcodes_barcode
      final barcodePlan = await db.customSelect(
        "EXPLAIN QUERY PLAN SELECT * FROM product_barcodes WHERE barcode = '6220000005';",
      ).get();
      final barcodeDetail = barcodePlan.map((r) => r.read<String>('detail')).join(' ');
      print('🔍 EXPLAIN Barcode: $barcodeDetail');
      expect(barcodeDetail.toLowerCase(), contains('index'));

      // 2. Stock movements lookup by product_id must use idx_stock_movements_prod
      final stockPlan = await db.customSelect(
        'EXPLAIN QUERY PLAN SELECT SUM(qty_milli) FROM stock_movements WHERE product_id = 1;',
      ).get();
      final stockDetail = stockPlan.map((r) => r.read<String>('detail')).join(' ');
      print('🔍 EXPLAIN Stock: $stockDetail');
      expect(stockDetail.toLowerCase(), contains('index'));

      // 3. Customer ledger lookup must use idx_customer_ledger_cust
      final ledgerPlan = await db.customSelect(
        'EXPLAIN QUERY PLAN SELECT SUM(amount) FROM customer_ledger WHERE customer_id = 1;',
      ).get();
      final ledgerDetail = ledgerPlan.map((r) => r.read<String>('detail')).join(' ');
      print('🔍 EXPLAIN Ledger: $ledgerDetail');
      expect(ledgerDetail.toLowerCase(), contains('index'));

      // 4. Invoices by date must use idx_invoices_created
      final invoicePlan = await db.customSelect(
        'EXPLAIN QUERY PLAN SELECT * FROM invoices WHERE created_at >= ? AND created_at < ?;',
        variables: [Variable.withDateTime(DateTime.now()), Variable.withDateTime(DateTime.now())],
      ).get();
      final invoiceDetail = invoicePlan.map((r) => r.read<String>('detail')).join(' ');
      print('🔍 EXPLAIN Invoices: $invoiceDetail');
      expect(invoiceDetail.toLowerCase(), contains('index'));
    });
  });
}
