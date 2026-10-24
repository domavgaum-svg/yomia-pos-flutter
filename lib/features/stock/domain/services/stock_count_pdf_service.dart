import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../reports/domain/services/report_pdf_builder.dart' show ReportPdfLayout;
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/stock_count_models.dart';
import 'stock_count_pdf_builder.dart';

class StockCountPdfService {
  StockCountPdfService({required this.settingsRepo});

  final SettingsRepository settingsRepo;
  pw.Font? _cachedFont;
  pw.Font? _cachedFontBold;

  Future<void> _loadFonts() async {
    if (_cachedFont != null && _cachedFontBold != null) return;
    final fontData = await rootBundle.load('assets/fonts/Cairo.ttf');
    _cachedFont = pw.Font.ttf(fontData);
    _cachedFontBold = _cachedFont;
  }

  ReceiptBusinessInfo getBusinessInfo() {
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

  StockCountPdfBuilder _createBuilder() {
    return StockCountPdfBuilder(
      font: _cachedFont!,
      fontBold: _cachedFontBold,
    );
  }

  /// Direct print flow for stock count.
  Future<void> printStockCount({
    required StockCountReviewData data,
    ReportPdfLayout layout = ReportPdfLayout.a4,
  }) async {
    await _loadFonts();
    final businessInfo = getBusinessInfo();
    final builder = _createBuilder();

    final pdfBytes = await builder.buildStockCountPdf(
      data: data,
      businessInfo: businessInfo,
      layout: layout,
    );

    await Printing.layoutPdf(
      name: 'Stock_Count_${data.count.number}.pdf',
      format: layout == ReportPdfLayout.thermal80mm
          ? const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity)
          : PdfPageFormat.a4,
      onLayout: (format) async => pdfBytes,
    );
  }

  /// System share flow (WhatsApp, Drive, Email) for stock count.
  Future<void> shareStockCount({
    required StockCountReviewData data,
    ReportPdfLayout layout = ReportPdfLayout.a4,
  }) async {
    await _loadFonts();
    final businessInfo = getBusinessInfo();
    final builder = _createBuilder();

    final pdfBytes = await builder.buildStockCountPdf(
      data: data,
      businessInfo: businessInfo,
      layout: layout,
    );

    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: 'تقرير_جرد_${data.count.number}.pdf',
    );
  }
}
