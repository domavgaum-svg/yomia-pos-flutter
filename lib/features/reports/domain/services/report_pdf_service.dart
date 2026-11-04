import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/report_models.dart';
import '../models/wholesale_report_models.dart';
import 'report_pdf_builder.dart';
import 'wholesale_report_export_builder.dart';

/// Service managing PDF generation, printing, and sharing for Z-Reports and Day Reports.
class ReportPdfService {
  ReportPdfService({
    required this.settingsRepo,
    pw.Font? font,
    pw.Font? fontBold,
  })  : _cachedFont = font,
        _cachedFontBold = fontBold;

  final SettingsRepository settingsRepo;
  pw.Font? _cachedFont;
  pw.Font? _cachedFontBold;

  Future<void> _loadFonts() async {
    if (_cachedFont != null && _cachedFontBold != null) return;
    final fontData = await rootBundle.load('assets/fonts/Cairo.ttf');
    _cachedFont = pw.Font.ttf(fontData);
    // Cairo.ttf acts as both regular and bold if separate bold asset is not present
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

  ReportPdfBuilder _createBuilder() {
    return ReportPdfBuilder(
      font: _cachedFont!,
      fontBold: _cachedFontBold,
    );
  }

  // ---------------------------------------------------------------------------
  // Shift (Z) Report
  // ---------------------------------------------------------------------------

  Future<Uint8List> generateShiftZReportPdf({
    required ZReportData data,
    ReportPdfLayout layout = ReportPdfLayout.thermal80mm,
  }) async {
    await _loadFonts();
    final builder = _createBuilder();
    return builder.buildShiftZReportPdf(
      data: data,
      businessInfo: getBusinessInfo(),
      layout: layout,
    );
  }

  Future<void> printShiftZReport({
    required ZReportData data,
    ReportPdfLayout layout = ReportPdfLayout.thermal80mm,
  }) async {
    final bytes = await generateShiftZReportPdf(data: data, layout: layout);
    final format = layout == ReportPdfLayout.thermal80mm
        ? const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity)
        : PdfPageFormat.a4;

    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'z_report_shift_${data.shiftId}',
      format: format,
    );
  }

  Future<void> shareShiftZReport({
    required ZReportData data,
    ReportPdfLayout layout = ReportPdfLayout.thermal80mm,
  }) async {
    final bytes = await generateShiftZReportPdf(data: data, layout: layout);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'z_report_shift_${data.shiftId}.pdf',
    );
  }

  // ---------------------------------------------------------------------------
  // Day Report
  // ---------------------------------------------------------------------------

  Future<Uint8List> generateDayReportPdf({
    required DayReportData data,
    ReportPdfLayout layout = ReportPdfLayout.a4,
  }) async {
    await _loadFonts();
    final builder = _createBuilder();
    return builder.buildDayReportPdf(
      data: data,
      businessInfo: getBusinessInfo(),
      layout: layout,
    );
  }

  Future<void> printDayReport({
    required DayReportData data,
    ReportPdfLayout layout = ReportPdfLayout.a4,
  }) async {
    final bytes = await generateDayReportPdf(data: data, layout: layout);
    final format = layout == ReportPdfLayout.thermal80mm
        ? const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity)
        : PdfPageFormat.a4;

    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'day_report_${data.period.type.name}',
      format: format,
    );
  }

  Future<void> shareDayReport({
    required DayReportData data,
    ReportPdfLayout layout = ReportPdfLayout.a4,
  }) async {
    final bytes = await generateDayReportPdf(data: data, layout: layout);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'day_report_${data.period.type.name}.pdf',
    );
  }

  // ---------------------------------------------------------------------------
  // Wholesale Report
  // ---------------------------------------------------------------------------

  Future<Uint8List> generateWholesaleReportPdf({
    required WholesaleReportsData data,
    bool includeCosts = true,
  }) async {
    final builder = await WholesaleReportExportBuilder.create();
    return builder.buildPdf(
      data: data,
      businessInfo: getBusinessInfo(),
      includeCosts: includeCosts,
    );
  }

  Future<void> printWholesaleReport({
    required WholesaleReportsData data,
    bool includeCosts = true,
  }) async {
    final bytes = await generateWholesaleReportPdf(data: data, includeCosts: includeCosts);
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'wholesale_report_${data.period.type.name}',
      format: PdfPageFormat.a4,
    );
  }

  Future<void> shareWholesaleReport({
    required WholesaleReportsData data,
    bool includeCosts = true,
  }) async {
    final bytes = await generateWholesaleReportPdf(data: data, includeCosts: includeCosts);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'wholesale_report_${data.period.type.name}.pdf',
    );
  }
}
