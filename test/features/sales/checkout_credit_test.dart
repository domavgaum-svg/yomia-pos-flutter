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
import 'package:kashir_pos/features/customers/data/customer_repository.dart';
import 'package:kashir_pos/features/customers/data/ledger_repository.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/sales/data/invoice_repository.dart';
import 'package:kashir_pos/features/sales/domain/errors/sales_exceptions.dart';
import 'package:kashir_pos/features/sales/domain/models/cart.dart';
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
  late CounterService counterService;
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late StockRepository stockRepo;
  late InvoiceRepository invoiceRepo;
  late CustomerRepository customerRepo;
  late LedgerRepository ledgerRepo;
  late InvoiceService invoiceService;

  late User cashierUser;
  late User managerUser;
  late int shiftId;
  late int productId;
  late Customer customerWithLimit;

  var cartIndex = 0;
  Cart buildTestCart({int qty = 1, int pricePiasters = 10000}) {
    cartIndex++;
    return Cart(
      id: 'cart-test-$cartIndex',
      createdAt: clock.now(),
      lines: [
        CartLine(
          id: 'line-test-$cartIndex',
          productId: productId,
          productName: 'جبنة فيتا',
          unitName: 'علبة',
          unitPrice: Money(pricePiasters),
          qty: Qty(qty * 1000),
        ),
      ],
    );
  }

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 3, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setString(SettingsKeys.invoicePrefix, 'INV-');
    await settingsRepo.setBool(SettingsKeys.allowNegativeStock, false);
    await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, true);

    auditService = AuditService(db: db, clock: clock);
    counterService = CounterService(db);
    stockRepo = StockRepository(db: db, clock: clock);
    invoiceRepo = InvoiceRepository(db: db, clock: clock);
    customerRepo = CustomerRepository(db: db, clock: clock);
    ledgerRepo = LedgerRepository(db: db, clock: clock);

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
      permissionService: const PermissionService(),
      clock: clock,
      uuidGenerator: const UuidGenerator(),
    );

    // Create cashier and manager
    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier',
            name: 'كاشير اختبار',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 100,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    cashierUser = (await (db.select(db.users)..where((u) => u.id.equals(cashierId))).getSingle());

    final managerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-manager',
            name: 'مدير اختبار',
            role: 'manager',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 100,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    managerUser = (await (db.select(db.users)..where((u) => u.id.equals(managerId))).getSingle());

    // Open shift with 500 EGP (50,000 piasters)
    final shift = await shiftService.openShift(
      userId: cashierId,
      openingCash: 50000,
      userRole: UserRole.cashier,
    );
    shiftId = shift.id;

    // Create unit and product with stock
    final unit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();
    productId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-feta',
            name: 'جبنة فيتا',
            nameSearch: 'جبنة فيتا',
            unitId: unit.id,
            sellPrice: 10000, // 100.00 EGP
            costPrice: const Value(5000),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Add initial stock: 100 pieces (100,000 milli)
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: 'init-stock',
            productId: productId,
            qtyMilli: 100000,
            type: 'opening',
            userId: managerUser.id,
            createdAt: clock.now(),
          ),
        );

    // Create customer with 500 EGP credit limit (50,000 piasters)
    final custId = await customerRepo.createCustomer(
      CustomerInput(
        name: 'عميل آجل اختبار',
        creditLimit: Money.fromPounds(500),
      ),
      userId: managerUser.id,
    );
    customerWithLimit = (await (db.select(db.customers)..where((c) => c.id.equals(custId))).getSingle());
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  group('Step 7.3: Credit in Checkout & Payment Splitting', () {
    test('Full credit sale: paid_amount = 0, credit_amount = total, ledger updated, shift cash unaffected', () async {
      final cart = buildTestCart(qty: 2, pricePiasters: 10000); // 200.00 EGP total

      final invDetails = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierUser.id,
          shiftId: shiftId,
          paidAmountPiasters: 0, // Full credit
          customerId: customerWithLimit.id,
        ),
      );

      final inv = invDetails.invoice;
      expect(inv.total, 20000);
      expect(inv.paidAmount, 0);
      expect(inv.creditAmount, 20000);

      // Verify customer ledger entry was recorded
      final balance = await ledgerRepo.getBalance(customerWithLimit.id);
      expect(balance, Money.fromPounds(200));

      // Verify shift expected cash is unchanged (only opening cash 500 EGP)
      final summary = await shiftService.computeExpectedCash(shiftId);
      expect(summary.expectedCash, 50000);
    });

    test('Partial credit sale: paid_amount splits cash and credit; only cash increases shift cash', () async {
      final cart = buildTestCart(qty: 3, pricePiasters: 10000); // 300.00 EGP total

      // Customer pays 100.00 EGP cash, remaining 200.00 EGP on credit
      final invDetails = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierUser.id,
          shiftId: shiftId,
          paidAmountPiasters: 10000, // 100.00 EGP
          customerId: customerWithLimit.id,
        ),
      );

      final inv = invDetails.invoice;
      expect(inv.total, 30000);
      expect(inv.paidAmount, 10000);
      expect(inv.creditAmount, 20000);

      // Customer ledger receives the credit remainder
      final balance = await ledgerRepo.getBalance(customerWithLimit.id);
      expect(balance, Money.fromPounds(200));

      // Shift expected cash increases by paidAmount (500 + 100 = 600 EGP)
      final summary = await shiftService.computeExpectedCash(shiftId);
      expect(summary.expectedCash, 60000);
    });

    test('Customer required on credit: throws CustomerRequiredForCreditException when customer is null', () async {
      final cart1 = buildTestCart(qty: 1, pricePiasters: 10000);

      // Full credit without customer
      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart1,
            userId: cashierUser.id,
            shiftId: shiftId,
            paidAmountPiasters: 0,
            customerId: null,
          ),
        ),
        throwsA(isA<CustomerRequiredForCreditException>()),
      );

      final cart2 = buildTestCart(qty: 1, pricePiasters: 10000);

      // Partial credit without customer
      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart2,
            userId: cashierUser.id,
            shiftId: shiftId,
            paidAmountPiasters: 5000,
            customerId: null,
          ),
        ),
        throwsA(isA<CustomerRequiredForCreditException>()),
      );
    });

    test('Feature flag check: throws BusinessRuleException when creditSalesEnabled is false', () async {
      await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, false);
      final cart = buildTestCart(qty: 1, pricePiasters: 10000);

      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierUser.id,
            shiftId: shiftId,
            paidAmountPiasters: 0,
            customerId: customerWithLimit.id,
          ),
        ),
        throwsA(
          isA<BusinessRuleException>().having((e) => e.key, 'key', 'credit_sales_disabled'),
        ),
      );
    });

    test('Credit limit policy: policy=block refuses sale exceeding limit unless manager override is approved', () async {
      await settingsRepo.setString(SettingsKeys.creditLimitPolicy, 'block');

      // Attempt credit sale of 600.00 EGP (> 500.00 limit)
      final cart1 = buildTestCart(qty: 6, pricePiasters: 10000);

      // Blocked without override
      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart1,
            userId: cashierUser.id,
            shiftId: shiftId,
            paidAmountPiasters: 0,
            customerId: customerWithLimit.id,
            creditOverrideApproved: false,
          ),
        ),
        throwsA(isA<CreditLimitExceededException>()),
      );

      // Succeeded with manager override
      final cart2 = buildTestCart(qty: 6, pricePiasters: 10000);
      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart2,
          userId: cashierUser.id,
          shiftId: shiftId,
          paidAmountPiasters: 0,
          customerId: customerWithLimit.id,
          creditOverrideApproved: true,
          approverId: managerUser.id,
        ),
      );

      expect(sale.invoice.creditAmount, 60000);
      final balance = await ledgerRepo.getBalance(customerWithLimit.id);
      expect(balance, Money.fromPounds(600));
    });

    test('Return refund split with debt reduction: reduces customer debt before cash refund', () async {
      // 1. Initial credit sale of 400.00 EGP
      final cart = buildTestCart(qty: 4, pricePiasters: 10000);
      final originalSale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierUser.id,
          shiftId: shiftId,
          paidAmountPiasters: 0,
          customerId: customerWithLimit.id,
        ),
      );

      var balance = await ledgerRepo.getBalance(customerWithLimit.id);
      expect(balance, Money.fromPounds(400));

      // 2. Return 2 items (200.00 EGP total) with default split (debt reduction)
      final returnLines = await invoiceRepo.getReturnableLines(originalSale.invoice.id);
      final returnLine = returnLines.first;

      final retDetails = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: originalSale.invoice.id,
          userId: managerUser.id,
          items: [
            ReturnItemInput(
              invoiceItemId: returnLine.originalItem.id,
              qtyMilli: 2000, // 2 items
              restock: true,
            ),
          ],
          // null refundCashPiasters -> defaults to full debt reduction up to balance
        ),
      );

      expect(retDetails.invoice.total, 20000);
      expect(retDetails.invoice.paidAmount, 0); // No cash refund
      expect(retDetails.invoice.creditAmount, 20000); // 200.00 EGP debt reduction

      // Balance reduced from 400.00 to 200.00 EGP
      balance = await ledgerRepo.getBalance(customerWithLimit.id);
      expect(balance, Money.fromPounds(200));

      // Expected cash in shift still unaffected
      final summary = await shiftService.computeExpectedCash(shiftId);
      expect(summary.expectedCash, 50000);
    });

    test('Return refund split: user specifies partial cash refund and debt reduction', () async {
      // 1. Credit sale of 200.00 EGP
      final cart = buildTestCart(qty: 2, pricePiasters: 10000);
      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierUser.id,
          shiftId: shiftId,
          paidAmountPiasters: 0,
          customerId: customerWithLimit.id,
        ),
      );

      // 2. Return 2 items (200.00 EGP): 50.00 EGP cash refund, 150.00 EGP debt reduction
      final returnLines = await invoiceRepo.getReturnableLines(sale.invoice.id);
      final ret = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: managerUser.id,
          items: [
            ReturnItemInput(
              invoiceItemId: returnLines.first.originalItem.id,
              qtyMilli: 2000,
              restock: true,
            ),
          ],
          refundCashPiasters: 5000, // 50.00 EGP cash
        ),
      );

      expect(ret.invoice.total, 20000);
      expect(ret.invoice.paidAmount, 5000); // 50.00 EGP cash
      expect(ret.invoice.creditAmount, 15000); // 150.00 EGP debt reduction

      // Customer balance was 200.00 - 150.00 = 50.00 EGP
      final balance = await ledgerRepo.getBalance(customerWithLimit.id);
      expect(balance, Money.fromPounds(50));

      // Shift cash was 500.00 - 50.00 = 450.00 EGP
      final summary = await shiftService.computeExpectedCash(shiftId);
      expect(summary.expectedCash, 45000);
    });

    test('Return refund split: debt reduction cannot exceed customer existing debt', () async {
      // Customer has 0 balance initially
      final cart = buildTestCart(qty: 2, pricePiasters: 10000);
      // Sale was paid fully in cash
      final cashSale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierUser.id,
          shiftId: shiftId,
          paidAmountPiasters: 20000,
          customerId: customerWithLimit.id,
        ),
      );

      // Customer still has 0 debt
      final balance = await ledgerRepo.getBalance(customerWithLimit.id);
      expect(balance, const Money.zero());

      // Attempting to apply debt reduction of 100.00 EGP on a customer with 0 debt throws
      final returnLines = await invoiceRepo.getReturnableLines(cashSale.invoice.id);
      expect(
        () => invoiceService.createReturn(
          CreateReturnParams(
            originalInvoiceId: cashSale.invoice.id,
            userId: managerUser.id,
            items: [
              ReturnItemInput(
                invoiceItemId: returnLines.first.originalItem.id,
                qtyMilli: 1000,
                restock: true,
              ),
            ],
            refundCashPiasters: 0, // implies 100.00 debt reduction > 0 debt!
          ),
        ),
        throwsA(
          isA<BusinessRuleException>().having((e) => e.key, 'key', 'invalid_debt_reduction'),
        ),
      );
    });
  });
}
