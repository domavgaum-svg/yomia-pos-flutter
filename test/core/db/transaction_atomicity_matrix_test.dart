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
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';
import 'package:kashir_pos/features/stock/data/stock_count_repository.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';
import 'package:kashir_pos/features/stock/domain/models/stock_count_models.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_count_service.dart';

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
  late StockCountRepository stockCountRepo;
  late StockCountService stockCountService;

  late User ownerUser;
  late User cashierUser;
  late Shift activeShift;
  late Product prodA;
  late Product prodB;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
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
      permissionService: const PermissionService(),
      clock: clock,
      uuidGenerator: const UuidGenerator(),
    );

    stockCountRepo = StockCountRepository(db: db, auditService: auditService, clock: clock);
    stockCountService = StockCountService(
      countRepo: stockCountRepo,
      counterService: counterService,
      permissionService: const PermissionService(),
      clock: clock,
    );

    // Users
    final oId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner-atom',
            name: 'صاحب المحل',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(oId))).getSingle();

    final cId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-csh-atom',
            name: 'كاشير المحل',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(cId))).getSingle();

    final units = await db.select(db.units).get();
    final unitPiece = units.first;

    // Products
    final pAId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-A-atom',
            name: 'منتج أ',
            nameSearch: 'منتج أ',
            unitId: unitPiece.id,
            sellPrice: 5000,
            costPrice: const Value(3000),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    prodA = await (db.select(db.products)..where((p) => p.id.equals(pAId))).getSingle();

    final pBId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-B-atom',
            name: 'منتج ب',
            nameSearch: 'منتج ب',
            unitId: unitPiece.id,
            sellPrice: 3000,
            costPrice: const Value(2000),
            trackStock: const Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    prodB = await (db.select(db.products)..where((p) => p.id.equals(pBId))).getSingle();

    // Initial stock: 10 pieces for prodA and prodB
    await stockRepo.recordMovement(
      productId: prodA.id,
      qtyMilli: 10000,
      type: 'opening',
      userId: ownerUser.id,
    );
    await stockRepo.recordMovement(
      productId: prodB.id,
      qtyMilli: 10000,
      type: 'opening',
      userId: ownerUser.id,
    );

    // Open shift
    activeShift = await shiftService.openShift(
      userId: cashierUser.id,
      openingCash: 50000,
      userRole: UserRole.cashier,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Step 6.1 — Transaction Atomicity Matrix (docs/06 §4)', () {
    test('createSale atomicity: validation or write failure rolls back all tables leaving 0 dirty rows', () async {
      final initialInvoicesCount = (await db.select(db.invoices).get()).length;
      final initialItemsCount = (await db.select(db.invoiceItems).get()).length;
      final initialMovementsCount = (await db.select(db.stockMovements).get()).length;
      final initialLedgerCount = (await db.select(db.customerLedger).get()).length;

      // Cart requesting more stock than available (prodA has 10, request 15)
      final cart = Cart(
        id: 'cart-atomicity-sale-fail',
        lines: [
          CartLine(
            id: 'line-atom-1',
            productId: prodA.id,
            productName: prodA.name,
            unitName: 'قطعة',
            qty: const Qty(15000), // Exceeds available stock 10000
            unitPrice: const Money(5000),
            unitCost: const Money(3000),
          ),
        ],
        createdAt: clock.now(),
      );

      expect(
        () => invoiceService.createSale(
          CreateSaleParams(
            cart: cart,
            userId: cashierUser.id,
            shiftId: activeShift.id,
            paidAmountPiasters: 75000,
          ),
        ),
        throwsA(isA<InsufficientStockException>()),
      );

      // Verify ZERO rows added across all tables
      expect((await db.select(db.invoices).get()).length, equals(initialInvoicesCount));
      expect((await db.select(db.invoiceItems).get()).length, equals(initialItemsCount));
      expect((await db.select(db.stockMovements).get()).length, equals(initialMovementsCount));
      expect((await db.select(db.customerLedger).get()).length, equals(initialLedgerCount));
    });

    test('createReturn atomicity: duplicate return items exceeding remaining quantity fail without creating records', () async {
      // Create valid sale of 2 items
      final cart = Cart(
        id: 'cart-atomicity-ret-base',
        lines: [
          CartLine(
            id: 'line-ret-base',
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
          userId: cashierUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 10000,
        ),
      );

      final preInvoices = (await db.select(db.invoices).get()).length;
      final preMovements = (await db.select(db.stockMovements).get()).length;

      // Attempt to return 3 items (> 2 sold)
      expect(
        () => invoiceService.createReturn(
          CreateReturnParams(
            originalInvoiceId: sale.invoice.id,
            userId: ownerUser.id,
            items: [
              ReturnItemInput(
                invoiceItemId: sale.items.first.id,
                qtyMilli: 3000,
              ),
            ],
          ),
        ),
        throwsA(isA<ReturnExceedsSoldException>()),
      );

      // Verify no return invoice or movement was created
      expect((await db.select(db.invoices).get()).length, equals(preInvoices));
      expect((await db.select(db.stockMovements).get()).length, equals(preMovements));
    });

    test('voidInvoice atomicity: attempting void on already voided invoice throws without duplicating reversals', () async {
      final cart = Cart(
        id: 'cart-atomicity-void',
        lines: [
          CartLine(
            id: 'line-void-atom',
            productId: prodB.id,
            productName: prodB.name,
            unitName: 'قطعة',
            qty: const Qty(1000),
            unitPrice: const Money(3000),
            unitCost: const Money(2000),
          ),
        ],
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: cashierUser.id,
          shiftId: activeShift.id,
          paidAmountPiasters: 3000,
        ),
      );

      // First void succeeds
      await invoiceService.voidInvoice(
        VoidInvoiceParams(
          invoiceId: sale.invoice.id,
          userId: ownerUser.id,
          reason: 'خطأ في عملية البيع',
        ),
      );

      final movementsAfterVoid = (await db.select(db.stockMovements).get()).length;

      // Second void attempt fails
      expect(
        () => invoiceService.voidInvoice(
          VoidInvoiceParams(
            invoiceId: sale.invoice.id,
            userId: ownerUser.id,
            reason: 'إلغاء مكرر',
          ),
        ),
        throwsA(isA<AppException>()),
      );

      // Verify no extra movements or records created
      expect((await db.select(db.stockMovements).get()).length, equals(movementsAfterVoid));
    });

    test('closeShift atomicity: closing an already closed shift throws without modifying expected cash or audit', () async {
      final summary = await shiftService.computeExpectedCash(activeShift.id);
      final closed = await shiftService.closeShift(
        shiftId: activeShift.id,
        countedCash: summary.expectedCash,
        userId: cashierUser.id,
        userRole: UserRole.cashier,
      );

      expect(closed.status, equals('closed'));

      // Attempt second close
      expect(
        () => shiftService.closeShift(
          shiftId: activeShift.id,
          countedCash: summary.expectedCash,
          userId: cashierUser.id,
          userRole: UserRole.cashier,
        ),
        throwsA(isA<BusinessRuleException>()),
      );

      // Status remains closed and values are untouched
      final freshShift = await (db.select(db.shifts)..where((s) => s.id.equals(activeShift.id))).getSingle();
      expect(freshShift.status, equals('closed'));
      expect(freshShift.countedCash, equals(summary.expectedCash));
    });

    test('confirmCount atomicity: confirming count with invalid status throws without applying stock adjustments', () async {
      // Start a stock count
      final count = await stockCountService.startCount(
        userId: ownerUser.id,
        userRole: UserRole.owner,
        scope: StockCountScope.partial,
      );

      final movementsBefore = (await db.select(db.stockMovements).get()).length;

      await stockCountService.recordItemCount(
        countId: count.id,
        productId: prodA.id,
        countedQtyMilli: 12000, // +2 pieces surplus
      );

      // Confirm count
      await stockCountService.confirmCount(
        countId: count.id,
        userId: ownerUser.id,
        userRole: UserRole.owner,
        uncountedPolicy: UncountedPolicy.keep,
      );

      final movementsAfterFirst = (await db.select(db.stockMovements).get()).length;
      expect(movementsAfterFirst, greaterThan(movementsBefore));

      // Attempting to confirm a second time must fail
      expect(
        () => stockCountService.confirmCount(
          countId: count.id,
          userId: ownerUser.id,
          userRole: UserRole.owner,
          uncountedPolicy: UncountedPolicy.keep,
        ),
        throwsA(anyOf(isA<AppException>(), isA<StateError>())),
      );

      // No new adjustment movements added on failed second confirm
      expect((await db.select(db.stockMovements).get()).length, equals(movementsAfterFirst));
    });
  });
}
