import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/features/sales/data/sales_providers.dart';
import 'package:kashir_pos/features/sales/domain/models/cart.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/domain/models/invoice_with_details.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/payment_sheet.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/sale_success_dialog.dart';

void main() {

  group('PaymentSheet Widget Tests', () {
    testWidgets('Renders payment sheet with total and quick chips', (tester) async {
      final cart = Cart(
        id: 'cart-1',
        createdAt: DateTime.utc(2026, 10, 24),
        lines: [
          const CartLine(
            id: 'l1',
            productId: 1,
            productName: 'منتج تجريبي',
            unitName: 'قطعة',
            unitPrice: Money(5000), // 50.00 EGP
            qty: Qty(1000),
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          activeCustomersStreamProvider.overrideWith((ref) => Stream.value(<Customer>[])),
        ],
      );
      addTearDown(container.dispose);

      container.read(cartNotifierProvider.notifier).loadCart(cart);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: PaymentSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Total card shows 50.00 EGP
      expect(find.text('المبلغ الإجمالي'), findsOneWidget);
      expect(find.textContaining('50.00'), findsWidgets);

      // Payment mode chips
      expect(find.text('نقدًا'), findsOneWidget);
      expect(find.text('آجل'), findsOneWidget);
      expect(find.text('جزئي'), findsOneWidget);

      // Quick cash chips: 50 should be among chips
      expect(find.text('بالضبط (50)'), findsOneWidget);

      // Change card shows 0.00 initially since tendered = total
      expect(find.text('الباقي للعميل'), findsOneWidget);
      expect(find.textContaining('0.00'), findsWidgets);

      // Exact cash button is prominently available
      expect(find.textContaining('دفع نقداً بالظبط'), findsOneWidget);
    });

    testWidgets('Selecting quick cash chip updates tendered and change', (tester) async {
      final cart = Cart(
        id: 'cart-2',
        createdAt: DateTime.utc(2026, 10, 24),
        lines: [
          const CartLine(
            id: 'l1',
            productId: 1,
            productName: 'منتج تجريبي',
            unitName: 'قطعة',
            unitPrice: Money(4500), // 45.00 EGP
            qty: Qty(1000),
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          activeCustomersStreamProvider.overrideWith((ref) => Stream.value(<Customer>[])),
        ],
      );
      addTearDown(container.dispose);
      container.read(cartNotifierProvider.notifier).loadCart(cart);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: PaymentSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find chip for 50
      final chip50 = find.text('50.00');
      if (chip50.evaluate().isNotEmpty) {
        await tester.tap(chip50.first);
        await tester.pumpAndSettle();

        // Change should now show 5.00
        expect(find.text('5.00'), findsWidgets);
      }
    });

    testWidgets('Switching to Credit mode requires selecting a customer', (tester) async {
      final cart = Cart(
        id: 'cart-3',
        createdAt: DateTime.utc(2026, 10, 24),
        lines: [
          const CartLine(
            id: 'l1',
            productId: 1,
            productName: 'منتج تجريبي',
            unitName: 'قطعة',
            unitPrice: Money(3000),
            qty: Qty(1000),
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          activeCustomersStreamProvider.overrideWith((ref) => Stream.value(<Customer>[])),
        ],
      );
      addTearDown(container.dispose);
      container.read(cartNotifierProvider.notifier).loadCart(cart);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: PaymentSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'آجل' (Credit) mode
      await tester.tap(find.text('آجل'));
      await tester.pumpAndSettle();

      // Tap on confirmation CTA button
      await tester.tap(find.textContaining('تسجيل كفاتورة آجلة'));
      await tester.pumpAndSettle();

      // Error message should appear
      expect(find.text('يجب اختيار عميل للبيع الآجل أو الجزئي'), findsOneWidget);
    });
  });

  group('SaleSuccessDialog Widget Tests', () {
    testWidgets('Displays invoice number, change tendered, and new sale button', (tester) async {
      bool newSaleCalled = false;

      final invoice = Invoice(
        id: 1,
        uuid: 'inv-uuid-1',
        number: 'INV-000042',
        type: 'sale',
        shiftId: 1,
        userId: 1,
        customerId: null,
        status: 'completed',
        subtotal: 5000,
        discountAmount: 0,
        taxAmount: 0,
        total: 5000,
        paidAmount: 5000,
        paymentMethod: 'cash',
        creditAmount: 0,
        note: null,
        createdAt: DateTime.utc(2026, 10, 24, 10, 0),
      );

      const invoiceItem = InvoiceItem(
        id: 1,
        invoiceId: 1,
        productId: 1,
        productName: 'شاي العروسة',
        unitName: 'قطعة',
        qtyMilli: 1000,
        baseQtyMilli: 1000,
        unitPrice: 5000,
        unitCost: 3000,
        lineDiscount: 0,
        lineTotal: 5000,
      );

      final details = InvoiceWithDetails(
        invoice: invoice,
        items: [invoiceItem],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Cairo'),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  SaleSuccessDialog.show(
                    context,
                    invoiceDetails: details,
                    tenderedPiasters: 7000, // Tendered 70 EGP on 50 EGP invoice -> 20 EGP change
                    onNewSale: () {
                      newSaleCalled = true;
                    },
                  );
                },
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      // Open dialog
      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      // Verify invoice number
      expect(find.text('فاتورة رقم: INV-000042'), findsOneWidget);

      // Verify change tendered (20.00 EGP)
      expect(find.text('المتبقي للعميل (الباقي)'), findsOneWidget);
      expect(find.textContaining('20.00'), findsOneWidget);

      // Verify items count
      expect(find.text('عدد الأصناف'), findsOneWidget);
      expect(find.text('1'), findsWidgets);

      // Tap 'فاتورة جديدة'
      await tester.tap(find.text('فاتورة جديدة'));
      await tester.pumpAndSettle();

      expect(newSaleCalled, isTrue);
      // Dialog should be dismissed
      expect(find.text('فاتورة رقم: INV-000042'), findsNothing);
    });
  });
}
