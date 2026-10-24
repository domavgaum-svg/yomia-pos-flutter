import 'dart:math';

import 'package:drift/drift.dart';

import '../../../features/catalog/domain/services/text_normalizer.dart';
import '../../utils/uuid_generator.dart';
import '../app_database.dart';

class SeedOptions {
  final int productsCount;
  final int customersCount;
  final int invoicesCount;
  final int movementsCount;
  final void Function(String message, double progress)? onProgress;

  const SeedOptions({
    this.productsCount = 10000,
    this.customersCount = 2000,
    this.invoicesCount = 50000,
    this.movementsCount = 300000,
    this.onProgress,
  });

  const SeedOptions.quick({
    this.productsCount = 500,
    this.customersCount = 100,
    this.invoicesCount = 1500,
    this.movementsCount = 8000,
    this.onProgress,
  });
}

class DatabaseSeeder {
  final AppDatabase db;
  final UuidGenerator _uuid = const UuidGenerator();

  DatabaseSeeder(this.db);

  static const List<String> _categoryNames = [
    'ألبان وجبن',
    'مشروبات ومياه',
    'بقوليات وحبوب',
    'معلبات ومحفوظات',
    'حلويات وشوكولاتة',
    'منظفات وعناية منزلية',
    'توابل وعطارة',
    'مخبوزات وبسكويت',
    'زيوت وسمن',
    'مجمدات ولحوم',
    'تسالي ومقرمشات',
    'عناية شخصية',
  ];

  static const List<String> _baseItemNames = [
    'شاي',
    'سكر',
    'أرز مصري',
    'مكرونة قلم',
    'مكرونة شعرية',
    'زيت خليط',
    'زيت عباد شمس',
    'زيت ذرة',
    'سمن نباتي',
    'سمن طبيعي',
    'جبنة بيضاء فيتا',
    'جبنة رومي قديمة',
    'جبنة شيدر مستوردة',
    'لبن كامل الدسم',
    'لبن خالي الدسم',
    'زبادي بلدي',
    'تونة قطعة واحدة',
    'تونة مفتتة',
    'فول مدمس سادة',
    'صلصة طماطم',
    'مياه معدنية طبيعية',
    'مشروب غازي كولا',
    'عصير برتقال طبيعي',
    'عصير مانجو مركز',
    'بسكويت سادة',
    'شوكولاتة بالحليب',
    'شيبسي بطاطس مقرمشة',
    'مسحوق غسيل أوتوماتيك',
    'صابون سائل للأطباق',
    'مناديل ورقية معقمة',
    'معجون أسنان منعش',
    'شامبو ضد القشرة',
  ];

  static const List<String> _brandNames = [
    'البركة',
    'العروبة',
    'المراعي',
    'جهينة',
    'الضحي',
    'الملكة',
    'المطبخ',
    'عافية',
    'كريستال',
    'هلا',
    'دومتي',
    'عبور لاند',
    'شيبسي',
    'دوريتوس',
    'سافو',
    'أوكسي',
    'بريل',
    'فاين',
    'سيجنال',
  ];

  static const List<String> _sizes = [
    '250 جم',
    '400 جم',
    '500 جم',
    '750 جم',
    '1 كجم',
    '1.5 كجم',
    '2 كجم',
    '5 كجم',
    '330 مل',
    '500 مل',
    '1 لتر',
    '1.5 لتر',
    '2 لتر',
    'قطعة',
    'كيس كبير',
    'علبة',
    'برطمان',
  ];

  static const List<String> _firstNames = [
    'أحمد',
    'محمود',
    'محمد',
    'علي',
    'عمر',
    'إبراهيم',
    'مصطفى',
    'طارق',
    'خالد',
    'سامح',
    'يوسف',
    'عماد',
    'كريم',
    'حسام',
    'أيمن',
    'وليد',
    'هاني',
    'أشرف',
    'عادل',
    'ياسر',
  ];

  static const List<String> _lastNames = [
    'السيد',
    'حسن',
    'عبد الرحمن',
    'فاروق',
    'فتحي',
    'شريف',
    'الشناوي',
    'البدري',
    'منصور',
    'النجار',
    'صالح',
    'عثمان',
    'حامد',
    'جمعة',
    'شحاتة',
    'المهدي',
  ];

  /// Seeds a large, realistic dataset meeting performance and invariant requirements.
  Future<void> seed(SeedOptions options) async {
    final random = Random(42); // Deterministic seed for reproducible testing
    final now = DateTime.now().toUtc();

    options.onProgress?.call('جاري تجهيز الفئات والوحدات والمستخدمين...', 0.05);

    // 1. Ensure Categories exist
    final categories = await db.select(db.categories).get();
    final List<int> categoryIds = [];
    if (categories.length < _categoryNames.length) {
      await db.batch((b) {
        for (final catName in _categoryNames) {
          b.insert(
            db.categories,
            CategoriesCompanion.insert(
              uuid: _uuid.v4(),
              name: catName,
              sortOrder: const Value(1),
              createdAt: now,
              updatedAt: now,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      });
      final freshCats = await db.select(db.categories).get();
      categoryIds.addAll(freshCats.map((c) => c.id));
    } else {
      categoryIds.addAll(categories.map((c) => c.id));
    }

    // 2. Ensure System Units exist
    final units = await db.select(db.units).get();
    final unitPiece = units.firstWhere((u) => u.name == 'قطعة', orElse: () => units.first);
    final unitKg = units.firstWhere((u) => u.name == 'كيلوجرام', orElse: () => units.first);

    // 3. Ensure Cashier and Manager Users exist
    final users = await db.select(db.users).get();
    int cashierId = 1;
    int managerId = 1;
    if (users.isEmpty) {
      cashierId = await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: 'seed-cashier-1',
              name: 'كاشير الورديات',
              role: 'cashier',
              pinHash: Uint8List(32),
              pinSalt: Uint8List(16),
              pinIterations: 10,
              createdAt: now,
              updatedAt: now,
            ),
          );
      managerId = await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: 'seed-manager-1',
              name: 'مدير المحل',
              role: 'manager',
              pinHash: Uint8List(32),
              pinSalt: Uint8List(16),
              pinIterations: 10,
              createdAt: now,
              updatedAt: now,
            ),
          );
    } else {
      cashierId = users.first.id;
      managerId = users.length > 1 ? users[1].id : users.first.id;
    }

    // 4. Seed Customers (e.g. 2,000 customers)
    options.onProgress?.call('جاري توليد بيانات العملاء (${options.customersCount})...', 0.15);
    final existingCustomersCount = await (db.selectOnly(db.customers)..addColumns([db.customers.id.count()])).map((r) => r.read(db.customers.id.count()) ?? 0).getSingle();
    final List<int> customerIds = [];

    if (existingCustomersCount < options.customersCount) {
      const custBatchSize = 500;
      final needed = options.customersCount - existingCustomersCount;
      for (int i = 0; i < needed; i += custBatchSize) {
        final currentChunk = min(custBatchSize, needed - i);
        await db.batch((b) {
          for (int j = 0; j < currentChunk; j++) {
            final idx = existingCustomersCount + i + j + 1;
            final fName = _firstNames[random.nextInt(_firstNames.length)];
            final lName = _lastNames[random.nextInt(_lastNames.length)];
            final fullName = '$fName $lName #$idx';
            final prefix = ['010', '011', '012', '015'][random.nextInt(4)];
            final phone = '$prefix${10000000 + random.nextInt(89999999)}';
            final limitPiasters = (random.nextInt(20) + 1) * 100000; // 1,000 to 20,000 EGP

            b.insert(
              db.customers,
              CustomersCompanion.insert(
                uuid: _uuid.v4(),
                name: fullName,
                phone: Value(phone),
                creditLimit: Value(limitPiasters),
                createdAt: now,
                updatedAt: now,
              ),
            );
          }
        });
      }
    }
    final allCustomers = await (db.select(db.customers)..limit(options.customersCount)).get();
    customerIds.addAll(allCustomers.map((c) => c.id));

    // 5. Seed Products (e.g. 10,000 products) with Barcodes
    options.onProgress?.call('جاري توليد بيانات المنتجات (${options.productsCount})...', 0.30);
    final existingProductsCount = await (db.selectOnly(db.products)..addColumns([db.products.id.count()])).map((r) => r.read(db.products.id.count()) ?? 0).getSingle();
    final List<int> productIds = [];

    if (existingProductsCount < options.productsCount) {
      const prodBatchSize = 1000;
      final needed = options.productsCount - existingProductsCount;
      for (int i = 0; i < needed; i += prodBatchSize) {
        final currentChunk = min(prodBatchSize, needed - i);
        await db.batch((b) {
          for (int j = 0; j < currentChunk; j++) {
            final idx = existingProductsCount + i + j + 1;
            final baseItem = _baseItemNames[random.nextInt(_baseItemNames.length)];
            final brand = _brandNames[random.nextInt(_brandNames.length)];
            final size = _sizes[random.nextInt(_sizes.length)];
            final prodName = '$baseItem $brand $size #$idx';
            final catId = categoryIds[random.nextInt(categoryIds.length)];
            final unitId = size.contains('كجم') ? unitKg.id : unitPiece.id;

            // Price in piasters: 5.00 EGP to 350.00 EGP
            final sellPrice = (random.nextInt(345) + 5) * 100;
            // Cost price: 70% to 85% of sell price
            final costPrice = (sellPrice * (0.70 + random.nextDouble() * 0.15)).round();

            b.insert(
              db.products,
              ProductsCompanion.insert(
                uuid: _uuid.v4(),
                name: prodName,
                nameSearch: TextNormalizer.normalize(prodName),
                categoryId: Value(catId),
                unitId: unitId,
                sellPrice: sellPrice,
                costPrice: Value(costPrice),
                trackStock: const Value(true),
                minStockMilli: const Value(5000), // 5 pieces min
                createdAt: now,
                updatedAt: now,
              ),
            );
          }
        });
        options.onProgress?.call('تم توليد ${min(existingProductsCount + i + currentChunk, options.productsCount)} منتج...', 0.30 + (0.15 * (i + currentChunk) / needed));
      }
    }
    final allProducts = await (db.select(db.products)..limit(options.productsCount)).get();
    productIds.addAll(allProducts.map((p) => p.id));

    // 5.1 Seed Barcodes for all products
    options.onProgress?.call('جاري توليد الباركود للمنتجات...', 0.45);
    final existingBarcodes = await (db.selectOnly(db.productBarcodes)..addColumns([db.productBarcodes.id.count()])).map((r) => r.read(db.productBarcodes.id.count()) ?? 0).getSingle();
    if (existingBarcodes < allProducts.length) {
      const barcodeBatchSize = 1000;
      for (int i = 0; i < allProducts.length; i += barcodeBatchSize) {
        final currentChunk = min(barcodeBatchSize, allProducts.length - i);
        await db.batch((b) {
          for (int j = 0; j < currentChunk; j++) {
            final p = allProducts[i + j];
            final barcode = '622${(1000000000 + p.id).toString().substring(1)}';
            b.insert(
              db.productBarcodes,
              ProductBarcodesCompanion.insert(
                productId: p.id,
                barcode: barcode,
                isPrimary: const Value(true),
                isInternal: const Value(false),
                createdAt: now,
              ),
              mode: InsertMode.insertOrIgnore,
            );
          }
        });
      }
    }

    // 6. Seed Opening Stock Movements for all products (e.g. 100 to 500 units per product)
    options.onProgress?.call('جاري توليد أرصدة المخزون الافتتاحية...', 0.50);
    final existingMovements = await (db.selectOnly(db.stockMovements)..addColumns([db.stockMovements.id.count()])).map((r) => r.read(db.stockMovements.id.count()) ?? 0).getSingle();

    if (existingMovements < productIds.length) {
      const moveBatchSize = 1000;
      for (int i = 0; i < productIds.length; i += moveBatchSize) {
        final currentChunk = min(moveBatchSize, productIds.length - i);
        await db.batch((b) {
          for (int j = 0; j < currentChunk; j++) {
            final pId = productIds[i + j];
            final openingQty = (random.nextInt(400) + 100) * 1000; // 100,000 to 500,000 milli
            b.insert(
              db.stockMovements,
              StockMovementsCompanion.insert(
                uuid: _uuid.v4(),
                productId: pId,
                qtyMilli: openingQty,
                type: 'opening',
                unitCost: const Value(2500),
                userId: managerId,
                createdAt: now.subtract(const Duration(days: 90)),
              ),
            );
          }
        });
      }
    }

    // 7. Seed Past Closed Shifts (e.g. 180 shifts over the past 90 days)
    options.onProgress?.call('جاري تجهيز سجل الورديات...', 0.60);
    final existingShifts = await (db.selectOnly(db.shifts)..addColumns([db.shifts.id.count()])).map((r) => r.read(db.shifts.id.count()) ?? 0).getSingle();
    final List<int> shiftIds = [];

    const totalShifts = 180;
    if (existingShifts < totalShifts) {
      for (int s = 0; s < totalShifts; s++) {
        final shiftDate = now.subtract(Duration(days: 90 - (s ~/ 2), hours: (s % 2) * 10));
        final shiftId = await db.into(db.shifts).insert(
              ShiftsCompanion.insert(
                uuid: _uuid.v4(),
                deviceId: 'pos-main-device',
                openedBy: cashierId,
                status: 'closed',
                openedAt: shiftDate,
                openingCash: 50000, // 500.00 EGP
                closedAt: Value(shiftDate.add(const Duration(hours: 8))),
                closedBy: Value(cashierId),
                countedCash: const Value(250000), // 2,500.00 EGP
                expectedCash: const Value(250000),
                difference: const Value(0),
              ),
            );
        shiftIds.add(shiftId);
      }
    } else {
      final shifts = await (db.select(db.shifts)..limit(totalShifts)).get();
      shiftIds.addAll(shifts.map((s) => s.id));
    }

    // 8. Seed Invoices, Items, Movements, and Ledger (e.g. 50,000 invoices)
    options.onProgress?.call('جاري توليد الفواتير وحركات البيع (${options.invoicesCount})...', 0.70);
    final existingInvoicesCount = await (db.selectOnly(db.invoices)..addColumns([db.invoices.id.count()])).map((r) => r.read(db.invoices.id.count()) ?? 0).getSingle();

    if (existingInvoicesCount < options.invoicesCount) {
      const invBatchSize = 1000;
      final neededInvoices = options.invoicesCount - existingInvoicesCount;

      for (int bIdx = 0; bIdx < neededInvoices; bIdx += invBatchSize) {
        final currentChunk = min(invBatchSize, neededInvoices - bIdx);

        await db.transaction(() async {
          for (int i = 0; i < currentChunk; i++) {
            final invNum = existingInvoicesCount + bIdx + i + 1;
            final invoiceNumber = 'INV-${invNum.toString().padLeft(6, '0')}';
            final shiftId = shiftIds[random.nextInt(shiftIds.length)];
            final invoiceDate = now.subtract(Duration(minutes: (neededInvoices - (bIdx + i)) * 2));

            // Determine sale type: 75% cash, 20% credit, 5% partial
            final typeRoll = random.nextInt(100);
            final bool isCredit = typeRoll >= 75 && typeRoll < 95;
            final bool isPartial = typeRoll >= 95;
            final int? customerId = (isCredit || isPartial) ? customerIds[random.nextInt(customerIds.length)] : null;

            // Pick 1 to 5 random products for this invoice
            final itemCount = random.nextInt(4) + 1;
            int invoiceSubtotal = 0;

            final List<InvoiceItemsCompanion> itemCompanions = [];
            final List<StockMovementsCompanion> moveCompanions = [];

            for (int k = 0; k < itemCount; k++) {
              final prodIdx = random.nextInt(productIds.length);
              final prodId = productIds[prodIdx];
              final qtyInt = random.nextInt(3) + 1; // 1 to 3 items
              final qtyMilli = qtyInt * 1000;
              final unitPrice = (random.nextInt(50) + 10) * 100; // 10.00 to 60.00 EGP
              final unitCost = (unitPrice * 0.75).round();
              final lineTotal = unitPrice * qtyInt;

              invoiceSubtotal += lineTotal;

              itemCompanions.add(
                InvoiceItemsCompanion.insert(
                  invoiceId: 0, // Placeholder replaced below
                  productId: prodId,
                  productName: 'منتج مباع #$prodId',
                  unitName: 'قطعة',
                  unitPrice: unitPrice,
                  unitCost: unitCost,
                  qtyMilli: qtyMilli,
                  baseQtyMilli: qtyMilli,
                  lineTotal: lineTotal,
                ),
              );

              moveCompanions.add(
                StockMovementsCompanion.insert(
                  uuid: _uuid.v4(),
                  productId: prodId,
                  qtyMilli: -qtyMilli,
                  type: 'sale',
                  unitCost: Value(unitCost),
                  userId: cashierId,
                  createdAt: invoiceDate,
                ),
              );
            }

            // Discount: 15% chance of 5% or 10% discount
            int discountAmount = 0;
            if (random.nextInt(100) < 15 && invoiceSubtotal > 1000) {
              discountAmount = (invoiceSubtotal * 0.05).round();
            }

            final total = invoiceSubtotal - discountAmount;
            final int paidAmount;
            final int creditAmount;

            if (isCredit) {
              paidAmount = 0;
              creditAmount = total;
            } else if (isPartial) {
              paidAmount = (total * 0.40).round();
              creditAmount = total - paidAmount;
            } else {
              paidAmount = total;
              creditAmount = 0;
            }

            // Insert Invoice
            final invoiceId = await db.into(db.invoices).insert(
                  InvoicesCompanion.insert(
                    uuid: _uuid.v4(),
                    number: invoiceNumber,
                    type: 'sale',
                    status: const Value('completed'),
                    shiftId: shiftId,
                    userId: cashierId,
                    customerId: Value(customerId),
                    subtotal: invoiceSubtotal,
                    discountAmount: Value(discountAmount),
                    total: total,
                    paidAmount: paidAmount,
                    creditAmount: creditAmount,
                    paymentMethod: const Value('cash'),
                    createdAt: invoiceDate,
                  ),
                );

            // Insert items with actual invoiceId
            for (final item in itemCompanions) {
              await db.into(db.invoiceItems).insert(
                    item.copyWith(invoiceId: Value(invoiceId)),
                  );
            }

            // Insert stock movements with invoice refId
            for (final move in moveCompanions) {
              await db.into(db.stockMovements).insert(
                    move.copyWith(
                      refType: const Value('invoice'),
                      refId: Value(invoiceId),
                    ),
                  );
            }

            // Insert Customer Ledger row for credit transactions
            if (creditAmount > 0 && customerId != null) {
              await db.into(db.customerLedger).insert(
                    CustomerLedgerCompanion.insert(
                      customerId: customerId,
                      type: 'invoice',
                      amount: creditAmount,
                      invoiceId: Value(invoiceId),
                      shiftId: Value(shiftId),
                      userId: cashierId,
                      createdAt: invoiceDate,
                    ),
                  );
            }
          }
        });

        final currentTotal = min(existingInvoicesCount + bIdx + currentChunk, options.invoicesCount);
        final pct = 0.70 + (0.28 * (bIdx + currentChunk) / neededInvoices);
        options.onProgress?.call('تم إنشاء $currentTotal فاتورة من إجمالي ${options.invoicesCount}...', pct);
      }
    }

    options.onProgress?.call('اكتمل توليد البيانات بنجاح!', 1.0);
  }
}
