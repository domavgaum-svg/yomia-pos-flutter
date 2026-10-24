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
import 'package:kashir_pos/features/sales/domain/models/cart_discount.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/domain/services/cart_calculator.dart';
import 'package:kashir_pos/features/sales/domain/services/invoice_service.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late StockRepository stockRepo;
  late CounterService counterService;
  late InvoiceRepository invoiceRepo;
  late InvoiceService invoiceService;

  late User managerUser;
  late User cashierUser;
  late Shift activeShift;
  late Product prodA;
  late Product prodB;
  late Unit pieceUnit;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.allowNegativeStock, false);
    await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, true);
    await settingsRepo.setInt(SettingsKeys.maxCashierDiscountPct, 5);

    auditService = AuditService(db: db, clock: clock);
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
    stockRepo = StockRepository(db: db, clock: clock);
    counterService = CounterService(db);
    invoiceRepo = InvoiceRepository(db: db, clock: clock);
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

    // Create Manager
    final managerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-manager-1',
            name: 'أحمد المدير',
            role: 'manager',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    managerUser = await (db.select(db.users)..where((u) => u.id.equals(managerId))).getSingle();

    // Create Cashier
    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier-1',
            name: 'محمد الكاشير',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(cashierId))).getSingle();

    final units = await db.select(db.units).get();
    pieceUnit = units.first;

    // Create tracked products
    final pAId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-A-uuid',
            name: 'منتج أ',
            nameSearch: 'منتج ا',
            unitId: pieceUnit.id,
            sellPrice: 5000, // 50.00 EGP
            costPrice: const Value(3000),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    prodA = await (db.select(db.products)..where((p) => p.id.equals(pAId))).getSingle();

    final pBId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-B-uuid',
            name: 'منتج ب',
            nameSearch: 'منتج ب',
            unitId: pieceUnit.id,
            sellPrice: 3000, // 30.00 EGP
            costPrice: const Value(2000),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    prodB = await (db.select(db.products)..where((p) => p.id.equals(pBId))).getSingle();

    // Seed initial stock for prodA and prodB
    await stockRepo.recordMovement(
      productId: prodA.id,
      qtyMilli: 50000,
      type: 'opening',
      userId: managerUser.id,
    );
    await stockRepo.recordMovement(
      productId: prodB.id,
      qtyMilli: 50000,
      type: 'opening',
      userId: managerUser.id,
    );

    // Open active shift by cashier
    activeShift = await shiftService.openShift(
      userId: cashierUser.id,
      openingCash: 10000,
      userRole: UserRole.cashier,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Step 5.6.1 Hardening — Item B.4: Multi-line Cart Stock Aggregation', () {
    test('Aggregates required base quantity across all cart lines (e.g. carton + piece of same product)', () async {
      // Create a new product with EXACTLY 10 pieces (10,000 milli)
      final pLimitedId = await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: 'prod-limited-uuid',
              name: 'منتج محدود',
              nameSearch: 'منتج محدود',
              unitId: pieceUnit.id,
              sellPrice: 5000,
              trackStock: const Value(true),
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );
      final pLimited = await (db.select(db.products)..where((p) => p.id.equals(pLimitedId))).getSingle();

      final pLimitedPkgId = await db.into(db.productPackages).insert(
            ProductPackagesCompanion.insert(
              productId: pLimited.id,
              name: 'كرتونة 10 قطع',
              factorMilli: 10000,
              sellPrice: const Value(45000),
            ),
          );
      final pLimitedPkg = await (db.select(db.productPackages)..where((p) => p.id.equals(pLimitedPkgId))).getSingle();

      // Seed exactly 10,000 milli stock
      await stockRepo.recordMovement(
        productId: pLimited.id,
        qtyMilli: 10000,
        type: 'opening',
        userId: managerUser.id,
      );
      expect(await stockRepo.getCurrentStock(pLimited.id), 10000);

      // Cart with 1 carton (10 pieces = 10,000 milli) PLUS 1 individual piece (1,000 milli) = 11,000 milli
      final cart = Cart(
        id: 'cart-multi-line-stock',
        lines: [
          CartLine(
            id: 'line-carton',
            productId: pLimited.id,
            productName: pLimited.name,
            packageId: pLimitedPkg.id,
            packageFactorMilli: pLimitedPkg.factorMilli, // 10000
            unitName: 'كرتونة',
            qty: const Qty(1000), // 1 carton = 10 pieces
            unitPrice: const Money(45000),
            unitCost: const Money(30000),
          ),
          CartLine(
            id: 'line-piece',
            productId: pLimited.id,
            productName: pLimited.name,
            unitName: 'قطعة',
            qty: const Qty(1000), // 1 piece
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
        ],
        createdAt: clock.now(),
      );

      // Total required = 11,000 milli > 10,000 milli available. Must throw InsufficientStockException!
      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierUser.id,
            shiftId: activeShift.id,
            paidAmountPiasters: 50000,
          ),
        ),
        throwsA(isA<InsufficientStockException>()),
      );

      // Verify zero rows written in invoices, invoice_items, stock_movements
      final invoiceCount = await (db.select(db.invoices)).get();
      expect(invoiceCount, isEmpty);
      final movements = await (db.select(db.stockMovements)..where((m) => m.type.equals('sale'))).get();
      expect(movements, isEmpty);
    });
  });

  group('Step 5.6.1 Hardening — Item B.3: Duplicate Return Items Aggregation', () {
    test('Aggregates requested return quantities per invoiceItemId against remaining quantity', () async {
      // Stock = 5 pieces
      await stockRepo.recordMovement(
        productId: prodA.id,
        qtyMilli: 5000,
        type: 'opening',
        userId: managerUser.id,
      );

      // Sale of 3 pieces (3,000 milli)
      final cart = Cart(
        id: 'cart-sale-3',
        lines: [
          CartLine(
            id: 'line-3-pcs',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(3000),
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
        ],
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 15000,
        ),
      );

      final saleItemId = sale.items.first.id;

      // Request return with two separate entries for the same invoiceItemId: 2,000 + 2,000 = 4,000 milli (> 3,000 sold)
      expect(
        () => invoiceService.createReturn(
          CreateReturnParams(
            originalInvoiceId: sale.invoice.id,
            userId: managerUser.id,
            items: [
              ReturnItemInput(invoiceItemId: saleItemId, qtyMilli: 2000),
              ReturnItemInput(invoiceItemId: saleItemId, qtyMilli: 2000),
            ],
          ),
        ),
        throwsA(isA<ReturnExceedsSoldException>()),
      );

      // Zero return invoices created
      final returnInvoices = await (db.select(db.invoices)..where((i) => i.type.equals('return'))).get();
      expect(returnInvoices, isEmpty);
    });
  });

  group('Step 5.6.1 Hardening — Item B.5: Discount Cap Enforcement & Price Override Audit', () {
    test('Cashier exceeding discount cap without approver throws PermissionDeniedException', () async {
      // Subtotal = 100.00 EGP (10,000 piasters). Cap = 5% (500 piasters). Discount = 10% (1,000 piasters)
      final cart = Cart(
        id: 'cart-discount-cap-fail',
        lines: [
          CartLine(
            id: 'line-cap-1',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(2000), // 2 pcs @ 50.00 = 100.00
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
        ],
        discount: const CartDiscount.percent(10.0), // 10% discount > 5% cap
        createdAt: clock.now(),
      );

      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierUser.id,
            shiftId: activeShift.id,
            paidAmountPiasters: 9000,
          ),
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('Cashier exceeding discount cap with manager approverId succeeds and records approver in audit', () async {
      final cart = Cart(
        id: 'cart-discount-cap-pass',
        lines: [
          CartLine(
            id: 'line-cap-2',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(2000),
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
        ],
        discount: const CartDiscount.percent(10.0), // 10% discount > 5% cap
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 9000,
          approverId: managerUser.id,
        ),
      );

      expect(sale.invoice.total, 9000);

      // Verify audit contains approverId
      final audit = await (db.select(db.auditLogs)
            ..where((a) => a.action.equals('invoice.create') & a.entityId.equals(sale.invoice.id)))
          .getSingle();
      expect(audit.details, contains('"approverId":${managerUser.id}'));
    });

    test('Writing audit invoice.price_override when line price differs from product sell price', () async {
      // prodA sellPrice is 5000 piasters. Cart line sells at 4500 piasters.
      final cart = Cart(
        id: 'cart-price-override',
        lines: [
          CartLine(
            id: 'line-override',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(1000),
            unitPrice: const Money(4500), // overridden from 5000
            unitCost: const Money(3000),
          ),
        ],
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: managerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 4500,
        ),
      );

      final overrideAudit = await (db.select(db.auditLogs)
            ..where((a) => a.action.equals('invoice.price_override') & a.entityId.equals(sale.invoice.id)))
          .getSingle();

      expect(overrideAudit.details, contains('"originalPrice":5000'));
      expect(overrideAudit.details, contains('"overridePrice":4500'));
    });
  });

  group('Step 5.6.1 Hardening — Item B.6: Return Invoices Invariant (docs/06 §3.4)', () {
    test('In a return invoice with invoice-level discount: sum(items.line_total) == invoice.subtotal and total == subtotal - discount', () async {
      // F5 numeric scenario:
      // Line 1: prodA qty 2, unitPrice 5000 => lineSubtotal = 10000
      // Line 2: prodB qty 1, unitPrice 3000 => lineSubtotal = 3000
      // Invoice subtotal = 13000
      // Invoice discount = 10% (1300 piasters)
      // Invoice total = 11700
      final cart = Cart(
        id: 'cart-f5-inv-check',
        lines: [
          CartLine(
            id: 'f5-l1',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(2000),
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
          CartLine(
            id: 'f5-l2',
            productId: prodB.id,
            productName: prodB.name,
            unitName: 'قطعة',
            qty: const Qty(1000),
            unitPrice: const Money(3000),
            unitCost: const Money(2000),
          ),
        ],
        discount: const CartDiscount.percent(10.0),
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: managerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 11700,
        ),
      );

      // Return partial: 1 piece of prodA + 1 piece of prodB
      final itemA = sale.items.firstWhere((i) => i.productId == prodA.id);
      final itemB = sale.items.firstWhere((i) => i.productId == prodB.id);

      final ret = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: managerUser.id,
          items: [
            ReturnItemInput(invoiceItemId: itemA.id, qtyMilli: 1000), // 1 pc prodA (50.00 gross, 5.00 discount)
            ReturnItemInput(invoiceItemId: itemB.id, qtyMilli: 1000), // 1 pc prodB (30.00 gross, 3.00 discount)
          ],
        ),
      );

      // Invariant check:
      // Sum of item.line_total must equal invoice.subtotal
      final sumLineTotals = ret.items.fold<int>(0, (sum, it) => sum + it.lineTotal);
      expect(sumLineTotals, equals(ret.invoice.subtotal));

      // Sum of item.line_discount must equal invoice.discount_amount
      final sumLineDiscounts = ret.items.fold<int>(0, (sum, it) => sum + it.lineDiscount);
      expect(sumLineDiscounts, equals(ret.invoice.discountAmount));

      // Total must equal subtotal - discountAmount
      expect(ret.invoice.total, equals(ret.invoice.subtotal - ret.invoice.discountAmount));

      // Specific numbers for this return:
      // Gross subtotal = 5000 + 3000 = 8000 piasters (80.00 EGP)
      // Discount = 500 + 300 = 800 piasters (8.00 EGP)
      // Net total refund = 7200 piasters (72.00 EGP)
      expect(ret.invoice.subtotal, 8000);
      expect(ret.invoice.discountAmount, 800);
      expect(ret.invoice.total, 7200);
      expect(ret.invoice.paidAmount, 7200);
    });
  });

  group('Step 5.6.1 Hardening — Item B.2: Transaction Atomicity Validations', () {
    test('Validation failure in createSale leaves zero rows in all related tables', () async {
      // Credit sale without customer with negative stock disabled
      final cart = Cart(
        id: 'cart-atomicity-fail',
        lines: [
          CartLine(
            id: 'line-atomicity',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(1000),
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
        ],
        createdAt: clock.now(),
      );

      // No customer provided for credit sale (paid 0 < 5000)
      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierUser.id,
            shiftId: activeShift.id,
            paidAmountPiasters: 0,
          ),
        ),
        throwsA(isA<CustomerRequiredForCreditException>()),
      );

      // Verify no records inserted
      expect(await db.select(db.invoices).get(), isEmpty);
      expect(await db.select(db.invoiceItems).get(), isEmpty);
      expect(await (db.select(db.stockMovements)..where((m) => m.type.equals('sale'))).get(), isEmpty);
      expect(await db.select(db.customerLedger).get(), isEmpty);
    });
  });
}
