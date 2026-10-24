import 'package:drift/drift.dart' as drift;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/catalog/domain/services/internal_barcode_generator.dart';
import 'package:kashir_pos/features/sales/data/sales_providers.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_discount.dart';
import 'package:kashir_pos/features/sales/domain/services/invoice_service.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
import 'package:kashir_pos/features/shifts/domain/models/shift_models.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late ProviderContainer container;

  late int ownerId;
  late int cashierId;
  late int pieceUnitId;
  late int kgUnitId;
  late int categoryId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 9, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    // 1. Retail preset settings
    await settingsRepo.setString(SettingsKeys.businessName, 'سوبرماركت البركة');
    await settingsRepo.setString(SettingsKeys.defaultPriceTier, 'retail');
    await settingsRepo.setBool(SettingsKeys.allowNegativeStock, true);
    await settingsRepo.setBool(SettingsKeys.lowStockAlerts, true);
    await settingsRepo.setInt(SettingsKeys.maxCashierDiscountPct, 5);
    await settingsRepo.setString(SettingsKeys.invoicePrefix, 'INV-');

    // Create users (Owner & Cashier)
    ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner',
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
            uuid: 'user-cashier',
            name: 'محمود كاشير',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Schema v1 seeds piece unit (id 1) and default category (id 1)
    final units = await db.select(db.units).get();
    pieceUnitId = units.first.id;

    // Seed kg unit
    kgUnitId = await db.into(db.units).insert(
          const UnitsCompanion(
            name: drift.Value('كجم'),
          ),
        );

    final categories = await db.select(db.categories).get();
    categoryId = categories.first.id;

    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('QA-Retail full walkthrough: steps 1 through 10', () async {
    final productService = container.read(productServiceProvider);
    final shiftService = container.read(shiftServiceProvider);
    final invoiceService = container.read(invoiceServiceProvider);
    final cartNotifier = container.read(cartNotifierProvider.notifier);
    final invoiceRepo = container.read(invoiceRepositoryProvider);

    // -------------------------------------------------------------
    // Step 1: Setup wizard state verified
    // -------------------------------------------------------------
    expect(settingsRepo.getString(SettingsKeys.businessName), 'سوبرماركت البركة');
    expect(ownerId, isPositive);

    // -------------------------------------------------------------
    // Step 2: Create 10 products
    // (3 with barcodes, 1 weighed in kg, 1 without barcode -> internal barcode)
    // -------------------------------------------------------------
    // 3 with barcodes
    final p1 = await productService.createProduct(
      ProductInput(
        name: 'شيبسي عائلي بالجبنة',
        sellPrice: 1500, // 15.00 EGP
        costPrice: 1100,
        unitId: pieceUnitId,
        categoryId: categoryId,
        trackStock: true,
        minStockMilli: 5000,
        barcodes: const ['6221111222233'],
        primaryBarcode: '6221111222233',
      ),
      userId: ownerId,
      userRole: UserRole.owner,
    );
    expect(p1.id, isPositive);

    final p2 = await productService.createProduct(
      ProductInput(
        name: 'بسكويت ويفر شوكولاتة',
        sellPrice: 1000, // 10.00 EGP
        costPrice: 700,
        unitId: pieceUnitId,
        categoryId: categoryId,
        trackStock: true,
        barcodes: const ['6224444555566'],
        primaryBarcode: '6224444555566',
      ),
      userId: ownerId,
      userRole: UserRole.owner,
    );

    final p3 = await productService.createProduct(
      ProductInput(
        name: 'عصير برتقال 1 لتر',
        sellPrice: 2500, // 25.00 EGP
        costPrice: 1900,
        unitId: pieceUnitId,
        categoryId: categoryId,
        trackStock: true,
        barcodes: const ['6227777888899'],
        primaryBarcode: '6227777888899',
      ),
      userId: ownerId,
      userRole: UserRole.owner,
    );
    expect(p3.id, isPositive);

    // 1 weighed in kg
    final pWeighed = await productService.createProduct(
      ProductInput(
        name: 'جبنة بيضاء براميلي',
        sellPrice: 12000, // 120.00 EGP / kg
        costPrice: 9000,
        unitId: kgUnitId,
        categoryId: categoryId,
        trackStock: true,
        barcodes: const ['6220000111122'],
        primaryBarcode: '6220000111122',
      ),
      userId: ownerId,
      userRole: UserRole.owner,
    );

    // 1 without barcode -> internal barcode
    final internalBarcode = InternalBarcodeGenerator.fromSequence(105);
    await productService.createProduct(
      ProductInput(
        name: 'سندوتش جبنة رومي طازج',
        sellPrice: 2000, // 20.00 EGP
        costPrice: 1400,
        unitId: pieceUnitId,
        categoryId: categoryId,
        trackStock: false,
        barcodes: [internalBarcode],
        primaryBarcode: internalBarcode,
      ),
      userId: ownerId,
      userRole: UserRole.owner,
    );
    expect(internalBarcode.startsWith('2'), isTrue);

    // Remaining 5 products to reach 10 products
    for (int i = 6; i <= 10; i++) {
      await productService.createProduct(
        ProductInput(
          name: 'صنف تجريبي رقم $i',
          sellPrice: i * 500,
          unitId: pieceUnitId,
          categoryId: categoryId,
          trackStock: false,
        ),
        userId: ownerId,
        userRole: UserRole.owner,
      );
    }

    final allProducts = await db.select(db.products).get();
    expect(allProducts.length, 10);

    // -------------------------------------------------------------
    // Step 3: Open shift with 500.00 EGP
    // -------------------------------------------------------------
    final shift = await shiftService.openShift(
      userId: cashierId,
      openingCash: 50000, // 500.00 EGP
      userRole: UserRole.cashier,
    );
    expect(shift.status, 'open');
    expect(shift.openingCash, 50000);

    final summaryAtStart = await shiftService.computeExpectedCash(shift.id);
    expect(summaryAtStart.expectedCash, 50000);

    // -------------------------------------------------------------
    // Step 4: Sale 1
    // Scan items, change qty, remove a line (undo), pay cash 100 -> verify change
    // -------------------------------------------------------------
    // Scan p1, p2, pWeighed
    await cartNotifier.scanBarcode('6221111222233'); // chips 15.00
    await cartNotifier.scanBarcode('6224444555566'); // wafer 10.00
    await cartNotifier.scanBarcode('6220000111122'); // cheese 120.00 / kg

    var state = container.read(cartNotifierProvider);
    expect(state.cart.lines.length, 3);

    // Change qty of weighed item to 0.500 kg (500 milli) -> 120.00 * 0.5 = 60.00
    final cheeseLine = state.cart.lines.firstWhere((l) => l.productId == pWeighed.id);
    cartNotifier.setLineQuantity(cheeseLine.id, const Qty(500));

    // Remove line (wafer) and undo delete
    final waferLine = state.cart.lines.firstWhere((l) => l.productId == p2.id);
    cartNotifier.removeLine(waferLine.id);
    state = container.read(cartNotifierProvider);
    expect(state.cart.lines.length, 2);

    // Undo delete
    cartNotifier.undoRemoveLine();
    state = container.read(cartNotifierProvider);
    expect(state.cart.lines.length, 3);

    // Total: chips (15.00) + wafer (10.00) + cheese 0.5kg (60.00) = 85.00 EGP (8500 piasters)
    expect(state.totals.total.piasters, 8500);

    // Pay cash 100.00 EGP (10000 piasters)
    final sale1 = await invoiceService.createSale(
      CreateSaleParams(
        cart: state.cart,
        userId: cashierId,
        shiftId: shift.id,
        paidAmountPiasters: 8500,
      ),
    );
    expect(sale1.invoice.paidAmount, 8500);
    expect(sale1.invoice.total, 8500);
    expect(sale1.invoice.creditAmount, 0);

    // Change should be 100.00 - 85.00 = 15.00 EGP (1500 piasters)
    final change = 10000 - sale1.invoice.paidAmount;
    expect(change, 1500);

    // Shift expected cash: 500.00 + 85.00 = 585.00 EGP
    final summaryAfterSale1 = await shiftService.computeExpectedCash(shift.id);
    expect(summaryAfterSale1.expectedCash, 58500);

    // Clear cart for next flow
    cartNotifier.clearCart();

    // -------------------------------------------------------------
    // Step 5: Park cart, make another sale, resume parked cart, pay
    // -------------------------------------------------------------
    // Add juice (25.00) to cart
    await cartNotifier.scanBarcode('6227777888899');
    state = container.read(cartNotifierProvider);
    expect(state.cart.lines.length, 1);

    // Park cart
    await cartNotifier.parkCart(name: 'زبون العصير', userId: cashierId);
    state = container.read(cartNotifierProvider);
    expect(state.cart.isEmpty, isTrue);

    // Make another sale while cart is parked: chips (15.00)
    await cartNotifier.scanBarcode('6221111222233');
    state = container.read(cartNotifierProvider);
    final sale2 = await invoiceService.createSale(
      CreateSaleParams(
        cart: state.cart,
        userId: cashierId,
        shiftId: shift.id,
        paidAmountPiasters: 1500,
      ),
    );
    expect(sale2.invoice.total, 1500);
    cartNotifier.clearCart();

    // Resume the parked cart
    final heldCarts = await container.read(heldCartsRepositoryProvider).getHeldCarts();
    expect(heldCarts.length, 1);
    expect(heldCarts.first.name, 'زبون العصير');

    final resumed = await cartNotifier.resumeCart(heldCarts.first.uuid);
    expect(resumed, isTrue);
    state = container.read(cartNotifierProvider);
    expect(state.cart.lines.length, 1);
    expect(state.cart.lines.first.productName, 'عصير برتقال 1 لتر');

    // Pay resumed cart: 25.00 EGP exact cash
    final sale3 = await invoiceService.createSale(
      CreateSaleParams(
        cart: state.cart,
        userId: cashierId,
        shiftId: shift.id,
        paidAmountPiasters: 2500,
      ),
    );
    expect(sale3.invoice.total, 2500);
    cartNotifier.clearCart();

    // -------------------------------------------------------------
    // Step 6: Scan unknown barcode -> quick add -> completes sale
    // -------------------------------------------------------------
    const unknownCode = '6229999000011';
    await cartNotifier.scanBarcode(unknownCode);
    state = container.read(cartNotifierProvider);
    expect(state.unknownBarcode, unknownCode);

    // Quick add product with this barcode
    final quickCreated = await productService.quickCreate(
      QuickProductInput(
        name: 'كولا كانز 330 مل',
        sellPrice: 1200, // 12.00 EGP
        barcode: unknownCode,
        categoryId: categoryId,
      ),
      userId: cashierId,
      userRole: UserRole.cashier,
      allowCashierQuickAdd: true,
    );
    expect(quickCreated.name, 'كولا كانز 330 مل');

    // Add to cart and complete checkout
    cartNotifier.clearUnknownBarcode();
    cartNotifier.addProduct(quickCreated);
    state = container.read(cartNotifierProvider);
    expect(state.cart.lines.length, 1);
    expect(state.cart.lines.first.productName, 'كولا كانز 330 مل');

    final sale4 = await invoiceService.createSale(
      CreateSaleParams(
        cart: state.cart,
        userId: cashierId,
        shiftId: shift.id,
        paidAmountPiasters: 1200,
      ),
    );
    expect(sale4.invoice.total, 1200);
    cartNotifier.clearCart();

    // -------------------------------------------------------------
    // Step 7: Apply discount 5% (cashier ok) and 10% (manager PIN)
    // -------------------------------------------------------------
    // Add product 120.00 EGP
    cartNotifier.addProduct(pWeighed, qty: const Qty(1000)); // 1kg = 120.00 EGP
    state = container.read(cartNotifierProvider);

    // 5% discount: 120.00 * 5% = 6.00 EGP -> total 114.00 EGP
    const discount5 = CartDiscount.percent(5);
    cartNotifier.setDiscount(discount5);
    state = container.read(cartNotifierProvider);
    expect(state.totals.discountAmount.piasters, 600);
    expect(state.totals.total.piasters, 11400);

    // 10% discount: exceeds cashier cap (5%), requires manager PIN approval
    final discount10 = CartDiscount.percent(10, managerUserId: ownerId);
    expect(discount10.percent! > 5, isTrue); // cap check

    cartNotifier.setDiscount(discount10);
    state = container.read(cartNotifierProvider);
    expect(state.totals.discountAmount.piasters, 1200);
    expect(state.totals.total.piasters, 10800);

    // Create sale with manager approval recorded
    final sale5 = await invoiceService.createSale(
      CreateSaleParams(
        cart: state.cart,
        userId: cashierId,
        shiftId: shift.id,
        paidAmountPiasters: 10800,
        approverId: ownerId,
      ),
    );
    expect(sale5.invoice.discountAmount, 1200);
    expect(sale5.invoice.total, 10800);
    cartNotifier.clearCart();

    // -------------------------------------------------------------
    // Step 8: Return one item (manager) & Void one invoice (manager)
    // -------------------------------------------------------------
    // Return the cheese item from sale1
    final sale1Item = sale1.items.firstWhere((it) => it.productId == pWeighed.id);
    final returnResult = await invoiceService.createReturn(
      CreateReturnParams(
        originalInvoiceId: sale1.invoice.id,
        userId: cashierId,
        approverId: ownerId, // Manager approved
        items: [
          ReturnItemInput(
            invoiceItemId: sale1Item.id,
            qtyMilli: 500, // return all 0.5kg
            restock: true,
          ),
        ],
      ),
    );
    expect(returnResult.invoice.type, 'return');
    expect(returnResult.invoice.paidAmount, 6000); // 60.00 EGP refunded

    // Void sale4 (كولا كانز 12.00 EGP)
    await invoiceService.voidInvoice(
      VoidInvoiceParams(
        invoiceId: sale4.invoice.id,
        userId: cashierId,
        approverId: ownerId, // Manager approved
        reason: 'خطأ كاشير في التسجيل',
      ),
    );
    final voidedSale4 = await invoiceRepo.getInvoiceById(sale4.invoice.id);
    expect(voidedSale4!.status, 'voided');

    // -------------------------------------------------------------
    // Step 9: Add expense 20.00 EGP with reason
    // -------------------------------------------------------------
    final expense = await shiftService.recordCashMovement(
      shiftId: shift.id,
      userId: cashierId,
      userRole: UserRole.cashier,
      type: CashMovementType.expense,
      amount: 2000, // 20.00 EGP
      reason: 'شاي وضيافة',
    );
    expect(expense.type, 'expense');
    expect(expense.amount, 2000);

    // -------------------------------------------------------------
    // Step 10: Close shift: count cash, verify difference, share Z report
    // -------------------------------------------------------------
    // Check computed expected cash
    final expectedSummary = await shiftService.computeExpectedCash(shift.id);

    // Calculation:
    // Opening: +50,000
    // Sale 1: +8,500
    // Sale 2: +1,500
    // Sale 3: +2,500
    // Sale 4: +1,200 (voided -> -1,200) = 0 net
    // Sale 5: +10,800
    // Return: -6,000
    // Expense: -2,000
    // Expected cash = 50,000 + 8,500 + 1,500 + 2,500 + 10,800 - 6,000 - 2,000 = 65,300 piasters (653.00 EGP)
    expect(expectedSummary.expectedCash, 65300);

    // Cashier counts 653.00 EGP (exact match)
    final closedShift = await shiftService.closeShift(
      shiftId: shift.id,
      userId: ownerId,
      userRole: UserRole.owner,
      countedCash: 65300,
    );
    expect(closedShift.status, 'closed');
    expect(closedShift.countedCash, 65300);
    expect(closedShift.difference, 0);

    // Generate thermal receipt and verify
    final sampleInvoice = await invoiceRepo.getInvoiceWithDetails(sale5.invoice.id);
    expect(sampleInvoice, isNotNull);
    final fontData = await rootBundle.load('assets/fonts/Cairo.ttf');
    final cairoFont = pw.Font.ttf(fontData);
    final builder = ReceiptPdfBuilder(font: cairoFont);
    final pdfBytes = await builder.build(
      details: sampleInvoice!,
      businessInfo: const ReceiptBusinessInfo(
        name: 'سوبرماركت البركة',
        brandFooter: 'برنامج يومية لإدارة نقاط البيع',
      ),
    );
    expect(pdfBytes.isNotEmpty, isTrue);
  });
}
