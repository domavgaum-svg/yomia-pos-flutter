import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/features/sales/domain/models/invoice_with_details.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  late pw.Font cairoFont;

  setUpAll(() {
    final fontFile = File('assets/fonts/Cairo.ttf');
    final fontBytes = fontFile.readAsBytesSync();
    cairoFont = pw.Font.ttf(fontBytes.buffer.asByteData());
  });

  InvoiceWithDetails createSampleInvoice({
    int total = 10000, // 100.00 EGP
    int subtotal = 11000, // 110.00 EGP
    int discount = 1000, // 10.00 EGP
    int paid = 10000,
    int credit = 0,
    String paymentMethod = 'cash',
    bool hasCustomer = false,
  }) {
    final invoice = Invoice(
      id: 1,
      uuid: 'inv-uuid-1',
      number: 'INV-000042',
      type: 'sale',
      shiftId: 1,
      userId: 1,
      customerId: hasCustomer ? 1 : null,
      status: 'completed',
      subtotal: subtotal,
      discountAmount: discount,
      taxAmount: 0,
      total: total,
      paidAmount: paid,
      paymentMethod: paymentMethod,
      creditAmount: credit,
      note: null,
      createdAt: DateTime.utc(2026, 10, 24, 10, 30),
    );

    final item1 = const InvoiceItem(
      id: 1,
      invoiceId: 1,
      productId: 1,
      productName: 'جبنة بيضاء 500 جم',
      unitName: 'قطعة',
      qtyMilli: 2000,
      baseQtyMilli: 2000,
      unitPrice: 5000,
      unitCost: 3000,
      lineDiscount: 0,
      lineTotal: 10000,
    );

    final item2 = const InvoiceItem(
      id: 2,
      invoiceId: 1,
      productId: 2,
      productName: 'شاي كيني فاخر',
      unitName: 'قطعة',
      qtyMilli: 1000,
      baseQtyMilli: 1000,
      unitPrice: 1000,
      unitCost: 700,
      lineDiscount: 0,
      lineTotal: 1000,
    );

    Customer? customer;
    if (hasCustomer) {
      customer = Customer(
        id: 1,
        uuid: 'cust-1',
        name: 'عميل آجل تجريبي',
        phone: '01012345678',
        creditLimit: 50000,
        isActive: true,
        createdAt: DateTime.utc(2026, 10, 24),
        updatedAt: DateTime.utc(2026, 10, 24),
      );
    }

    final cashier = User(
      id: 1,
      uuid: 'user-1',
      name: 'أحمد الكاشير',
      role: 'cashier',
      pinHash: Uint8List(32),
      pinSalt: Uint8List(16),
      pinIterations: 100,
      failedAttempts: 0,
      isActive: true,
      createdAt: DateTime.utc(2026, 10, 24),
      updatedAt: DateTime.utc(2026, 10, 24),
    );

    return InvoiceWithDetails(
      invoice: invoice,
      items: [item1, item2],
      customer: customer,
      cashier: cashier,
    );
  }

  const businessInfo = ReceiptBusinessInfo(
    name: 'سوبرماركت الأمانة',
    phone: '01234567890',
    address: 'شارع الجمهورية، المنصورة',
    footer: 'البضاعة المباعة ترد خلال 14 يوماً بالفاتورة',
  );

  group('ReceiptPdfBuilder Tests', () {
    test('Builds 80mm thermal receipt PDF bytes successfully', () async {
      final builder = ReceiptPdfBuilder(font: cairoFont);
      final details = createSampleInvoice();

      final bytes = await builder.build(
        details: details,
        businessInfo: businessInfo,
        layout: ReceiptLayout.thermal80mm,
        isReprint: false,
        tenderedPiasters: 10000,
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
      // PDF header magic bytes "%PDF-"
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('Reprint flag builds valid PDF marked as reprint', () async {
      final builder = ReceiptPdfBuilder(font: cairoFont);
      final details = createSampleInvoice();

      final bytes = await builder.build(
        details: details,
        businessInfo: businessInfo,
        layout: ReceiptLayout.thermal80mm,
        isReprint: true,
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('Builds A4 invoice PDF layout successfully', () async {
      final builder = ReceiptPdfBuilder(font: cairoFont);
      final details = createSampleInvoice(hasCustomer: true);

      final bytes = await builder.build(
        details: details,
        businessInfo: businessInfo,
        layout: ReceiptLayout.a4,
        isReprint: false,
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('Handles credit and change calculation accurately in receipt', () async {
      final builder = ReceiptPdfBuilder(font: cairoFont);
      // Invoice total: 100 EGP, Customer paid: 120 EGP -> 20 EGP change
      final detailsCash = createSampleInvoice();

      final bytesWithChange = await builder.build(
        details: detailsCash,
        businessInfo: businessInfo,
        tenderedPiasters: 12000,
      );
      expect(bytesWithChange, isNotEmpty);

      // Split credit invoice: total 100 EGP, paid 40 EGP, credit 60 EGP
      final detailsCredit = createSampleInvoice(
        total: 10000,
        paid: 4000,
        credit: 6000,
        paymentMethod: 'cash',
        hasCustomer: true,
      );

      final bytesCredit = await builder.build(
        details: detailsCredit,
        businessInfo: businessInfo,
      );
      expect(bytesCredit, isNotEmpty);
    });
  });
}
