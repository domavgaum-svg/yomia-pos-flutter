import 'package:flutter/services.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../reports/domain/services/report_pdf_builder.dart' show ReportPdfLayout;
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/stock_receipt_models.dart';

class StockReceiptPdfBuilder {
  const StockReceiptPdfBuilder({
    required this.font,
    this.fontBold,
  });

  final pw.Font font;
  final pw.Font? fontBold;

  pw.Font get _boldFont => fontBold ?? font;

  static Future<StockReceiptPdfBuilder> create() async {
    final fontData = await rootBundle.load('assets/fonts/Cairo.ttf');
    final font = pw.Font.ttf(fontData);
    pw.Font fontBold = font;
    try {
      final boldData = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
      fontBold = pw.Font.ttf(boldData);
    } catch (_) {}
    return StockReceiptPdfBuilder(font: font, fontBold: fontBold);
  }

  /// Builds a printable/shareable PDF document for a goods receipt.
  Future<Uint8List> build({
    required StockReceiptWithDetails data,
    required ReceiptBusinessInfo businessInfo,
    ReportPdfLayout layout = ReportPdfLayout.a4,
  }) async {
    final pdf = pw.Document();

    final pageFormat = layout == ReportPdfLayout.thermal80mm
        ? const PdfPageFormat(
            80 * PdfPageFormat.mm,
            double.infinity,
            marginAll: 4 * PdfPageFormat.mm,
          )
        : PdfPageFormat.a4.copyWith(
            marginTop: 15 * PdfPageFormat.mm,
            marginBottom: 15 * PdfPageFormat.mm,
            marginLeft: 15 * PdfPageFormat.mm,
            marginRight: 15 * PdfPageFormat.mm,
          );

    if (layout == ReportPdfLayout.thermal80mm) {
      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: font, bold: _boldFont),
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: _buildThermalContent(data, businessInfo),
          ),
        ),
      );
    } else {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: pageFormat,
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: font, bold: _boldFont),
          header: (context) => _buildA4Header(data, businessInfo),
          footer: (context) => _buildA4Footer(context),
          build: (context) => _buildA4Content(data),
        ),
      );
    }

    return pdf.save();
  }

  pw.Widget _buildA4Header(StockReceiptWithDetails data, ReceiptBusinessInfo business) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd - hh:mm a');

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  business.name,
                  style: pw.TextStyle(font: _boldFont, fontSize: 16),
                ),
                if (business.phone != null && business.phone!.isNotEmpty)
                  pw.Text('هاتف: ${business.phone!}', style: pw.TextStyle(font: font, fontSize: 10)),
                if (business.address != null && business.address!.isNotEmpty)
                  pw.Text('العنوان: ${business.address!}', style: pw.TextStyle(font: font, fontSize: 10)),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.teal,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    'إذن استلام بضاعة',
                    style: pw.TextStyle(font: _boldFont, fontSize: 13, color: PdfColors.white),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text('رقم الإذن: ${data.receipt.number}', style: pw.TextStyle(font: _boldFont, fontSize: 11)),
                pw.Text('التاريخ: ${dateFormat.format(data.receipt.createdAt)}', style: pw.TextStyle(font: font, fontSize: 9)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.circular(4),
            border: pw.Border.all(color: PdfColors.grey300),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('المورد: ${data.supplier?.name ?? 'بدون مورد (استلام مباشر)'}', style: pw.TextStyle(font: _boldFont, fontSize: 11)),
                  if (data.supplier?.phone != null)
                    pw.Text('هاتف المورد: ${data.supplier!.phone!}', style: pw.TextStyle(font: font, fontSize: 10)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('المستلم: ${data.user.name}', style: pw.TextStyle(font: font, fontSize: 10)),
                  if (data.receipt.note != null && data.receipt.note!.isNotEmpty)
                    pw.Text('ملاحظات: ${data.receipt.note!}', style: pw.TextStyle(font: font, fontSize: 10)),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 12),
        pw.Divider(color: PdfColors.teal, thickness: 1.5),
        pw.SizedBox(height: 6),
      ],
    );
  }

  List<pw.Widget> _buildA4Content(StockReceiptWithDetails data) {
    const headers = ['#', 'الصنف', 'العبوة / الوحدة', 'الكمية', 'تكلفة الوحدة', 'إجمالي التكلفة'];

    final rows = <List<String>>[];
    for (int i = 0; i < data.items.length; i++) {
      final item = data.items[i];
      rows.add([
        '${i + 1}',
        item.product.name,
        item.displayUnitName,
        item.qty.format(),
        '${item.unitCost.formatPounds()} ج.م',
        '${item.lineTotal.formatPounds()} ج.م',
      ]);
    }

    return [
      pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows,
        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
        headerStyle: pw.TextStyle(font: _boldFont, fontSize: 9, color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.teal),
        cellStyle: pw.TextStyle(font: font, fontSize: 9),
        cellAlignment: pw.Alignment.center,
        headerAlignment: pw.Alignment.center,
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      ),
      pw.SizedBox(height: 12),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.end,
        children: [
          pw.Container(
            width: 200,
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.teal),
              borderRadius: pw.BorderRadius.circular(4),
              color: PdfColors.teal50,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('إجمالي التكلفة:', style: pw.TextStyle(font: _boldFont, fontSize: 11)),
                pw.Text(
                  '${data.totalCost.formatPounds()} ج.م',
                  style: pw.TextStyle(font: _boldFont, fontSize: 13, color: PdfColors.teal900),
                ),
              ],
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 24),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            children: [
              pw.Text('توقيع المستلم', style: pw.TextStyle(font: _boldFont, fontSize: 10)),
              pw.SizedBox(height: 25),
              pw.Text('................................', style: pw.TextStyle(font: font, fontSize: 10)),
            ],
          ),
          pw.Column(
            children: [
              pw.Text('توقيع المورد / المندوب', style: pw.TextStyle(font: _boldFont, fontSize: 10)),
              pw.SizedBox(height: 25),
              pw.Text('................................', style: pw.TextStyle(font: font, fontSize: 10)),
            ],
          ),
        ],
      ),
    ];
  }

  pw.Widget _buildA4Footer(pw.Context context) {
    return pw.Column(
      children: [
        pw.Divider(color: PdfColors.grey300),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'صفحة ${context.pageNumber} من ${context.pagesCount}',
              style: pw.TextStyle(font: font, fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Text(
              'تطبيق يومية (Yomia POS) - نظام إدارة المخازن والمبيعات',
              style: pw.TextStyle(font: font, fontSize: 8, color: PdfColors.grey600),
            ),
          ],
        ),
      ],
    );
  }

  List<pw.Widget> _buildThermalContent(StockReceiptWithDetails data, ReceiptBusinessInfo business) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd hh:mm a');

    return [
      pw.Center(
        child: pw.Text(
          business.name,
          style: pw.TextStyle(font: _boldFont, fontSize: 13),
        ),
      ),
      pw.Center(
        child: pw.Text(
          'إذن استلام بضاعة',
          style: pw.TextStyle(font: _boldFont, fontSize: 11),
        ),
      ),
      pw.Center(
        child: pw.Text(
          data.receipt.number,
          style: pw.TextStyle(font: _boldFont, fontSize: 11),
        ),
      ),
      pw.Divider(thickness: 0.5),
      pw.Text('التاريخ: ${dateFormat.format(data.receipt.createdAt)}', style: pw.TextStyle(font: font, fontSize: 8)),
      pw.Text('المورد: ${data.supplier?.name ?? 'بدون مورد'}', style: pw.TextStyle(font: font, fontSize: 8)),
      pw.Text('المستلم: ${data.user.name}', style: pw.TextStyle(font: font, fontSize: 8)),
      pw.Divider(thickness: 0.5),
      ...data.items.map(
        (item) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  '${item.product.name} (${item.qty.format()} ${item.displayUnitName})',
                  style: pw.TextStyle(font: font, fontSize: 8),
                ),
              ),
              pw.Text(
                '${item.lineTotal.formatPounds()} ج.م',
                style: pw.TextStyle(font: _boldFont, fontSize: 8),
              ),
            ],
          ),
        ),
      ),
      pw.Divider(thickness: 0.5),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('الإجمالي:', style: pw.TextStyle(font: _boldFont, fontSize: 9)),
          pw.Text(
            '${data.totalCost.formatPounds()} ج.م',
            style: pw.TextStyle(font: _boldFont, fontSize: 10),
          ),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Center(
        child: pw.Text(
          'توقيع المستلم: ....................',
          style: pw.TextStyle(font: font, fontSize: 8),
        ),
      ),
    ];
  }
}
