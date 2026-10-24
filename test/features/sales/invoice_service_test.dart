import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/uuid_generator.dart';
import 'package:kashir_pos/features/sales/data/invoice_repository.dart';
import 'package:kashir_pos/features/sales/domain/errors/sales_exceptions.dart';
import 'package:kashir_pos/features/sales/domain/models/cart.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/domain/services/cart_calculator.dart';
import 'package:kashir_pos/features/sales/domain/services/invoice_service.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_guard.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late CounterService counterService;
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late StockRepository stockRepo;
  late InvoiceRepository invoiceRepo;
  late InvoiceService invoiceService;
  late int cashierId;
  late int shiftId;
  late int unitId;
  late int trackedProdId;
  late int untrackedProdId;
  late int packageProdId;
  late int packageId;
  late int customerId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setString(SettingsKeys.invoicePrefix, 'INV-');
    await settingsRepo.setBool(SettingsKeys.allowNegativeStock, false);
    await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, true);

    auditService = AuditService(db: db, clock: clock);
    counterService = CounterService(db);
    stockRepo = StockRepository(db: db, clock: clock);
    invoiceRepo = InvoiceRepository(db: db, clock: clock);
    shiftRepo = ShiftRepository(db: db);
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
      clock: clock,
      uuidGenerator: const UuidGenerator(),
    );

    // Seed cashier user
    cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier',
            name: 'كاشير أحمد',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            role: 'cashier',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Open shift
    final shift = await shiftService.openShift(
      userId: cashierId,
      openingCash: 10000, // 100 EGP
      userRole: UserRole.cashier,
    );
    shiftId = shift.id;

    // Seed unit
    final unit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();
    unitId = unit.id;

    // Tracked product: stock = 10, sell price = 50.00 EGP (5000 piasters), cost = 30.00 EGP
    trackedProdId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-tracked',
            name: 'جبنة بيضاء 500 جم',
            nameSearch: 'جبنة بيضاء 500 جم',
            unitId: unitId,
            sellPrice: 5000,
            costPrice: const Value(3000),
            trackStock: const Value(true),
            minStockMilli: const Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Initial stock for tracked product = 10 pieces (10,000 milli)
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: 'init-stock-1',
            productId: trackedProdId,
            qtyMilli: 10000,
            type: 'opening',
            unitCost: const Value(3000),
            userId: cashierId,
            createdAt: clock.now(),
          ),
        );

    // Untracked product: sell price = 10.00 EGP, cost = 6.00 EGP
    untrackedProdId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-untracked',
            name: 'كيس بلاستيك كبير',
            nameSearch: 'كيس بلاستيك كبير',
            unitId: unitId,
            sellPrice: 1000,
            costPrice: const Value(600),
            trackStock: const Value(false),
            minStockMilli: const Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Product with package (Carton of 12)
    packageProdId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-pkg',
            name: 'تونة قطعة واحدة',
            nameSearch: 'تونة قطعة واحدة',
            unitId: unitId,
            sellPrice: 3500,
            costPrice: const Value(2500),
            trackStock: const Value(true),
            minStockMilli: const Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Initial stock for package product = 24 pieces (24,000 milli)
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: 'init-stock-pkg',
            productId: packageProdId,
            qtyMilli: 24000,
            type: 'opening',
            unitCost: const Value(2500),
            userId: cashierId,
            createdAt: clock.now(),
          ),
        );

    packageId = await db.into(db.productPackages).insert(
          ProductPackagesCompanion.insert(
            productId: packageProdId,
            name: 'كرتونة 12 علبة',
            factorMilli: 12000,
            sellPrice: const Value(40000), // 400 EGP per carton
          ),
        );

    // Customer with credit limit 500 EGP (50000 piasters)
    customerId = await db.into(db.customers).insert(
          CustomersCompanion.insert(
            uuid: 'cust-1',
            name: 'عميل تجريبي أحمد',
            phone: const Value('01012345678'),
            creditLimit: const Value(50000),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
  });

  tearDown(() {
    db.close();
  });

  group('InvoiceService Preconditions', () {
    test('Throws NoOpenShiftException when no shift or shiftId mismatched', () async {
      const line = CartLine(
        id: 'line-1',
        productId: 1,
        productName: 'منتج',
        unitName: 'قطعة',
        unitPrice: Money(5000),
        qty: Qty(1000),
      );
      final cart = Cart(id: 'cart-1', createdAt: clock.now(), lines: [line]);

      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierId,
            shiftId: 9999, // wrong shift
            paidAmountPiasters: 5000,
          ),
        ),
        throwsA(isA<NoOpenShiftException>()),
      );
    });

    test('Throws ValidationException when cart is empty', () async {
      final cart = Cart(id: 'cart-empty', createdAt: clock.now(), lines: []);

      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierId,
            shiftId: shiftId,
            paidAmountPiasters: 0,
          ),
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('F10 Fixtures — Numbering & Clock Guard', () {
    test('Invoice numbering is gap-free and sequential', () async {
      final line1 = CartLine(
        id: 'l1',
        productId: trackedProdId,
        productName: 'جبنة بيضاء',
        unitName: 'قطعة',
        unitPrice: const Money(5000),
        unitCost: const Money(3000),
        qty: const Qty(1000),
      );
      final cart1 = Cart(id: 'cart-seq-1', createdAt: clock.now(), lines: [line1]);

      final inv1 = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart1,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 5000,
        ),
      );
      expect(inv1.invoice.number, 'INV-000001');

      final cart2 = Cart(id: 'cart-seq-2', createdAt: clock.now(), lines: [line1]);
      final inv2 = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart2,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 5000,
        ),
      );
      expect(inv2.invoice.number, 'INV-000002');
    });

    test('Clock earlier than last_invoice_at by > 5 min throws ClockTamperedException', () async {
      // Create first invoice at 10:00
      final line = CartLine(
        id: 'l-clock',
        productId: untrackedProdId,
        productName: 'كيس',
        unitName: 'قطعة',
        unitPrice: const Money(1000),
        qty: const Qty(1000),
      );
      final cart1 = Cart(id: 'c-clock-1', createdAt: clock.now(), lines: [line]);
      await invoiceService.createSale(
        CreateSaleParams(
          cart: cart1,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 1000,
        ),
      );

      // Rewind clock by 6 minutes (earlier than last_invoice_at by > 5 min)
      clock.setNow(DateTime.utc(2026, 10, 24, 9, 54, 0));

      final cart2 = Cart(id: 'c-clock-2', createdAt: clock.now(), lines: [line]);
      await expectLater(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart2,
            userId: cashierId,
            shiftId: shiftId,
            paidAmountPiasters: 1000,
          ),
        ),
        throwsA(isA<ClockTamperedException>()),
      );

      // Rewind clock by only 2 minutes (within 5 min tolerance) -> allowed
      clock.setNow(DateTime.utc(2026, 10, 24, 9, 59, 0));
      final cart3 = Cart(id: 'c-clock-3', createdAt: clock.now(), lines: [line]);
      final inv2 = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart3,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 1000,
        ),
      );
      expect(inv2.invoice.number, 'INV-000002');
    });
  });

  group('F4 Fixtures — Stock Policies & Movement Deductions', () {
    test('Tracked product creates negative stock movement; untracked product does not', () async {
      final lineTracked = CartLine(
        id: 'lt',
        productId: trackedProdId,
        productName: 'جبنة بيضاء',
        unitName: 'قطعة',
        unitPrice: const Money(5000),
        unitCost: const Money(3000),
        qty: const Qty(2000), // 2 pieces
      );
      final lineUntracked = CartLine(
        id: 'lu',
        productId: untrackedProdId,
        productName: 'كيس',
        unitName: 'قطعة',
        unitPrice: const Money(1000),
        unitCost: const Money(600),
        qty: const Qty(5000), // 5 pieces
      );

      final cart = Cart(id: 'c-stock-1', createdAt: clock.now(), lines: [lineTracked, lineUntracked]);
      final inv = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 15000,
        ),
      );

      // Verify stock movements
      final movements = await (db.select(db.stockMovements)
            ..where((m) => m.refId.equals(inv.id)))
          .get();

      // Only 1 movement for the tracked item
      expect(movements.length, 1);
      final m = movements.first;
      expect(m.productId, trackedProdId);
      expect(m.qtyMilli, -2000); // negative 2 pieces
      expect(m.type, 'sale');
      expect(m.unitCost, 3000);

      // Current stock for tracked product should be 10 - 2 = 8 pieces (8000 milli)
      final remaining = await stockRepo.getCurrentStock(trackedProdId);
      expect(remaining, 8000);
    });

    test('Package line deducts base_qty_milli (qty * factor)', () async {
      final line = CartLine(
        id: 'l-pkg',
        productId: packageProdId,
        productName: 'تونة',
        packageId: packageId,
        packageFactorMilli: 12000,
        unitName: 'كرتونة 12 علبة',
        unitPrice: const Money(40000),
        unitCost: const Money(30000),
        qty: const Qty(2000), // 2 cartons
      );

      final cart = Cart(id: 'c-pkg-1', createdAt: clock.now(), lines: [line]);
      final inv = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 80000,
        ),
      );

      final movements = await (db.select(db.stockMovements)
            ..where((m) => m.refId.equals(inv.id)))
          .get();

      expect(movements.length, 1);
      // 2 cartons * 12 = 24 items = 24,000 milli
      expect(movements.first.qtyMilli, -24000);

      // Initial stock was 24, now should be 0
      final stock = await stockRepo.getCurrentStock(packageProdId);
      expect(stock, 0);
    });

    test('Negative stock: allow_negative_stock=off throws InsufficientStockException and writes zero rows', () async {
      await settingsRepo.setBool(SettingsKeys.allowNegativeStock, false);

      // Current stock is 10. Attempt to sell 15 pieces.
      final line = CartLine(
        id: 'l-short',
        productId: trackedProdId,
        productName: 'جبنة بيضاء',
        unitName: 'قطعة',
        unitPrice: const Money(5000),
        unitCost: const Money(3000),
        qty: const Qty(15000), // 15 pieces
      );
      final cart = Cart(id: 'c-short', createdAt: clock.now(), lines: [line]);

      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierId,
            shiftId: shiftId,
            paidAmountPiasters: 75000,
          ),
        ),
        throwsA(isA<InsufficientStockException>()),
      );

      // Assert zero rows written in invoices and stock_movements
      final invoices = await db.select(db.invoices).get();
      expect(invoices, isEmpty);

      // Stock should remain at initial 10,000 milli
      final stock = await stockRepo.getCurrentStock(trackedProdId);
      expect(stock, 10000);
    });

    test('Negative stock: allow_negative_stock=on succeeds and allows stock below zero', () async {
      await settingsRepo.setBool(SettingsKeys.allowNegativeStock, true);

      final line = CartLine(
        id: 'l-below-zero',
        productId: trackedProdId,
        productName: 'جبنة بيضاء',
        unitName: 'قطعة',
        unitPrice: const Money(5000),
        unitCost: const Money(3000),
        qty: const Qty(12000), // 12 pieces (2 over available)
      );
      final cart = Cart(id: 'c-below-zero', createdAt: clock.now(), lines: [line]);

      final inv = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 60000,
        ),
      );

      expect(inv.invoice.status, 'completed');
      // Stock should now be 10 - 12 = -2 pieces (-2000 milli)
      final stock = await stockRepo.getCurrentStock(trackedProdId);
      expect(stock, -2000);
    });
  });

  group('Payment & Credit Policies', () {
    test('Cash sale: paid_amount = total, credit_amount = 0 even if customer tenders more', () async {
      final line = CartLine(
        id: 'l-cash',
        productId: untrackedProdId,
        productName: 'كيس',
        unitName: 'قطعة',
        unitPrice: const Money(1000), // 10.00 EGP
        qty: const Qty(1000),
      );
      final cart = Cart(id: 'c-cash-over', createdAt: clock.now(), lines: [line]);

      // Customer hands 20.00 EGP (2000 piasters) for 10.00 EGP invoice
      final inv = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 2000,
        ),
      );

      expect(inv.invoice.total, 1000);
      expect(inv.invoice.paidAmount, 1000); // stored paid_amount is total per docs/03 §6
      expect(inv.invoice.creditAmount, 0);
    });

    test('Credit sale requires customer; records customer_ledger', () async {
      final line = CartLine(
        id: 'l-cred',
        productId: untrackedProdId,
        productName: 'كيس',
        unitName: 'قطعة',
        unitPrice: const Money(2000), // 20.00 EGP
        qty: const Qty(1000),
      );
      final cart = Cart(id: 'c-cred-1', createdAt: clock.now(), lines: [line]);

      // Credit without customer throws CustomerRequiredForCreditException
      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierId,
            shiftId: shiftId,
            paidAmountPiasters: 0,
            customerId: null,
          ),
        ),
        throwsA(isA<CustomerRequiredForCreditException>()),
      );

      // Credit with customer succeeds
      final inv = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 0,
          customerId: customerId,
        ),
      );

      expect(inv.invoice.paidAmount, 0);
      expect(inv.invoice.creditAmount, 2000);

      // Verify customer ledger entry created
      final ledger = await (db.select(db.customerLedger)
            ..where((l) => l.invoiceId.equals(inv.id)))
          .get();
      expect(ledger.length, 1);
      expect(ledger.first.amount, 2000);
      expect(ledger.first.type, 'invoice');

      // Verify customer balance
      final balance = await invoiceRepo.getCustomerBalance(customerId);
      expect(balance, 2000);
    });

    test('Partial credit sale splits paidAmount and creditAmount accurately', () async {
      final line = CartLine(
        id: 'l-split',
        productId: untrackedProdId,
        productName: 'كيس',
        unitName: 'قطعة',
        unitPrice: const Money(5000), // 50.00 EGP
        qty: const Qty(1000),
      );
      final cart = Cart(id: 'c-split-1', createdAt: clock.now(), lines: [line]);

      // Paid 20.00 EGP cash, remainder 30.00 EGP credit
      final inv = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 2000,
          customerId: customerId,
        ),
      );

      expect(inv.invoice.total, 5000);
      expect(inv.invoice.paidAmount, 2000);
      expect(inv.invoice.creditAmount, 3000);

      final balance = await invoiceRepo.getCustomerBalance(customerId);
      expect(balance, 3000);
    });

    test('Credit limit policy block throws CreditLimitExceededException', () async {
      await settingsRepo.setString(SettingsKeys.creditLimitPolicy, 'block');

      // Customer limit is 50,000 piasters (500 EGP).
      // Attempt credit sale of 600 EGP (60,000 piasters).
      final line = CartLine(
        id: 'l-overlimit',
        productId: untrackedProdId,
        productName: 'كيس',
        unitName: 'قطعة',
        unitPrice: const Money(60000),
        qty: const Qty(1000),
      );
      final cart = Cart(id: 'c-overlimit', createdAt: clock.now(), lines: [line]);

      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierId,
            shiftId: shiftId,
            paidAmountPiasters: 0,
            customerId: customerId,
          ),
        ),
        throwsA(isA<CreditLimitExceededException>()),
      );

      // When supervisor approves (creditOverrideApproved: true), sale succeeds
      final inv = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 0,
          customerId: customerId,
          creditOverrideApproved: true,
        ),
      );
      expect(inv.invoice.creditAmount, 60000);
    });
  });

  group('Double-Submit & Idempotency', () {
    test('Repeated calls with same cart ID return existing invoice without re-running transactions', () async {
      final line = CartLine(
        id: 'l-idemp',
        productId: trackedProdId,
        productName: 'جبنة بيضاء',
        unitName: 'قطعة',
        unitPrice: const Money(5000),
        qty: const Qty(1000),
      );
      final cart = Cart(id: 'cart-fixed-id-123', createdAt: clock.now(), lines: [line]);

      final inv1 = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 5000,
        ),
      );

      final inv2 = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierId,
          shiftId: shiftId,
          paidAmountPiasters: 5000,
        ),
      );

      expect(inv2.id, inv1.id);
      expect(inv2.number, inv1.number);

      // Verify no duplicate invoice was created
      final allInvoices = await db.select(db.invoices).get();
      expect(allInvoices.length, 1);

      // Stock deducted only once (-1000 milli)
      final stock = await stockRepo.getCurrentStock(trackedProdId);
      expect(stock, 9000);
    });
  });
}
