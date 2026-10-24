import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/features/sales/domain/models/cart.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_discount.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/domain/services/cart_calculator.dart';

void main() {
  const calculator = CartCalculator();

  group('F1 Numeric Fixtures (docs/06_TESTING.md §2)', () {
    test('Case a: qty 2.500, price 33.33 -> line 83.33 (8333 piasters)', () {
      const line = CartLine(
        id: 'line-a',
        productId: 1,
        productName: 'منتج أ',
        unitName: 'كجم',
        unitPrice: Money(3333),
        qty: Qty(2500),
      );

      expect(line.rawTotal.piasters, 8333);
      expect(line.lineTotal.piasters, 8333);
    });

    test('Case b: qty 0.333, price 10.00 -> 3.33 (333 piasters)', () {
      const line = CartLine(
        id: 'line-b',
        productId: 2,
        productName: 'منتج ب',
        unitName: 'كجم',
        unitPrice: Money(1000),
        qty: Qty(333),
      );

      expect(line.rawTotal.piasters, 333);
      expect(line.lineTotal.piasters, 333);
    });

    test('Case c: qty 3.000, price 9.99 -> 29.97 (2997 piasters)', () {
      const line = CartLine(
        id: 'line-c',
        productId: 3,
        productName: 'منتج ج',
        unitName: 'قطعة',
        unitPrice: Money(999),
        qty: Qty(3000),
      );

      expect(line.rawTotal.piasters, 2997);
      expect(line.lineTotal.piasters, 2997);
    });

    test('Case d: 10% of 123.45 (12345 piasters) -> 1235 piasters = 12.35 EGP', () {
      const line = CartLine(
        id: 'line-d',
        productId: 4,
        productName: 'منتج د',
        unitName: 'قطعة',
        unitPrice: Money(12345),
        qty: Qty(1000),
      );

      final totals = calculator.computeTotals(
        lines: [line],
        discount: const CartDiscount.percent(10.0),
      );

      expect(totals.subtotal.piasters, 12345);
      expect(totals.discountAmount.piasters, 1235);
      expect(totals.total.piasters, 12345 - 1235); // 11110 piasters = 111.10 EGP
    });

    test('Case e: qty 0.250, price 15.50 -> 3.88 (388 piasters)', () {
      const line = CartLine(
        id: 'line-e',
        productId: 5,
        productName: 'منتج هـ',
        unitName: 'كجم',
        unitPrice: Money(1550),
        qty: Qty(250),
      );

      expect(line.rawTotal.piasters, 388);
      expect(line.lineTotal.piasters, 388);
    });

    test('Case f: qty 1, price 0.00 -> 0.00', () {
      const line = CartLine(
        id: 'line-f',
        productId: 6,
        productName: 'منتج و',
        unitName: 'قطعة',
        unitPrice: Money.zero(),
        qty: Qty(1000),
      );

      expect(line.rawTotal.piasters, 0);
      expect(line.lineTotal.piasters, 0);
    });
  });

  group('Line Discounts & Edge Cases', () {
    test('Partial line discount reduces line total', () {
      const line = CartLine(
        id: 'line-disc-1',
        productId: 1,
        productName: 'منتج',
        unitName: 'قطعة',
        unitPrice: Money(5000),
        qty: Qty(1000),
        lineDiscount: Money(1000),
      );

      expect(line.rawTotal.piasters, 5000);
      expect(line.lineDiscount.piasters, 1000);
      expect(line.lineTotal.piasters, 4000);
    });

    test('Line discount equal to raw total gives zero total', () {
      const line = CartLine(
        id: 'line-disc-2',
        productId: 1,
        productName: 'منتج',
        unitName: 'قطعة',
        unitPrice: Money(5000),
        qty: Qty(1000),
        lineDiscount: Money(5000),
      );

      expect(line.lineTotal.piasters, 0);
    });

    test('Line discount exceeding raw total is clamped to zero (never negative)', () {
      const line = CartLine(
        id: 'line-disc-3',
        productId: 1,
        productName: 'منتج',
        unitName: 'قطعة',
        unitPrice: Money(5000),
        qty: Qty(1000),
        lineDiscount: Money(8000),
      );

      expect(line.lineTotal.piasters, 0);
    });

    test('baseQty correctly scales by packageFactorMilli', () {
      // 2 cartons of 24 units = 48 base units
      const line = CartLine(
        id: 'line-pack-1',
        productId: 10,
        productName: 'كرتونة عصير',
        unitName: 'كرتونة',
        unitPrice: Money(24000),
        qty: Qty(2000), // 2 cartons
        packageId: 5,
        packageFactorMilli: 24000, // 24.0 base units
      );

      expect(line.baseQty.milli, 48000); // 48 base units
      expect(line.baseQty.units, 48);
    });
  });

  group('Cart Discounts, Caps & Totals', () {
    test('Fixed amount discount reduces subtotal', () {
      const line = CartLine(
        id: 'l1',
        productId: 1,
        productName: 'منتج 1',
        unitName: 'قطعة',
        unitPrice: Money(10000), // 100 EGP
        qty: Qty(1000),
      );

      final totals = calculator.computeTotals(
        lines: [line],
        discount: const CartDiscount.amount(Money(1500)), // 15 EGP
      );

      expect(totals.subtotal.piasters, 10000);
      expect(totals.discountAmount.piasters, 1500);
      expect(totals.total.piasters, 8500);
      expect(totals.discountPercent, 15.0);
    });

    test('Fixed discount greater than subtotal is clamped to subtotal (total = 0)', () {
      const line = CartLine(
        id: 'l1',
        productId: 1,
        productName: 'منتج 1',
        unitName: 'قطعة',
        unitPrice: Money(5000), // 50 EGP
        qty: Qty(1000),
      );

      final totals = calculator.computeTotals(
        lines: [line],
        discount: const CartDiscount.amount(Money(7000)), // 70 EGP
      );

      expect(totals.subtotal.piasters, 5000);
      expect(totals.discountAmount.piasters, 5000);
      expect(totals.total.piasters, 0);
    });

    test('100% discount zeroes total', () {
      const line = CartLine(
        id: 'l1',
        productId: 1,
        productName: 'منتج 1',
        unitName: 'قطعة',
        unitPrice: Money(8000),
        qty: Qty(1000),
      );

      final totals = calculator.computeTotals(
        lines: [line],
        discount: const CartDiscount.percent(100.0),
      );

      expect(totals.discountAmount.piasters, 8000);
      expect(totals.total.piasters, 0);
    });

    test('0% discount preserves subtotal as total', () {
      const line = CartLine(
        id: 'l1',
        productId: 1,
        productName: 'منتج 1',
        unitName: 'قطعة',
        unitPrice: Money(8000),
        qty: Qty(1000),
      );

      final totals = calculator.computeTotals(
        lines: [line],
        discount: const CartDiscount.percent(0.0),
      );

      expect(totals.discountAmount.piasters, 0);
      expect(totals.total.piasters, 8000);
      expect(totals.isCashierDiscountCapped, isFalse);
    });

    test('Cashier discount cap flag triggers strictly above maxCashierDiscountPct', () {
      const line = CartLine(
        id: 'l1',
        productId: 1,
        productName: 'منتج 1',
        unitName: 'قطعة',
        unitPrice: Money(10000), // 100 EGP
        qty: Qty(1000),
      );

      // Exactly 5% -> not capped (allowed)
      final totals5 = calculator.computeTotals(
        lines: [line],
        discount: const CartDiscount.percent(5.0),
        maxCashierDiscountPct: 5,
      );
      expect(totals5.isCashierDiscountCapped, isFalse);

      // 5.5% -> capped (needs manager approval)
      final totals5point5 = calculator.computeTotals(
        lines: [line],
        discount: const CartDiscount.percent(5.5),
        maxCashierDiscountPct: 5,
      );
      expect(totals5point5.isCashierDiscountCapped, isTrue);

      // Fixed 6.00 EGP on 100.00 EGP -> 6% -> capped
      final totalsFixed6 = calculator.computeTotals(
        lines: [line],
        discount: const CartDiscount.amount(Money(600)),
        maxCashierDiscountPct: 5,
      );
      expect(totalsFixed6.isCashierDiscountCapped, isTrue);
    });
  });

  group('Price Tier & Package Pricing Resolution', () {
    final baseProduct = Product(
      id: 101,
      uuid: 'prod-101',
      name: 'جبنة فيتا',
      nameSearch: 'جبنة فيتا',
      unitId: 1,
      categoryId: 1,
      sellPrice: 4000, // 40.00 EGP
      wholesalePrice: 3500, // 35.00 EGP
      costPrice: 2800, // 28.00 EGP
      minStockMilli: 0,
      trackStock: true,
      isActive: true,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

    test('Resolves retail price when defaultPriceTier is retail', () {
      final price = calculator.resolveUnitPrice(
        product: baseProduct,
        defaultPriceTier: 'retail',
      );
      expect(price.piasters, 4000);
    });

    test('Resolves wholesale price when defaultPriceTier is wholesale and set', () {
      final price = calculator.resolveUnitPrice(
        product: baseProduct,
        defaultPriceTier: 'wholesale',
      );
      expect(price.piasters, 3500);
    });

    test('Falls back to retail price when wholesalePrice is null in wholesale mode', () {
      final productWithoutWholesale = Product(
        id: 102,
        uuid: 'prod-102',
        name: 'لبن بخيره',
        nameSearch: 'لبن بخيره',
        unitId: 1,
        categoryId: 1,
        sellPrice: 2500,
        costPrice: 1800,
        minStockMilli: 0,
        trackStock: true,
        isActive: true,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      final price = calculator.resolveUnitPrice(
        product: productWithoutWholesale,
        defaultPriceTier: 'wholesale',
      );
      expect(price.piasters, 2500);
    });

    test('Package with explicit sellPrice takes precedence over factor calculation', () {
      const packageWithPrice = ProductPackage(
        id: 1,
        productId: 101,
        name: 'كرتونة 12 علبة',
        factorMilli: 12000,
        sellPrice: 45000, // 450.00 EGP discounted package price
        isActive: true,
      );

      final price = calculator.resolveUnitPrice(
        product: baseProduct,
        package: packageWithPrice,
      );
      expect(price.piasters, 45000);
    });

    test('Package without sellPrice calculates price from base sellPrice * factor', () {
      const packageWithoutPrice = ProductPackage(
        id: 2,
        productId: 101,
        name: 'كرتونة 12 علبة',
        factorMilli: 12000, // 12 units
        isActive: true,
      );

      // 4000 * 12 = 48000 piasters (480.00 EGP)
      final price = calculator.resolveUnitPrice(
        product: baseProduct,
        package: packageWithoutPrice,
      );
      expect(price.piasters, 48000);
    });

    test('Package cost calculates from base costPrice * factor', () {
      const package = ProductPackage(
        id: 2,
        productId: 101,
        name: 'كرتونة 12 علبة',
        factorMilli: 12000,
        isActive: true,
      );

      // base cost 2800 * 12 = 33600 piasters
      final cost = calculator.resolveUnitCost(
        product: baseProduct,
        package: package,
      );
      expect(cost.piasters, 33600);
    });
  });

  group('Cart Immutable Operations', () {
    final initialCart = Cart(
      id: 'cart-1',
      name: 'طاولة 1',
      createdAt: DateTime.utc(2026, 10, 24, 12, 0, 0),
    );

    const line1 = CartLine(
      id: 'l1',
      productId: 101,
      productName: 'شاي العروسة',
      unitName: 'باكو',
      unitPrice: Money(1500),
      qty: Qty(1000),
    );

    test('addLine adds a new line when cart is empty or product differs', () {
      final cart = initialCart.addLine(line1);
      expect(cart.lines.length, 1);
      expect(cart.lines.first.productName, 'شاي العروسة');
      expect(cart.lines.first.qty.milli, 1000);
    });

    test('addLine merges identical product by incrementing quantity', () {
      final cart = initialCart.addLine(line1).addLine(line1);
      expect(cart.lines.length, 1);
      expect(cart.lines.first.qty.milli, 2000); // 1 + 1 = 2 units
    });

    test('adjustLineQuantity adjusts quantity and removes when zero or negative', () {
      var cart = initialCart.addLine(line1);
      // Increment by 1
      cart = cart.adjustLineQuantity('l1', const Qty(1000));
      expect(cart.lines.first.qty.milli, 2000);

      // Decrement by 1
      cart = cart.adjustLineQuantity('l1', const Qty(-1000));
      expect(cart.lines.first.qty.milli, 1000);

      // Decrement by 1 (reaches 0 -> removed)
      cart = cart.adjustLineQuantity('l1', const Qty(-1000));
      expect(cart.lines.isEmpty, isTrue);
    });

    test('removeLine removes targeted line', () {
      const line2 = CartLine(
        id: 'l2',
        productId: 102,
        productName: 'سكر',
        unitName: 'كجم',
        unitPrice: Money(3500),
        qty: Qty(1000),
      );

      final cart = initialCart.addLine(line1).addLine(line2);
      expect(cart.lines.length, 2);

      final updated = cart.removeLine('l1');
      expect(updated.lines.length, 1);
      expect(updated.lines.first.id, 'l2');
    });

    test('setDiscount and clear', () {
      var cart = initialCart.addLine(line1);
      cart = cart.setDiscount(const CartDiscount.percent(10.0));
      expect(cart.discount?.percent, 10.0);

      cart = cart.setDiscount(null);
      expect(cart.discount, isNull);

      cart = cart.clear();
      expect(cart.lines.isEmpty, isTrue);
      expect(cart.discount, isNull);
    });
  });

  group('JSON Serialization & Deserialization Round-Trip (Held Carts)', () {
    test('Serializes and deserializes Cart with lines, packages, discounts, and tags', () {
      final originalCart = Cart(
        id: 'cart-held-uuid-1',
        name: 'عميل آجل - الحاج خليل',
        customerId: 42,
        createdAt: DateTime.utc(2026, 10, 24, 14, 30, 0),
        updatedAt: DateTime.utc(2026, 10, 24, 14, 35, 0),
        discount: const CartDiscount.amount(
          Money(2500),
          reason: 'خصم خاص',
          managerUserId: 2,
        ),
        lines: const [
          CartLine(
            id: 'line-1',
            productId: 10,
            productName: 'زيت ذرة 1 لتر',
            barcode: '6221234567890',
            unitName: 'كرتونة 6 زجاجات',
            unitPrice: Money(45000),
            unitCost: Money(38000),
            qty: Qty(3000), // 3 cartons
            packageId: 4,
            packageFactorMilli: 6000,
            lineDiscount: Money(1500),
            note: 'مغلف بلاستيك',
          ),
          CartLine(
            id: 'line-2',
            productId: 20,
            productName: 'مكرونة 400 جم',
            barcode: '6229876543210',
            unitName: 'كيس',
            unitPrice: Money(1250),
            unitCost: Money(950),
            qty: Qty(10000), // 10 bags
            packageFactorMilli: 1000,
            lineDiscount: Money.zero(),
          ),
        ],
      );

      // Serialize to Map then JSON string (as stored in held_carts.payload)
      final jsonMap = originalCart.toJson();
      final jsonString = jsonEncode(jsonMap);

      // Deserialize back
      final decodedMap = jsonDecode(jsonString) as Map<String, dynamic>;
      final restoredCart = Cart.fromJson(decodedMap);

      expect(restoredCart, equals(originalCart));
      expect(restoredCart.id, originalCart.id);
      expect(restoredCart.name, originalCart.name);
      expect(restoredCart.customerId, originalCart.customerId);
      expect(restoredCart.discount, originalCart.discount);
      expect(restoredCart.lines.length, 2);

      // Verify line details preserved
      final l1 = restoredCart.lines[0];
      expect(l1.productId, 10);
      expect(l1.productName, 'زيت ذرة 1 لتر');
      expect(l1.packageId, 4);
      expect(l1.packageFactorMilli, 6000);
      expect(l1.baseQty.milli, 18000); // 3 * 6 = 18 base units
      expect(l1.lineDiscount.piasters, 1500);
      expect(l1.note, 'مغلف بلاستيك');

      // Verify computeCart yields identical totals on restored cart
      final totals = calculator.computeCart(restoredCart);
      expect(totals.linesCount, 2);
      expect(totals.itemCount.milli, 13000);
    });

    test('Serializes and deserializes Cart with percent discount', () {
      final cart = Cart(
        id: 'cart-uuid-2',
        createdAt: DateTime.utc(2026, 10, 24, 15, 0, 0),
        discount: const CartDiscount.percent(7.5, reason: 'عروض الجمعة'),
        lines: const [
          CartLine(
            id: 'l1',
            productId: 1,
            productName: 'أرز فاخر',
            unitName: 'كجم',
            unitPrice: Money(3000),
            qty: Qty(5000),
          ),
        ],
      );

      final jsonString = jsonEncode(cart.toJson());
      final restored = Cart.fromJson(jsonDecode(jsonString) as Map<String, dynamic>);

      expect(restored.discount?.isPercent, isTrue);
      expect(restored.discount?.percent, 7.5);
      expect(restored.discount?.reason, 'عروض الجمعة');
      expect(restored, equals(cart));
    });
  });

  group('Performance Sanity Check (Large Carts)', () {
    test('Computing totals for 500 lines executes in < 15ms', () {
      final largeLines = List.generate(
        500,
        (i) => CartLine(
          id: 'line-$i',
          productId: i + 1,
          productName: 'منتج رقم $i',
          unitName: 'قطعة',
          unitPrice: Money(1000 + i * 10),
          qty: Qty(1000 + (i % 5) * 500),
          lineDiscount: Money(i % 10 * 10),
        ),
      );

      final stopwatch = Stopwatch()..start();
      final totals = calculator.computeTotals(
        lines: largeLines,
        discount: const CartDiscount.percent(5.0),
      );
      stopwatch.stop();

      expect(totals.linesCount, 500);
      expect(totals.total.isPositive, isTrue);
      expect(stopwatch.elapsedMilliseconds, lessThan(15));
    });
  });
}
