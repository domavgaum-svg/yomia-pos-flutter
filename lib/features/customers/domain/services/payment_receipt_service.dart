import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart'
    show ReceiptBusinessInfo, ReceiptLayout;
import '../models/ledger_models.dart';
import 'payment_receipt_pdf_builder.dart';

/// Service responsible for generating and printing/sharing customer payment receipts.
class PaymentReceiptService {
  PaymentReceiptService({
    required this.settingsRepo,
    pw.Font? font,
  }) : _cachedFont = font;

  final SettingsRepository settingsRepo;
  pw.Font? _cachedFont;

  Future<pw.Font> _loadFont() async {
    if (_cachedFont != null) return _cachedFont!;
    final fontData = await rootBundle.load('assets/fonts/Cairo.ttf');
    _cachedFont = pw.Font.ttf(fontData);
    return _cachedFont!;
  }

  ReceiptBusinessInfo _getBusinessInfo() {
    return ReceiptBusinessInfo(
      name: settingsRepo.getString(
        SettingsKeys.businessName,
        defaultValue: 'يومية / Yomia',
      ),
      phone: settingsRepo.getString(SettingsKeys.businessPhone),
      address: settingsRepo.getString(SettingsKeys.businessAddress),
      footer: settingsRepo.getString(SettingsKeys.receiptFooter),
      brandFooter: settingsRepo.getString(
        SettingsKeys.receiptBrandFooter,
        defaultValue: 'برنامج يومية لإدارة نقاط البيع',
      ),
    );
  }

  Future<Uint8List> generateReceiptPdf({
    required CustomerPaymentResult payment,
    ReceiptLayout layout = ReceiptLayout.thermal80mm,
  }) async {
    final font = await _loadFont();
    final builder = PaymentReceiptPdfBuilder(font: font);
    final businessInfo = _getBusinessInfo();

    return builder.build(
      payment: payment,
      businessInfo: businessInfo,
      layout: layout,
    );
  }

  Future<void> printReceipt({
    required CustomerPaymentResult payment,
    ReceiptLayout layout = ReceiptLayout.thermal80mm,
  }) async {
    final bytes = await generateReceiptPdf(
      payment: payment,
      layout: layout,
    );

    final pageFormat = layout == ReceiptLayout.thermal80mm
        ? const PdfPageFormat(
            80 * PdfPageFormat.mm,
            double.infinity,
            marginAll: 4 * PdfPageFormat.mm,
          )
        : PdfPageFormat.a4;

    await Printing.layoutPdf(
      name: 'payment-receipt-${payment.ledgerId}',
      format: pageFormat,
      onLayout: (PdfPageFormat format) async => bytes,
    );
  }

  Future<void> shareReceipt({
    required CustomerPaymentResult payment,
    ReceiptLayout layout = ReceiptLayout.thermal80mm,
  }) async {
    final bytes = await generateReceiptPdf(
      payment: payment,
      layout: layout,
    );

    await Printing.sharePdf(
      bytes: bytes,
      filename: 'receipt-${payment.ledgerId}.pdf',
    );
  }
}
