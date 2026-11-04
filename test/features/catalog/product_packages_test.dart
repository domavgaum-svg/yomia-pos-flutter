import 'dart:typed_data';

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
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/catalog/domain/services/product_service.dart';
import 'package:kashir_pos/features/sales/data/invoice_repository.dart';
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
  late AuditService auditService;
  late ProductRepository productRepo;
  late ProductService productService;
  late InvoiceRepository invoiceRepo;
  late StockRepository stockRepo;
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late SettingsRepository settingsRepo;
  late CounterService counterService;
  late InvoiceService invoiceService;

  late int ownerUserId;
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
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setString(SettingsKeys.invoicePrefix, 'INV-');
    await settingsRepo.setBool(SettingsKeys.allowNegativeStock, false);
    await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, true);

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

    // Insert owner user
    ownerUserId = await db.into(db.users).insert(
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

    // Default unit
    final units = await db.select(db.units).get();
    defaultUnitId = units.first.id;

    // Open a shift for sales operations using shiftService
    final shift = await shiftService.openShift(
      userId: ownerUserId,
      openingCash: 50000,
      userRole: UserRole.owner,
    );
    activeShiftId = shift.id;
  });

  tearDown(() async {
    await db.close();
  });

  group('ProductPackageX & CartCalculator price and factor derivations', () {
    test('auto-derives sell price when package sell price is null', () {
      const pkg = ProductPackage(
        id: 1,
        productId: 10,
        name: 'كرتونة 12',
        factorMilli: 12000,
        sellPrice: null,
        isActive: true,
      );

      // Base sell price 8.00 EGP (800 piasters) * 12 = 96.00 EGP (9600 piasters)
      expect(pkg.getEffectiveSellPrice(800), 9600);
      expect(pkg.toBaseQtyMilli(2000), 24000); // 2 cartons = 24 base units
    });

    test('uses explicit package sell price when defined', () {
      const pkg = ProductPackage(
        id: 1,
        productId: 10,
        name: 'كرتونة 12',
        factorMilli: 12000,
        sellPrice: 9000, // discounted carton price = 90.00 EGP
        isActive: true,
      );

      expect(pkg.getEffectiveSellPrice(800), 9000);
    });

    test('handles half-up rounding in price and cost derivation', () {
      const pkg = ProductPackage(
        id: 1,
        productId: 10,
        name: 'باكتة 3',
        factorMilli: 3000,
        isActive: true,
      );

      // Base price 12.35 EGP (1235 piasters) * 3 = 37.05 EGP (3705 piasters)
      expect(pkg.getEffectiveSellPrice(1235), 3705);
      // Cost 5.00 EGP (500 piasters) * 3 = 15.00 EGP (1500 piasters)
      expect(pkg.getEffectiveCostPrice(500), 1500);
    });

    test('CartCalculator resolves retail and wholesale prices for packages', () {
      const calc = CartCalculator();
      final product = Product(
        id: 1,
        uuid: 'p-1',
        name: 'شاي العروسة',
        nameSearch: 'شاي العروسة',
        unitId: defaultUnitId,
        costPrice: 500,
        sellPrice: 800,
        wholesalePrice: 700,
        minStockMilli: 0,
        trackStock: true,
        isActive: true,
        createdAt: clock.now(),
        updatedAt: clock.now(),
      );

      // Package with explicit wholesale price
      const pkg1 = ProductPackage(
        id: 101,
        productId: 1,
        name: 'كرتونة 12',
        factorMilli: 12000,
        sellPrice: 9000,
        wholesalePrice: 8200,
        isActive: true,
      );

      // Retail tier -> uses sellPrice (90.00 EGP)
      expect(
        calc.resolveUnitPrice(product: product, package: pkg1, defaultPriceTier: 'retail'),
        const Money(9000),
      );

      // Wholesale tier -> uses wholesalePrice (82.00 EGP)
      expect(
        calc.resolveUnitPrice(product: product, package: pkg1, defaultPriceTier: 'wholesale'),
        const Money(8200),
      );

      // Package with NO explicit prices -> derived from product prices
      const pkg2 = ProductPackage(
        id: 102,
        productId: 1,
        name: 'كرتونة 12 تلقائي',
        factorMilli: 12000,
        isActive: true,
      );

      // Retail tier: 800 * 12 = 9600 piasters
      expect(
        calc.resolveUnitPrice(product: product, package: pkg2, defaultPriceTier: 'retail'),
        const Money(9600),
      );

      // Wholesale tier: 700 * 12 = 8400 piasters
      expect(
        calc.resolveUnitPrice(product: product, package: pkg2, defaultPriceTier: 'wholesale'),
        const Money(8400),
      );

      // Cost derivation: 500 * 12 = 6000 piasters
      expect(
        calc.resolveUnitCost(product: product, package: pkg2),
        const Money(6000),
      );
    });
  });

  group('ProductService & ProductRepository Packages CRUD', () {
    test('creates product with packages and retrieves with details', () async {
      final input = ProductInput(
        name: 'شيبسي عائلي',
        unitId: defaultUnitId,
        sellPrice: 1000,
        costPrice: 700,
        packages: const [
          ProductPackageInput(
            name: 'كرتونة 24',
            factorMilli: 24000,
            sellPrice: 22000,
            wholesalePrice: 20000,
            barcode: '6221234567890',
          ),
          ProductPackageInput(
            name: 'نصف كرتونة 12',
            factorMilli: 12000,
            sellPrice: null, // auto-derive
          ),
        ],
      );

      final created = await productService.createProduct(
        input,
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      expect(created.packages.length, 2);
      final carton = created.packages.firstWhere((p) => p.name == 'كرتونة 24');
      expect(carton.factorMilli, 24000);
      expect(carton.sellPrice, 22000);
      expect(carton.wholesalePrice, 20000);
      expect(carton.barcode, '6221234567890');

      final halfCarton = created.packages.firstWhere((p) => p.name == 'نصف كرتونة 12');
      expect(halfCarton.sellPrice, isNull);
      expect(halfCarton.getEffectiveSellPrice(created.sellPrice), 12000);

      // Query via repository to ensure persistent DB joins
      final fetched = await productRepo.getProductById(created.id);
      expect(fetched, isNotNull);
      expect(fetched!.packages.length, 2);

      // Also query via queryProducts
      final list = await productRepo.queryProducts(const ProductFilter());
      final listed = list.firstWhere((p) => p.id == created.id);
      expect(listed.packages.length, 2);
    });

    test('updates product packages: updates existing, inserts new, deletes unsold', () async {
      final initialInput = ProductInput(
        name: 'عصير تفاح',
        unitId: defaultUnitId,
        sellPrice: 500,
        costPrice: 350,
        packages: const [
          ProductPackageInput(
            name: 'علبة 6',
            factorMilli: 6000,
            sellPrice: 2800,
          ),
          ProductPackageInput(
            name: 'كرتونة 24',
            factorMilli: 24000,
            sellPrice: 11000,
          ),
        ],
      );

      final created = await productService.createProduct(
        initialInput,
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      final existingBox = created.packages.firstWhere((p) => p.name == 'علبة 6');

      // Update: keep 'علبة 6' with new price, delete 'كرتونة 24', add 'دستة 12'
      final updateInput = ProductInput(
        name: 'عصير تفاح طبيعي',
        unitId: defaultUnitId,
        sellPrice: 500,
        costPrice: 350,
        packages: [
          ProductPackageInput(
            id: existingBox.id,
            name: 'علبة 6 قطع',
            factorMilli: 6000,
            sellPrice: 2900,
          ),
          const ProductPackageInput(
            name: 'دستة 12',
            factorMilli: 12000,
            sellPrice: 5800,
          ),
        ],
      );

      final updated = await productService.updateProduct(
        created.id,
        updateInput,
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      expect(updated.packages.length, 2);
      expect(updated.packages.any((p) => p.name == 'علبة 6 قطع'), isTrue);
      expect(updated.packages.any((p) => p.name == 'دستة 12'), isTrue);
      expect(updated.packages.any((p) => p.name == 'كرتونة 24'), isFalse);
    });

    test('standalone createPackage, updatePackage, deletePackage work with audit', () async {
      final prod = await productService.createProduct(
        ProductInput(
          name: 'بسكويت ويفر',
          unitId: defaultUnitId,
          sellPrice: 300,
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      // Add package
      final pkg = await productService.createPackage(
        prod.id,
        const ProductPackageInput(
          name: 'علبة 12',
          factorMilli: 12000,
          sellPrice: 3500,
          barcode: '6229988776655',
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );
      expect(pkg.name, 'علبة 12');
      expect(pkg.factorMilli, 12000);

      // Update package
      await productService.updatePackage(
        prod.id,
        pkg.id,
        const ProductPackageInput(
          name: 'علبة 12 سوبر',
          factorMilli: 12000,
          sellPrice: 3600,
          barcode: '6229988776655',
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      var refreshed = await productRepo.getProductById(prod.id);
      expect(refreshed!.packages.first.name, 'علبة 12 سوبر');
      expect(refreshed.packages.first.sellPrice, 3600);

      // Delete package
      await productService.deletePackage(
        prod.id,
        pkg.id,
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      refreshed = await productRepo.getProductById(prod.id);
      expect(refreshed!.packages.isEmpty, isTrue);
    });
  });

  group('Barcode Uniqueness & Lookup', () {
    test('rejects duplicate barcode within same product (product barcode vs package)', () async {
      expect(
        () => productService.createProduct(
          ProductInput(
            name: 'منتج مكرر 1',
            unitId: defaultUnitId,
            sellPrice: 500,
            barcodes: const ['622000000001'],
            packages: const [
              ProductPackageInput(
                name: 'كرتونة',
                factorMilli: 12000,
                barcode: '622000000001',
              ),
            ],
          ),
          userId: ownerUserId,
          userRole: UserRole.owner,
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('rejects duplicate barcode across different packages of the same product', () async {
      expect(
        () => productService.createProduct(
          ProductInput(
            name: 'منتج مكرر 2',
            unitId: defaultUnitId,
            sellPrice: 500,
            packages: const [
              ProductPackageInput(
                name: 'كرتونة 1',
                factorMilli: 12000,
                barcode: '622000000002',
              ),
              ProductPackageInput(
                name: 'كرتونة 2',
                factorMilli: 24000,
                barcode: '622000000002',
              ),
            ],
          ),
          userId: ownerUserId,
          userRole: UserRole.owner,
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('rejects package barcode if already used by another product or another package', () async {
      // Product 1
      await productService.createProduct(
        ProductInput(
          name: 'المنتج الأول',
          unitId: defaultUnitId,
          sellPrice: 500,
          barcodes: const ['622111111111'],
          packages: const [
            ProductPackageInput(
              name: 'كرتونة 10',
              factorMilli: 10000,
              barcode: '622222222222',
            ),
          ],
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      // Product 2 tries to use Product 1's piece barcode
      expect(
        () => productService.createProduct(
          ProductInput(
            name: 'المنتج الثاني',
            unitId: defaultUnitId,
            sellPrice: 600,
            packages: const [
              ProductPackageInput(
                name: 'علبة',
                factorMilli: 6000,
                barcode: '622111111111',
              ),
            ],
          ),
          userId: ownerUserId,
          userRole: UserRole.owner,
        ),
        throwsA(isA<DuplicateBarcodeException>()),
      );

      // Product 3 tries to use Product 1's package barcode
      expect(
        () => productService.createProduct(
          ProductInput(
            name: 'المنتج الثالث',
            unitId: defaultUnitId,
            sellPrice: 700,
            packages: const [
              ProductPackageInput(
                name: 'كرتونة أخرى',
                factorMilli: 12000,
                barcode: '622222222222',
              ),
            ],
          ),
          userId: ownerUserId,
          userRole: UserRole.owner,
        ),
        throwsA(isA<DuplicateBarcodeException>()),
      );
    });

    test('lookupBarcode correctly identifies product and package from barcode', () async {
      final created = await productService.createProduct(
        ProductInput(
          name: 'شاي فاخر',
          unitId: defaultUnitId,
          sellPrice: 500,
          barcodes: const ['00123456789'],
          packages: const [
            ProductPackageInput(
              name: 'كرتونة 24',
              factorMilli: 24000,
              barcode: '00987654321',
            ),
          ],
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      // Lookup product barcode
      final prodMatch = await productRepo.lookupBarcode('00123456789');
      expect(prodMatch, isNotNull);
      expect(prodMatch!.product.id, created.id);
      expect(prodMatch.package, isNull);

      // Lookup package barcode
      final pkgMatch = await productRepo.lookupBarcode('00987654321');
      expect(pkgMatch, isNotNull);
      expect(pkgMatch!.product.id, created.id);
      expect(pkgMatch.package, isNotNull);
      expect(pkgMatch.package!.name, 'كرتونة 24');
      expect(pkgMatch.package!.factorMilli, 24000);
    });
  });

  group('F4 Numeric Fixture: Stock Conversion, Mixed Sales & Returns', () {
    test('Sale of 2 cartons converts base quantity and deducts stock correctly', () async {
      // Product P (unit قطعة) base cost 5.00 EGP (500 piasters), sell price 8.00 EGP (800 piasters), opening stock 100 units
      final prod = await productService.createProduct(
        ProductInput(
          name: 'منتج P',
          unitId: defaultUnitId,
          sellPrice: 800,
          costPrice: 500,
          openingStockMilli: 100000, // +100 units
          packages: const [
            ProductPackageInput(
              name: 'كرتونة 12',
              factorMilli: 12000,
              sellPrice: null, // auto-derive: 800 * 12 = 9600 piasters
            ),
          ],
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      final pkg = prod.packages.first;
      expect(prod.stockMilli, 100000);

      // Sale of 2 cartons
      // Carton unit_cost = 500 * 12 = 6000 piasters (60.00 EGP)
      // Carton unit_price = 800 * 12 = 9600 piasters (96.00 EGP)
      // base_qty_milli = roundDiv(2000 * 12000, 1000) = 24000 (24 base units)
      final cartLine = CartLine(
        id: 'line-carton-1',
        productId: prod.id,
        productName: prod.name,
        unitName: pkg.name,
        unitPrice: const Money(9600),
        unitCost: const Money(6000),
        qty: const Qty(2000), // 2 cartons
        packageId: pkg.id,
        packageFactorMilli: pkg.factorMilli,
      );

      expect(cartLine.baseQty.milli, 24000);
      expect(cartLine.lineTotal, const Money(19200)); // 2 * 96.00 = 192.00 EGP

      final cart = Cart(
        id: 'cart-1',
        lines: [cartLine],
        createdAt: clock.now(),
      );

      final invoice = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUserId,
          shiftId: activeShiftId,
          paidAmountPiasters: 19200,
        ),
      );

      // Verify invoice items snapshot
      final items = await invoiceRepo.getInvoiceItems(invoice.invoice.id);
      expect(items.length, 1);
      final item = items.first;
      expect(item.packageId, pkg.id);
      expect(item.unitName, 'كرتونة 12');
      expect(item.qtyMilli, 2000);
      expect(item.baseQtyMilli, 24000);
      expect(item.unitPrice, 9600);
      expect(item.unitCost, 6000); // 60.00 EGP per carton
      expect(item.lineTotal, 19200);

      // Verify stock movements
      final movements = await productRepo.getProductStockMovements(prod.id);
      // Opening (+100,000) and Sale (-24,000)
      expect(movements.length, 2);
      final saleMovement = movements.firstWhere((m) => m.type == 'sale');
      expect(saleMovement.qtyMilli, -24000);
      expect(saleMovement.unitCost, 500); // 5.00 EGP per base unit

      // Verify derived current stock = 100 - 24 = 76 base units (76000 milli)
      final updatedProd = await productRepo.getProductById(prod.id);
      expect(updatedProd!.stockMilli, 76000);
    });

    test('Mixed invoice: carton + pieces in single sale', () async {
      final prod = await productService.createProduct(
        ProductInput(
          name: 'زيت ذرة',
          unitId: defaultUnitId,
          sellPrice: 6000, // 60.00 EGP per bottle
          costPrice: 4500, // 45.00 EGP cost
          openingStockMilli: 50000, // 50 bottles
          packages: const [
            ProductPackageInput(
              name: 'كرتونة 6 زجاجات',
              factorMilli: 6000,
              sellPrice: 35000, // 350.00 EGP per carton (discounted)
            ),
          ],
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      final pkg = prod.packages.first;

      // Cart: 1 carton (6 bottles) + 2 single bottles
      final lineCarton = CartLine(
        id: 'line-carton',
        productId: prod.id,
        productName: prod.name,
        unitName: pkg.name,
        unitPrice: const Money(35000),
        unitCost: const Money(27000), // 45 * 6 = 270.00 EGP
        qty: const Qty(1000), // 1 carton
        packageId: pkg.id,
        packageFactorMilli: pkg.factorMilli,
      );

      final linePieces = CartLine(
        id: 'line-piece',
        productId: prod.id,
        productName: prod.name,
        unitName: prod.unit.name,
        unitPrice: const Money(6000),
        unitCost: const Money(4500),
        qty: const Qty(2000), // 2 bottles
      );

      final cart = Cart(
        id: 'mixed-cart',
        lines: [lineCarton, linePieces],
        createdAt: clock.now(),
      );

      // Total = 350.00 + (2 * 60.00) = 470.00 EGP (47000 piasters)
      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUserId,
          shiftId: activeShiftId,
          paidAmountPiasters: 47000,
        ),
      );

      expect(sale.invoice.total, 47000);

      // Stock deducted: 1 carton (6) + 2 pieces = 8 base units = 8000 milli
      // Remaining stock = 50 - 8 = 42 units (42000 milli)
      final updatedProd = await productRepo.getProductById(prod.id);
      expect(updatedProd!.stockMilli, 42000);
    });

    test('Return of package line restores base quantity to inventory', () async {
      final prod = await productService.createProduct(
        ProductInput(
          name: 'صابون غسيل',
          unitId: defaultUnitId,
          sellPrice: 1500,
          costPrice: 1000,
          openingStockMilli: 100000,
          packages: const [
            ProductPackageInput(
              name: 'كرتونة 10',
              factorMilli: 10000,
              sellPrice: 14000,
            ),
          ],
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      final pkg = prod.packages.first;

      // Sell 3 cartons = 30 base units (30000 milli)
      final cart = Cart(
        id: 'cart-return-test',
        lines: [
          CartLine(
            id: 'line-1',
            productId: prod.id,
            productName: prod.name,
            unitName: pkg.name,
            unitPrice: const Money(14000),
            unitCost: const Money(10000),
            qty: const Qty(3000), // 3 cartons
            packageId: pkg.id,
            packageFactorMilli: pkg.factorMilli,
          ),
        ],
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUserId,
          shiftId: activeShiftId,
          paidAmountPiasters: 42000,
        ),
      );

      final afterSale = await productRepo.getProductById(prod.id);
      expect(afterSale!.stockMilli, 70000); // 100 - 30 = 70

      // Return 1 carton (1000 milli carton = 10000 milli base)
      final item = sale.items.first;
      final ret = await invoiceService.createReturn(
        CreateReturnParams(
          originalInvoiceId: sale.invoice.id,
          userId: ownerUserId,
          items: [
            ReturnItemInput(
              invoiceItemId: item.id,
              qtyMilli: 1000, // return 1 carton
              restock: true,
            ),
          ],
        ),
      );

      expect(ret.invoice.total, 14000); // refund 140.00 EGP

      // Stock should increase by +10 base units (+10000 milli) -> 80 units
      final afterReturn = await productRepo.getProductById(prod.id);
      expect(afterReturn!.stockMilli, 80000);
    });

    test('Voiding invoice with packages restores all base quantities', () async {
      final prod = await productService.createProduct(
        ProductInput(
          name: 'صلصة طماطم',
          unitId: defaultUnitId,
          sellPrice: 2000,
          costPrice: 1200,
          openingStockMilli: 60000,
          packages: const [
            ProductPackageInput(
              name: 'كرتونة 12',
              factorMilli: 12000,
              sellPrice: 22000,
            ),
          ],
        ),
        userId: ownerUserId,
        userRole: UserRole.owner,
      );

      final pkg = prod.packages.first;

      final cart = Cart(
        id: 'cart-void-test',
        lines: [
          CartLine(
            id: 'line-void',
            productId: prod.id,
            productName: prod.name,
            unitName: pkg.name,
            unitPrice: const Money(22000),
            unitCost: const Money(14400),
            qty: const Qty(2000), // 2 cartons = 24 base units
            packageId: pkg.id,
            packageFactorMilli: pkg.factorMilli,
          ),
        ],
        createdAt: clock.now(),
      );

      final sale = await invoiceService.createSale(
        CreateSaleParams(
          cart: cart,
          userId: ownerUserId,
          shiftId: activeShiftId,
          paidAmountPiasters: 44000,
        ),
      );

      expect((await productRepo.getProductById(prod.id))!.stockMilli, 36000); // 60 - 24 = 36

      // Void invoice
      await invoiceService.voidInvoice(
        VoidInvoiceParams(
          invoiceId: sale.invoice.id,
          userId: ownerUserId,
          reason: 'خطأ في طلب العميل',
        ),
      );

      // Stock restored to 60 units (60000 milli)
      expect((await productRepo.getProductById(prod.id))!.stockMilli, 60000);
    });
  });
}
