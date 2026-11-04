import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/money/money.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../models/invoice_with_details.dart';
import 'receipt_pdf_builder.dart';

class ReceiptService {
  ReceiptService({
    required this.settingsRepo,
    pw.Font? font,
    pw.Font? fontBold,
  })  : _cachedFont = font,
        _cachedBoldFont = fontBold;

  final SettingsRepository settingsRepo;
  pw.Font? _cachedFont;
  pw.Font? _cachedBoldFont;

  Future<pw.Font> _loadFont() async {
    if (_cachedFont != null) return _cachedFont!;
    final fontData = await rootBundle.load('assets/fonts/Cairo.ttf');
    _cachedFont = pw.Font.ttf(fontData);
    return _cachedFont!;
  }

  Future<pw.Font> _loadBoldFont() async {
    if (_cachedBoldFont != null) return _cachedBoldFont!;
    try {
      final boldData = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
      _cachedBoldFont = pw.Font.ttf(boldData);
    } catch (_) {
      _cachedBoldFont = await _loadFont();
    }
    return _cachedBoldFont!;
  }

  ReceiptBusinessInfo _getBusinessInfo() {
    final taxNum = settingsRepo.getString('tax_number');
    final crNum = settingsRepo.getString('commercial_register');

    return ReceiptBusinessInfo(
      name: settingsRepo.getString(SettingsKeys.businessName, defaultValue: 'يومية / Yomia'),
      phone: settingsRepo.getString(SettingsKeys.businessPhone),
      address: settingsRepo.getString(SettingsKeys.businessAddress),
      footer: settingsRepo.getString(SettingsKeys.receiptFooter),
      brandFooter: settingsRepo.getString(
        SettingsKeys.receiptBrandFooter,
        defaultValue: 'برنامج يومية لإدارة نقاط البيع',
      ),
      taxNumber: taxNum.isNotEmpty ? taxNum : null,
      commercialRegister: crNum.isNotEmpty ? crNum : null,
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
    final fontBold = await _loadBoldFont();
    final builder = ReceiptPdfBuilder(font: font, fontBold: fontBold);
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

    final businessInfo = _getBusinessInfo();
    final customerName = details.customer?.name ?? 'عميل نقدي';
    final totalFormatted = Money(details.invoice.total).format();

    await Printing.sharePdf(
      bytes: bytes,
      filename: 'فاتورة_${details.invoice.number}.pdf',
      subject: 'فاتورة رقم ${details.invoice.number} - ${businessInfo.name} ($customerName - $totalFormatted)',
    );
  }

  /// Composes a professional Arabic summary message for WhatsApp sharing.
  String buildWhatsAppMessage({
    required InvoiceWithDetails details,
    int? previousBalancePiasters,
  }) {
    final businessInfo = _getBusinessInfo();
    final inv = details.invoice;
    final customerName = details.customer?.name ?? 'العميل العزيز';

    final buffer = StringBuffer();
    buffer.writeln('السلام عليكم ورحمة الله وبركاته');
    buffer.writeln('السيد/ة: $customerName');
    buffer.writeln('مرفق تفاصيل فاتورة المبيعات رقم: ${inv.number}');
    buffer.writeln('المحل: ${businessInfo.name}');
    buffer.writeln('--------------------------');
    buffer.writeln('إجمالي الفاتورة: ${Money(inv.total).format()}');
    if (inv.paidAmount > 0) {
      buffer.writeln('المدفوع نقدًا: ${Money(inv.paidAmount).format()}');
    }
    if (inv.creditAmount > 0) {
      buffer.writeln('المتبقي آجل: ${Money(inv.creditAmount).format()}');
    }
    if (previousBalancePiasters != null) {
      final newBalance = previousBalancePiasters + inv.creditAmount;
      buffer.writeln('--------------------------');
      buffer.writeln('الرصيد السابق: ${Money(previousBalancePiasters.abs()).format()} (${previousBalancePiasters >= 0 ? "عليك" : "لك"})');
      buffer.writeln('إجمالي الرصيد المستحق: ${Money(newBalance.abs()).format()} (${newBalance >= 0 ? "عليك" : "لك"})');
    }
    buffer.writeln('--------------------------');
    if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty) {
      buffer.writeln('للتواصل والاستفسار: ${businessInfo.phone}');
    }
    buffer.write('شكراً لتعاملكم معنا 🙏');

    return buffer.toString();
  }

  /// Opens WhatsApp conversation with pre-filled message text.
  Future<bool> sendWhatsAppMessage({
    required String phone,
    required String message,
  }) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final international = cleanPhone.startsWith('0') ? '2$cleanPhone' : cleanPhone;
    final uri = Uri.parse('https://wa.me/$international?text=${Uri.encodeComponent(message)}');
    if (await canLaunchUrl(uri)) {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}
