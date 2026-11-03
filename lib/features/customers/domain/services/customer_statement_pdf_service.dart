import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/ledger_models.dart';
import 'customer_statement_pdf_builder.dart';

/// Service responsible for generating and printing/sharing customer account statements in A4 PDF.
class CustomerStatementPdfService {
  CustomerStatementPdfService({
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

  Future<Uint8List> generateStatementPdf({
    required CustomerStatement statement,
    String? periodLabel,
  }) async {
    final font = await _loadFont();
    final builder = CustomerStatementPdfBuilder(font: font);
    final businessInfo = _getBusinessInfo();

    return builder.build(
      statement: statement,
      businessInfo: businessInfo,
      periodLabel: periodLabel,
    );
  }

  Future<void> printStatement({
    required CustomerStatement statement,
    String? periodLabel,
  }) async {
    final bytes = await generateStatementPdf(
      statement: statement,
      periodLabel: periodLabel,
    );

    await Printing.layoutPdf(
      name: 'statement-${statement.customerId}',
      format: PdfPageFormat.a4,
      onLayout: (PdfPageFormat format) async => bytes,
    );
  }

  Future<void> shareStatement({
    required CustomerStatement statement,
    String? periodLabel,
  }) async {
    final bytes = await generateStatementPdf(
      statement: statement,
      periodLabel: periodLabel,
    );

    await Printing.sharePdf(
      bytes: bytes,
      filename: 'customer-statement-${statement.customerId}.pdf',
    );
  }
}
