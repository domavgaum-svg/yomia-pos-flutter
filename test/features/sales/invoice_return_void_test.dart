import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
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

  late User ownerUser;
  late User cashierUser;
  late Shift activeShift;
  late Product prodA;
  late Product prodB;
  late Unit pieceUnit;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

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
    stockRepo = StockRepository(db: db);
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
    );

    // Create owner
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner',
            name: 'صاحب المتجر',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 100,
            failedAttempts: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    // Create cashier
    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier',
            name: 'كاشير 1',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 100,
            failedAttempts: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(cashierId))).getSingle();

    // Open active shift
    activeShift = await shiftService.openShift(
      userId: ownerUser.id,
      userRole: UserRole.owner,
      openingCash: 100000,
    );

    // Seed units and products
    pieceUnit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();

    final prodAId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-A',
            name: 'منتج أ',
            nameSearch: 'منتج أ',
            unitId: pieceUnit.id,
            sellPrice: 5000, // 50.00 EGP
            costPrice: const drift.Value(3000), // 30.00 EGP cost
            trackStock: const drift.Value(true),
            minStockMilli: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    prodA = await (db.select(db.products)..where((p) => p.id.equals(prodAId))).getSingle();

    final prodBId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-B',
            name: 'منتج ب',
            nameSearch: 'منتج ب',
            unitId: pieceUnit.id,
            sellPrice: 3000, // 30.00 EGP
            costPrice: const drift.Value(1800), // 18.00 EGP cost
            trackStock: const drift.Value(true),
            minStockMilli: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    prodB = await (db.select(db.products)..where((p) => p.id.equals(prodBId))).getSingle();

    // Add initial stock (10 pieces each)
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: 'init-stock-A',
            productId: prodA.id,
            qtyMilli: 10000,
            type: 'opening',
            unitCost: const drift.Value(3000),
            userId: ownerUser.id,
            createdAt: clock.now(),
          ),
        );
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: 'init-stock-B',
            productId: prodB.id,
            qtyMilli: 10000,
            type: 'opening',
            unitCost: const drift.Value(1800),
            userId: ownerUser.id,
            createdAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('F5 Return proration numeric fixtures', () {
    test('F5 scenario: A 2x50=100, B 1x30=30, subtotal 130, discount 10%=13, total 117', () async {
      // 1. Create original sale
      // Cart: 2 x A, 1 x B, 10% cart discount (13.00 EGP = 1300 piasters)
      final cart = Cart(
        id: 'cart-f5',
        lines: [
          CartLine(
            id: 'line-A',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(2000),
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
          CartLine(
            id: 'line-B',
            productId: prodB.id,
            productName: prodB.name,
            unitName: 'قطعة',
            qty: const Qty(1000),
            unitPrice: const Money(3000),
            unitCost: const Money(1800),
          ),
        ],
        discount: const CartDiscount.amount(Money(1300)),
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 11700,
        ),
      );

      expect(sale.invoice.subtotal, 13000);
      expect(sale.invoice.discountAmount, 1300);
      expect(sale.invoice.total, 11700);
      expect(sale.invoice.paidAmount, 11700);

      // Verify stock deducted
      expect(await stockRepo.getCurrentStock(prodA.id), 8000);
      expect(await stockRepo.getCurrentStock(prodB.id), 9000);

      final itemA = sale.items.firstWhere((i) => i.productId == prodA.id);
      final itemB = sale.items.firstWhere((i) => i.productId == prodB.id);

      // 2. Return 1 × A: value before discount = 50.00; discount share = 5.00 -> return value 45.00
      final return1 = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: ownerUser.id,
          items: [
            ReturnItemInput(
              invoiceItemId: itemA.id,
              qtyMilli: 1000,
              restock: true,
            ),
          ],
        ),
      );

      expect(return1.invoice.number, startsWith('R-'));
      expect(return1.invoice.subtotal, 5000); // 50.00 EGP
      expect(return1.invoice.discountAmount, 500); // 5.00 EGP
      expect(return1.invoice.total, 4500); // 45.00 EGP
      expect(return1.invoice.paidAmount, 4500);
      expect(return1.invoice.creditAmount, 0);

      // Stock of A restored by 1
      expect(await stockRepo.getCurrentStock(prodA.id), 9000);

      // 3. Return 1 × A again -> allowed (total returned 2 = sold 2).
      // Returning remaining items: 1 x A and 1 x B
      // Total return of everything remaining should total 117.00 - 45.00 = 72.00 exact!
      final return2 = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: ownerUser.id,
          items: [
            ReturnItemInput(
              invoiceItemId: itemA.id,
              qtyMilli: 1000,
              restock: true,
            ),
            ReturnItemInput(
              invoiceItemId: itemB.id,
              qtyMilli: 1000,
              restock: true,
            ),
          ],
        ),
      );

      // 1 x A refund = 45.00, 1 x B refund = 27.00 -> total = 72.00
      expect(return2.invoice.total, 7200);
      expect(return1.invoice.total + return2.invoice.total, 11700);

      // Stock restored to original 10 for both
      expect(await stockRepo.getCurrentStock(prodA.id), 10000);
      expect(await stockRepo.getCurrentStock(prodB.id), 10000);

      // 4. A third unit of A -> ReturnExceedsSoldException
      expect(
        () => invoiceService.createReturn(
          CreateReturnParams(
            originalInvoiceId: sale.invoice.id,
            userId: ownerUser.id,
            items: [
              ReturnItemInput(
                invoiceItemId: itemA.id,
                qtyMilli: 1000,
              ),
            ],
          ),
        ),
        throwsA(isA<ReturnExceedsSoldException>()),
      );
    });
  });

  group('Void Invoice tests', () {
    test('Voids completed sale invoice in open shift, restores stock, logs audit', () async {
      final cart = Cart(
        id: 'cart-void-1',
        lines: [
          CartLine(
            id: 'line-v1',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(2000),
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
        ],
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 10000,
        ),
      );

      expect(await stockRepo.getCurrentStock(prodA.id), 8000);

      await invoiceService.voidInvoice(
        VoidInvoiceParams(
          invoiceId: sale.invoice.id,
          userId: ownerUser.id,
          reason: 'خطأ في الحساب بالكامل',
        ),
      );

      // Invoice status updated
      final updated = await invoiceRepo.getInvoiceById(sale.invoice.id);
      expect(updated!.status, 'voided');
      expect(updated.voidReason, 'خطأ في الحساب بالكامل');
      expect(updated.voidedBy, ownerUser.id);
      expect(updated.voidedAt, isNotNull);

      // Stock restored to 10000
      expect(await stockRepo.getCurrentStock(prodA.id), 10000);

      // Cannot void already voided invoice
      expect(
        () => invoiceService.voidInvoice(
          VoidInvoiceParams(
            invoiceId: sale.invoice.id,
            userId: ownerUser.id,
            reason: 'مرة أخرى',
          ),
        ),
        throwsA(isA<BusinessRuleException>()),
      );
    });

    test('Voiding credit invoice reverses customer debt in ledger', () async {
      // Create customer
      final custId = await db.into(db.customers).insert(
            CustomersCompanion.insert(
              uuid: 'cust-void',
              name: 'عميل آجل للإلغاء',
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );

      final cart = Cart(
        id: 'cart-void-credit',
        lines: [
          CartLine(
            id: 'line-vc',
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

      // Full credit
      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          customerId: custId,
          paidAmountPiasters: 0,
        ),
      );

      expect(await invoiceRepo.getCustomerBalance(custId), 5000);

      // Void invoice
      await invoiceService.voidInvoice(
        VoidInvoiceParams(
          invoiceId: sale.invoice.id,
          userId: ownerUser.id,
          reason: 'إلغاء بيع آجل',
        ),
      );

      // Customer balance returns to 0
      expect(await invoiceRepo.getCustomerBalance(custId), 0);

      final ledgerEntries = await (db.select(db.customerLedger)
            ..where((t) => t.customerId.equals(custId)))
          .get();
      expect(ledgerEntries.length, 2);
      expect(ledgerEntries[1].type, 'void');
      expect(ledgerEntries[1].amount, -5000);
    });

    test('Void is blocked when invoice shift is closed', () async {
      final cart = Cart(
        id: 'cart-shift-closed',
        lines: [
          CartLine(
            id: 'line-sc',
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

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 5000,
        ),
      );

      // Close shift
      await shiftService.closeShift(
        shiftId: activeShift.id,
        userId: ownerUser.id,
        userRole: UserRole.owner,
        countedCash: 105000,
      );

      // Open a new shift
      await shiftService.openShift(
        userId: ownerUser.id,
        userRole: UserRole.owner,
        openingCash: 100000,
      );

      // Attempt void on invoice from previous closed shift -> BLOCKED
      expect(
        () => invoiceService.voidInvoice(
          VoidInvoiceParams(
            invoiceId: sale.invoice.id,
            userId: ownerUser.id,
            reason: 'محاولة إلغاء بعد إغلاق الوردية',
          ),
        ),
        throwsA(isA<VoidShiftClosedException>()),
      );
    });

    test('Void is blocked when returns already exist for invoice', () async {
      final cart = Cart(
        id: 'cart-has-return',
        lines: [
          CartLine(
            id: 'line-hr',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(2000),
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
        ],
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 10000,
        ),
      );

      final item = sale.items.first;

      // Create return of 1 item
      await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: ownerUser.id,
          items: [
            ReturnItemInput(invoiceItemId: item.id, qtyMilli: 1000),
          ],
        ),
      );

      // Attempt void -> CannotVoidWithReturnsException
      expect(
        () => invoiceService.voidInvoice(
          VoidInvoiceParams(
            invoiceId: sale.invoice.id,
            userId: ownerUser.id,
            reason: 'محاولة إلغاء بعد المرتجع',
          ),
        ),
        throwsA(isA<CannotVoidWithReturnsException>()),
      );
    });

    test('Cashier without manager approval is blocked from void and return', () async {
      final cart = Cart(
        id: 'cart-perm',
        lines: [
          CartLine(
            id: 'line-perm',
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

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 5000,
        ),
      );

      // Cashier void without approverId -> PermissionDeniedException
      expect(
        () => invoiceService.voidInvoice(
          VoidInvoiceParams(
            invoiceId: sale.invoice.id,
            userId: cashierUser.id,
            reason: 'إلغاء من كاشير',
          ),
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      // Cashier void with owner approval -> SUCCESS
      await invoiceService.voidInvoice(
        VoidInvoiceParams(
          invoiceId: sale.invoice.id,
          userId: cashierUser.id,
          approverId: ownerUser.id,
          reason: 'موافقة المالك على الإلغاء',
        ),
      );

      final updated = await invoiceRepo.getInvoiceById(sale.invoice.id);
      expect(updated!.status, 'voided');
    });
  });

  group('Returns business rules', () {
    test('Return after original shift is closed is ALLOWED and affects current shift', () async {
      final cart = Cart(
        id: 'cart-ret-shift',
        lines: [
          CartLine(
            id: 'line-rs',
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

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 5000,
        ),
      );

      // Close shift 1
      await shiftService.closeShift(
        shiftId: activeShift.id,
        userId: ownerUser.id,
        userRole: UserRole.owner,
        countedCash: 105000,
      );

      // Open shift 2
      final shift2 = await shiftService.openShift(
        userId: ownerUser.id,
        userRole: UserRole.owner,
        openingCash: 100000,
      );

      // Return against sale from shift 1 in shift 2 -> ALLOWED
      final ret = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: ownerUser.id,
          items: [
            ReturnItemInput(
              invoiceItemId: sale.items.first.id,
              qtyMilli: 1000,
            ),
          ],
        ),
      );

      expect(ret.invoice.shiftId, shift2.id);
      expect(ret.invoice.paidAmount, 5000);

      // Shift 2 expected cash is reduced by return refund (100000 opening - 5000 refund = 95000)
      final summary = await shiftService.computeExpectedCash(shift2.id);
      expect(summary.expectedCash, 95000);
      expect(summary.cashReturnsTotal, 5000);
    });

    test('Return with restock = false does not increment stock', () async {
      final cart = Cart(
        id: 'cart-damaged',
        lines: [
          CartLine(
            id: 'line-dam',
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

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 5000,
        ),
      );

      expect(await stockRepo.getCurrentStock(prodA.id), 9000);

      // Return damaged item without restocking
      await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: ownerUser.id,
          items: [
            ReturnItemInput(
              invoiceItemId: sale.items.first.id,
              qtyMilli: 1000,
              restock: false, // Damaged, do not restock
            ),
          ],
        ),
      );

      // Stock remains 9000 (not restored)
      expect(await stockRepo.getCurrentStock(prodA.id), 9000);
    });

    test('Return for credit sale defaults to debt reduction', () async {
      final custId = await db.into(db.customers).insert(
            CustomersCompanion.insert(
              uuid: 'cust-ret-debt',
              name: 'عميل آجل للمرتجع',
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );

      final cart = Cart(
        id: 'cart-credit-ret',
        lines: [
          CartLine(
            id: 'line-cr-ret',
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

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShift.id,
          customerId: custId,
          paidAmountPiasters: 0,
        ),
      );

      expect(await invoiceRepo.getCustomerBalance(custId), 5000);

      final ret = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: ownerUser.id,
          items: [
            ReturnItemInput(
              invoiceItemId: sale.items.first.id,
              qtyMilli: 1000,
            ),
          ],
        ),
      );

      // Full debt reduction: paid = 0, credit = 5000
      expect(ret.invoice.paidAmount, 0);
      expect(ret.invoice.creditAmount, 5000);
      expect(await invoiceRepo.getCustomerBalance(custId), 0);
    });
  });
}
