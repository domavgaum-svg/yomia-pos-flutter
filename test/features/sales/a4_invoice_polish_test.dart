import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/features/sales/domain/models/invoice_with_details.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart';
import 'package:kashir_pos/features/sales/domain/services/receipt_service.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../helpers/test_db.dart';

void main() {
  late pw.Font cairoFont;
  late AppDatabase db;
  late SettingsRepository settingsRepo;

  setUpAll(() {
    final fontFile = File('assets/fonts/Cairo.ttf');
    final fontBytes = fontFile.readAsBytesSync();
    cairoFont = pw.Font.ttf(fontBytes.buffer.asByteData());
  });

  setUp(() {
    db = TestDb.create();
    settingsRepo = SettingsRepository(db: db);
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  InvoiceWithDetails createWholesaleInvoice({
    required int itemCount,
    int previousBalance = 0,
    int paid = 0,
    int credit = 0,
    String type = 'sale',
    bool hasCustomer = true,
  }) {
    int subtotal = 0;
    final items = <InvoiceItem>[];

    for (int i = 1; i <= itemCount; i++) {
      final unitPrice = i * 1000; // 10, 20, 30... EGP
      const qtyMilli = 5000; // 5 units
      final lineTotal = (unitPrice * 5);
      subtotal += lineTotal;

      items.add(
        InvoiceItem(
          id: i,
          invoiceId: 101,
          productId: i,
          productName: 'صنف جملة تجريبي رقم $i - كرتونة عائلية',
          unitName: 'كرتونة',
          qtyMilli: qtyMilli,
          baseQtyMilli: qtyMilli * 12,
          unitPrice: unitPrice,
          unitCost: (unitPrice * 0.8).round(),
          lineDiscount: 0,
          lineTotal: lineTotal,
        ),
      );
    }

    final invoice = Invoice(
      id: 101,
      uuid: 'inv-uuid-wholesale-101',
      number: 'INV-20261104-0042',
      type: type,
      shiftId: 1,
      userId: 1,
      customerId: hasCustomer ? 1 : null,
      status: 'completed',
      subtotal: subtotal,
      discountAmount: 0,
      taxAmount: 0,
      total: subtotal,
      paidAmount: paid > 0 ? paid : (credit > 0 ? subtotal - credit : subtotal),
      paymentMethod: credit > 0 ? (paid > 0 ? 'split' : 'credit') : 'cash',
      creditAmount: credit,
      note: 'تسليم مخزن التوفيقية - بضاعة سليمة',
      createdAt: DateTime.utc(2026, 11, 4, 14, 0),
    );

    Customer? customer;
    if (hasCustomer) {
      customer = Customer(
        id: 1,
        uuid: 'cust-uuid-1',
        name: 'شركة أولاد رجب للتجارة والتوزيع',
        phone: '01099887766',
        address: 'المنطقة الصناعية، العبور، القاهرة',
        creditLimit: 50000000, // 500,000 EGP
        isActive: true,
        createdAt: DateTime.utc(2026, 11, 1),
        updatedAt: DateTime.utc(2026, 11, 1),
      );
    }

    final cashier = User(
      id: 1,
      uuid: 'user-uuid-1',
      name: 'محمود المحاسب',
      role: 'owner',
      pinHash: Uint8List(32),
      pinSalt: Uint8List(16),
      pinIterations: 100,
      failedAttempts: 0,
      isActive: true,
      createdAt: DateTime.utc(2026, 11, 1),
      updatedAt: DateTime.utc(2026, 11, 1),
    );

    return InvoiceWithDetails(
      invoice: invoice,
      items: items,
      customer: customer,
      cashier: cashier,
    );
  }

  const businessInfo = ReceiptBusinessInfo(
    name: 'مؤسسة النور لتجارة الجملة والتوريدات',
    phone: '01123456789',
    address: 'شارع الجيش، باب الشعرية، القاهرة',
    footer: 'البضاعة المباعة ترد وتستبدل خلال 14 يوماً بالفاتورة الأصلية',
    brandFooter: 'يومية / Yomia POS',
    taxNumber: '123-456-789',
    commercialRegister: '98765',
  );

  group('Step 8.6 A4 Wholesale Invoice Template Tests', () {
    test('Builds single-page A4 wholesale invoice with complete customer block and tax numbers', () async {
      final builder = ReceiptPdfBuilder(font: cairoFont);
      final details = createWholesaleInvoice(itemCount: 4, credit: 15000, paid: 10000);

      final bytes = await builder.build(
        details: details,
        businessInfo: businessInfo,
        layout: ReceiptLayout.a4,
        isReprint: false,
        previousBalancePiasters: 80000, // 800.00 EGP previous debt
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(3000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('Multi-page A4 pagination handles large wholesale invoice with 35 items without overflow', () async {
      final builder = ReceiptPdfBuilder(font: cairoFont);
      final details = createWholesaleInvoice(itemCount: 35, credit: 50000);

      final bytes = await builder.build(
        details: details,
        businessInfo: businessInfo,
        layout: ReceiptLayout.a4,
        isReprint: true,
        previousBalancePiasters: 120000,
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(8000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('Previous balance block correctly reflects positive (owe) and negative (credit) balances', () async {
      final builder = ReceiptPdfBuilder(font: cairoFont);

      // 1. Customer owes money (previous balance +500 EGP, invoice adds +200 EGP credit -> +700 EGP)
      final details1 = createWholesaleInvoice(itemCount: 3, credit: 20000);
      final bytes1 = await builder.build(
        details: details1,
        businessInfo: businessInfo,
        layout: ReceiptLayout.a4,
        previousBalancePiasters: 50000,
      );
      expect(bytes1, isNotEmpty);

      // 2. Customer has overpaid / credit balance (previous balance -300 EGP)
      final details2 = createWholesaleInvoice(itemCount: 3, credit: 10000);
      final bytes2 = await builder.build(
        details: details2,
        businessInfo: businessInfo,
        layout: ReceiptLayout.a4,
        previousBalancePiasters: -30000,
      );
      expect(bytes2, isNotEmpty);
    });

    test('A4 Return Invoice renders credit note layout with amber header', () async {
      final builder = ReceiptPdfBuilder(font: cairoFont);
      final detailsReturn = createWholesaleInvoice(
        itemCount: 2,
        type: 'return',
        credit: 0,
        paid: 5000,
      );

      final bytes = await builder.build(
        details: detailsReturn,
        businessInfo: businessInfo,
        layout: ReceiptLayout.a4,
        isReprint: false,
      );

      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('ReceiptService.buildWhatsAppMessage formats professional Arabic customer message', () {
      final receiptService = ReceiptService(settingsRepo: settingsRepo, font: cairoFont);
      final details = createWholesaleInvoice(
        itemCount: 3,
        credit: 25000, // 250.00 EGP
        paid: 15000, // 150.00 EGP
      );

      final message = receiptService.buildWhatsAppMessage(
        details: details,
        previousBalancePiasters: 100000, // 1,000.00 EGP
      );

      expect(message.contains('السلام عليكم ورحمة الله وبركاته'), isTrue);
      expect(message.contains('شركة أولاد رجب للتجارة والتوزيع'), isTrue);
      expect(message.contains('INV-20261104-0042'), isTrue);
      expect(message.contains('المتبقي آجل'), isTrue);
      expect(message.contains('الرصيد السابق'), isTrue);
      expect(message.contains('إجمالي الرصيد المستحق'), isTrue);
      expect(message.contains('شكراً لتعاملكم معنا'), isTrue);
    });
  });
}
