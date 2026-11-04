import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_repository.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/uuid_generator.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/catalog/domain/services/product_service.dart';
import 'package:kashir_pos/features/customers/data/customer_repository.dart';
import 'package:kashir_pos/features/customers/data/ledger_repository.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_service.dart';
import 'package:kashir_pos/features/customers/domain/services/ledger_service.dart';
import 'package:kashir_pos/features/sales/data/invoice_repository.dart';
import 'package:kashir_pos/features/sales/domain/models/cart.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/domain/services/cart_calculator.dart';
import 'package:kashir_pos/features/sales/domain/services/invoice_service.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late ProductRepository productRepo;
  late ProductService productService;
  late CustomerRepository customerRepo;
  late LedgerRepository ledgerRepo;
  late CustomerService customerService;
  late LedgerService ledgerService;
  late InvoiceRepository invoiceRepo;
  late StockRepository stockRepo;
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late SettingsRepository settingsRepo;
  late CounterService counterService;
  late InvoiceService invoiceService;

  late User ownerUser;
  late int defaultUnitId;
  late int activeShiftId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 10, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    productRepo = ProductRepository(db: db, clock: clock);
    productService = ProductService(
      productRepository: productRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
    );

    customerRepo = CustomerRepository(db: db, clock: clock);
    ledgerRepo = LedgerRepository(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db);

    customerService = CustomerService(
      customerRepository: customerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );

    ledgerService = LedgerService(
      ledgerRepository: ledgerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
      db: db,
      clock: clock,
    );

    shiftRepo = ShiftRepository(db: db);
    counterService = CounterService(db);
    stockRepo = StockRepository(db: db, clock: clock);

    shiftService = ShiftService(
      db: db,
      shiftRepo: shiftRepo,
      settingsRepo: settingsRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
      clock: clock,
      uuidGenerator: const UuidGenerator(),
    );

    invoiceRepo = InvoiceRepository(db: db);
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

    // Insert owner user
    final ownerUserId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner-uuid',
            name: 'مالك النظام',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3]),
            pinSalt: Uint8List.fromList([4, 5, 6]),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(ownerUserId))).getSingle();

    final units = await db.select(db.units).get();
    defaultUnitId = units.first.id;

    final shift = await shiftService.openShift(
      userId: ownerUser.id,
      openingCash: 50000,
      userRole: UserRole.owner,
    );
    activeShiftId = shift.id;

    // Enable wholesale mode, customers, and credit sales in settings
    await settingsRepo.setBool(SettingsKeys.customersEnabled, true);
    await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, true);
    await settingsRepo.setString(SettingsKeys.defaultPriceTier, 'wholesale');
  });

  tearDown(() async {
    await db.close();
  });

  group('Wholesale Invoice Creation & Package Lines', () {
    test('Creates wholesale invoice with packages and customer credit', () async {
      // 1. Create a customer with 0 balance
      final cust = await customerService.createCustomer(
        CustomerInput(
          name: 'سوبر ماركت الأمانة',
          phone: '01012345678',
          creditLimit: Money.fromPounds(10000), // 10,000 EGP limit
        ),
        operator: ownerUser,
      );

      // 2. Create product with carton package and initial stock
      final prod = await productService.createProduct(
        ProductInput(
          name: 'زيت ذرة عافية 800 مل',
          unitId: defaultUnitId,
          sellPrice: 7500, // 75.00 EGP retail
          wholesalePrice: 7000, // 70.00 EGP wholesale
          costPrice: 6000, // 60.00 EGP cost
          trackStock: true,
          openingStockMilli: 240000, // 240 bottles in stock
          packages: const [
            ProductPackageInput(
              name: 'كرتونة 12 زجاجة',
              factorMilli: 12000,
              sellPrice: 88000, // 880.00 EGP retail carton
              wholesalePrice: 82000, // 820.00 EGP wholesale carton
              barcode: '6221000998877',
            ),
          ],
        ),
        userId: ownerUser.id,
      );

      final pkg = prod.packages.first;

      // 3. Prepare wholesale invoice cart: 10 cartons on credit
      final cartLine = CartLine(
        id: 'line-carton-1',
        productId: prod.id,
        productName: prod.name,
        unitName: pkg.name,
        unitPrice: pkg.wholesalePrice != null ? Money(pkg.wholesalePrice!) : const Money(82000),
        unitCost: const Money(72000), // 60.00 * 12 = 720.00 EGP
        qty: const Qty(10000), // 10 cartons
        packageId: pkg.id,
        packageFactorMilli: pkg.factorMilli,
        note: 'تسليم المخزن الرئيسي',
      );

      final cart = Cart(
        id: 'inv-wholesale-1',
        lines: [cartLine],
        createdAt: clock.now(),
        customerId: cust.id,
      );

      const calculator = CartCalculator();
      final totals = calculator.computeCart(cart);
      expect(totals.total.piasters, 820000); // 10 * 820.00 = 8,200.00 EGP

      // 4. Create sale on credit (paid = 0, credit = 8,200.00 EGP)
      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShiftId,
          paidAmountPiasters: 0,
          customerId: cust.id,
          note: 'فاتورة توريد جملة - سائق الأمانة',
        ),
      );

      expect(sale.invoice.paidAmount, 0);
      expect(sale.invoice.creditAmount, 820000);
      expect(sale.invoice.note, 'فاتورة توريد جملة - سائق الأمانة');
      expect(sale.items.length, 1);

      final soldItem = sale.items.first;
      expect(soldItem.qtyMilli, 10000); // 10 cartons
      expect(soldItem.baseQtyMilli, 120000); // 10 * 12 = 120 bottles

      // 5. Verify stock deduction in base units
      final updatedProd = await productRepo.getProductById(prod.id);
      expect(updatedProd!.stockMilli, 120000); // 240 - 120 = 120 bottles remaining

      // 6. Verify customer ledger
      final balance = await ledgerService.getBalance(cust.id);
      expect(balance.piasters, 820000); // Owes 8,200.00 EGP
    });

    test('Creates partial wholesale sale with customer balance and notes', () async {
      final cust = await customerService.createCustomer(
        CustomerInput(
          name: 'هايبر ماركت النصر',
          creditLimit: Money.fromPounds(5000),
        ),
        operator: ownerUser,
      );

      final prod = await productService.createProduct(
        const ProductInput(
          name: 'شاي كينيا فاخر 250 جم',
          unitId: 1,
          sellPrice: 4500,
          wholesalePrice: 4000,
          costPrice: 3200,
          trackStock: true,
          openingStockMilli: 100000,
        ),
        userId: ownerUser.id,
      );

      // Cart: 20 pieces @ 40.00 wholesale = 800.00 EGP
      final line = CartLine(
        id: 'line-tea-1',
        productId: prod.id,
        productName: prod.name,
        unitName: 'قطعة',
        unitPrice: const Money(4000),
        unitCost: const Money(3200),
        qty: const Qty(20000), // 20 units
      );

      final cart = Cart(
        id: 'inv-wholesale-partial',
        lines: [line],
        createdAt: clock.now(),
        customerId: cust.id,
      );

      // Partial payment: 800.00 total, paid 300.00 cash, 500.00 credit
      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShiftId,
          paidAmountPiasters: 30000,
          customerId: cust.id,
          note: 'دفعة نقدية مع الفاتورة والباقي خلال أسبوع',
        ),
      );

      expect(sale.invoice.total, 80000);
      expect(sale.invoice.paidAmount, 30000);
      expect(sale.invoice.creditAmount, 50000);

      final balance = await ledgerService.getBalance(cust.id);
      expect(balance.piasters, 50000); // 500.00 EGP debt
    });

    test('Audit log records price override when wholesale price is edited at sale', () async {
      final prod = await productService.createProduct(
        const ProductInput(
          name: 'سكر أبيض نقي 1 كجم',
          unitId: 1,
          sellPrice: 3500,
          wholesalePrice: 3200,
          costPrice: 2800,
          trackStock: true,
          openingStockMilli: 50000,
        ),
        userId: ownerUser.id,
      );

      // Unit price edited from 32.00 to 30.00 EGP
      final line = CartLine(
        id: 'line-sugar-override',
        productId: prod.id,
        productName: prod.name,
        unitName: 'قطعة',
        unitPrice: const Money(3000), // Override!
        unitCost: const Money(2800),
        qty: const Qty(10000),
      );

      final cart = Cart(
        id: 'cart-override-1',
        lines: [line],
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShiftId,
          paidAmountPiasters: 30000,
        ),
      );

      expect(sale.items.first.unitPrice, 3000);

      // Verify audit logged
      final auditRepo = AuditRepository(db);
      final logs = await auditRepo.getLogs(action: 'invoice.price_override');
      expect(logs.isNotEmpty, isTrue);
      final rawDetails = logs.first.details;
      final parsed = rawDetails != null ? jsonDecode(rawDetails) as Map<String, dynamic> : null;
      expect(parsed?['productId'], prod.id);
      expect(parsed?['overridePrice'], 3000);
    });
  });

  group('A4 PDF Invoice Generation with Previous & New Balance', () {
    test('Builds A4 format invoice with customer, previous balance, and notes', () async {
      // 1. Create customer
      final cust = await customerService.createCustomer(
        const CustomerInput(
          name: 'مؤسسة التوفيق للتجارة',
          phone: '01234567890',
        ),
        operator: ownerUser,
      );

      // 2. Create product & sale
      final prod = await productService.createProduct(
        const ProductInput(
          name: 'صابون غسيل أطباق 1 لتر',
          unitId: 1,
          sellPrice: 4000,
          wholesalePrice: 3500,
          costPrice: 2500,
          trackStock: false,
        ),
        userId: ownerUser.id,
      );

      final cart = Cart(
        id: 'cart-a4-pdf',
        lines: [
          CartLine(
            id: 'line-1',
            productId: prod.id,
            productName: prod.name,
            unitName: 'زجاجة',
            unitPrice: const Money(3500),
            unitCost: const Money(2500),
            qty: const Qty(50000), // 50 bottles = 1750.00 EGP
          ),
        ],
        createdAt: clock.now(),
        customerId: cust.id,
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUser.id,
          shiftId: activeShiftId,
          paidAmountPiasters: 75000, // 750.00 cash, 1000.00 credit
          customerId: cust.id,
          note: 'تسليم مخزن فرع المنصورة',
        ),
      );

      // 3. Test PDF generation in A4 layout
      final fontFile = File('assets/fonts/Cairo.ttf');
      final pw.Font font = fontFile.existsSync()
          ? pw.Font.ttf(fontFile.readAsBytesSync().buffer.asByteData())
          : pw.Font.helvetica();
      final builder = ReceiptPdfBuilder(font: font);
      final bytes = await builder.build(
        details: sale,
        businessInfo: const ReceiptBusinessInfo(
          name: 'شركة الوادي لتجارة الجملة',
          phone: '0223456789',
          address: 'المنطقة الصناعية، القاهرة',
        ),
        layout: ReceiptLayout.a4,
        previousBalancePiasters: 250000, // 2,500.00 EGP previous debt
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
    });
  });
}
