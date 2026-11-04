import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../models/invoice_with_details.dart';
import 'receipt_pdf_builder.dart';

class ReceiptService {
  ReceiptService({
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
      name: settingsRepo.getString(SettingsKeys.businessName, defaultValue: 'يومية / Yomia'),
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
    required InvoiceWithDetails details,
    ReceiptLayout layout = ReceiptLayout.thermal80mm,
    bool isReprint = false,
    int? tenderedPiasters,
    int? previousBalancePiasters,
  }) async {
    final font = await _loadFont();
    final builder = ReceiptPdfBuilder(font: font);
    final businessInfo = _getBusinessInfo();

    return builder.build(
      details: details,
      businessInfo: businessInfo,
      layout: layout,
      isReprint: isReprint,
      tenderedPiasters: tenderedPiasters,
      previousBalancePiasters: previousBalancePiasters,
    );
  }

  Future<void> printReceipt({
    required InvoiceWithDetails details,
    ReceiptLayout layout = ReceiptLayout.thermal80mm,
    bool isReprint = false,
    int? tenderedPiasters,
    int? previousBalancePiasters,
  }) async {
    final bytes = await generateReceiptPdf(
      details: details,
      layout: layout,
      isReprint: isReprint,
      tenderedPiasters: tenderedPiasters,
      previousBalancePiasters: previousBalancePiasters,
    );

    final pageFormat = layout == ReceiptLayout.thermal80mm
        ? const PdfPageFormat(
            80 * PdfPageFormat.mm,
            double.infinity,
            marginAll: 4 * PdfPageFormat.mm,
          )
        : PdfPageFormat.a4;

    await Printing.layoutPdf(
      onLayout: (_) => bytes,
      name: 'Receipt_${details.invoice.number}',
      format: pageFormat,
    );
  }

  Future<void> shareReceipt({
    required InvoiceWithDetails details,
    ReceiptLayout layout = ReceiptLayout.thermal80mm,
    bool isReprint = false,
    int? tenderedPiasters,
    int? previousBalancePiasters,
  }) async {
    final bytes = await generateReceiptPdf(
      details: details,
      layout: layout,
      isReprint: isReprint,
      tenderedPiasters: tenderedPiasters,
      previousBalancePiasters: previousBalancePiasters,
    );

    await Printing.sharePdf(
      bytes: bytes,
      filename: 'فاتورة_${details.invoice.number}.pdf',
    );
  }
}
