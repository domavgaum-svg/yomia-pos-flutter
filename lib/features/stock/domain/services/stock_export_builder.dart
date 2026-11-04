import 'package:flutter/services.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/stock_models.dart';

/// Generates printable and shareable PDF documents and CSV files for inventory reports.
///
/// Implements requirements in `docs/07_ROADMAP.md §8.5` & `docs/04_SCREENS_AND_UX.md Screen S9`:
/// - Multi-page A4 PDF with Cairo Arabic RTL font
/// - Store branding, timestamp, and active filter indication
/// - Product inventory table (barcode, name, category, unit, stock, cost, total value, status)
/// - Total items, total units, and total inventory valuation summaries
/// - UTF-8 BOM CSV export compatible with Microsoft Excel and Google Sheets
class StockExportBuilder {
  const StockExportBuilder({
    this.font,
    this.fontBold,
  });

  const StockExportBuilder.csv()
      : font = null,
        fontBold = null;

  final pw.Font? font;
  final pw.Font? fontBold;

  pw.Font get _boldFont => fontBold ?? font ?? pw.Font.courier();
  pw.Font get _baseFont => font ?? pw.Font.courier();

  static Future<StockExportBuilder> create() async {
    final fontData = await rootBundle.load('assets/fonts/Cairo.ttf');
    final font = pw.Font.ttf(fontData);
    pw.Font fontBold = font;
    try {
      final boldData = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
      fontBold = pw.Font.ttf(boldData);
    } catch (_) {}
    return StockExportBuilder(font: font, fontBold: fontBold);
  }

  /// Builds a printable/shareable A4 PDF inventory list report.
  Future<Uint8List> buildPdf({
    required List<StockItemDetail> items,
    required ReceiptBusinessInfo businessInfo,
    required DateTime date,
    String? filterDescription,
    bool includeValuation = true,
  }) async {
    final pdf = pw.Document();
    final dateFormat = intl.DateFormat('yyyy/MM/dd hh:mm a');

    int totalValuationPiasters = 0;
    int lowStockCount = 0;
    int negativeStockCount = 0;

    for (final item in items) {
      if (item.valuationPiasters > 0) {
        totalValuationPiasters += item.valuationPiasters;
      }
      if (item.isNegativeStock) {
        negativeStockCount++;
      } else if (item.isLowStock) {
        lowStockCount++;
      }
    }

    final pageTheme = pw.PageTheme(
      pageFormat: PdfPageFormat.a4.copyWith(
        marginTop: 15 * PdfPageFormat.mm,
        marginBottom: 15 * PdfPageFormat.mm,
        marginLeft: 15 * PdfPageFormat.mm,
        marginRight: 15 * PdfPageFormat.mm,
      ),
      theme: pw.ThemeData.withFont(
        base: _baseFont,
        bold: _boldFont,
      ),
      textDirection: pw.TextDirection.rtl,
    );

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pageTheme,
        header: (context) => _buildHeader(
          businessInfo: businessInfo,
          dateFormatted: dateFormat.format(date),
          filterDescription: filterDescription,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          // KPI Summary Cards
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            margin: const pw.EdgeInsets.only(bottom: 12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryBox(
                  title: 'إجمالي الأصناف',
                  value: '${items.length}',
                ),
                _buildSummaryBox(
                  title: 'النواقص / سالب',
                  value: '$lowStockCount / $negativeStockCount',
                  valueColor: (lowStockCount > 0 || negativeStockCount > 0)
                      ? PdfColors.red700
                      : PdfColors.grey800,
                ),
                if (includeValuation)
                  _buildSummaryBox(
                    title: 'إجمالي قيمة المخزون',
                    value: Money(totalValuationPiasters).format(),
                    valueColor: PdfColors.teal800,
                  ),
              ],
            ),
          ),

          // Inventory Table
          pw.TableHelper.fromTextArray(
            headers: [
              'م',
              'الباركود',
              'اسم الصنف',
              'القسم',
              'الوحدة',
              'الرصيد',
              if (includeValuation) 'سعر التكلفة',
              if (includeValuation) 'إجمالي القيمة',
              'الحالة',
            ],
            data: List.generate(items.length, (index) {
              final item = items[index];
              final statusText = item.isNegativeStock
                  ? 'سالب'
                  : (item.isLowStock ? 'ناقص' : 'متوفر');

              return [
                '${index + 1}',
                item.barcode ?? '-',
                item.product.name,
                item.category?.name ?? 'بدون قسم',
                item.unit.name,
                Qty(item.stockMilli).format(),
                if (includeValuation) Money(item.product.costPrice).format(),
                if (includeValuation) Money(item.valuationPiasters).format(),
                statusText,
              ];
            }),
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(
              font: _boldFont,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFF00695C), // Brand Teal
            ),
            cellStyle: pw.TextStyle(font: _baseFont, fontSize: 8.5),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              if (includeValuation) 6: pw.Alignment.centerRight,
              if (includeValuation) 7: pw.Alignment.centerRight,
            },
            rowDecoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.5)),
            ),
          ),
          pw.SizedBox(height: 10),
        ],
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildHeader({
    required ReceiptBusinessInfo businessInfo,
    required String dateFormatted,
    String? filterDescription,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey400, width: 1)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'كشف أرصدة وتقييم المخزون',
                style: pw.TextStyle(
                  font: _boldFont,
                  fontSize: 16,
                  color: const PdfColor.fromInt(0xFF00695C),
                ),
              ),
              if (filterDescription != null && filterDescription.isNotEmpty)
                pw.Text(
                  'التصفية: $filterDescription',
                  style: pw.TextStyle(font: _baseFont, fontSize: 9, color: PdfColors.grey700),
                ),
              pw.Text(
                'تاريخ التقرير: $dateFormatted',
                style: pw.TextStyle(font: _baseFont, fontSize: 9, color: PdfColors.grey700),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                businessInfo.name,
                style: pw.TextStyle(font: _boldFont, fontSize: 13),
              ),
              if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty)
                pw.Text(
                  businessInfo.phone!,
                  style: pw.TextStyle(font: _baseFont, fontSize: 9, color: PdfColors.grey700),
                ),
              if (businessInfo.address != null && businessInfo.address!.isNotEmpty)
                pw.Text(
                  businessInfo.address!,
                  style: pw.TextStyle(font: _baseFont, fontSize: 9, color: PdfColors.grey700),
                ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSummaryBox({
    required String title,
    required String value,
    PdfColor? valueColor,
  }) {
    return pw.Column(
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(font: _baseFont, fontSize: 8.5, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          value,
          style: pw.TextStyle(
            font: _boldFont,
            fontSize: 12,
            color: valueColor ?? PdfColors.black,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildFooter(pw.Context context) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'نظام يومية - كاشير وإدارة المخزون',
            style: pw.TextStyle(font: _baseFont, fontSize: 8, color: PdfColors.grey600),
          ),
          pw.Text(
            'صفحة ${context.pageNumber} من ${context.pagesCount}',
            style: pw.TextStyle(font: _baseFont, fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  /// Builds a CSV string formatted with UTF-8 BOM (`\uFEFF`) for Excel compatibility.
  String buildCsv({
    required List<StockItemDetail> items,
    bool includeValuation = true,
  }) {
    final buffer = StringBuffer();
    // UTF-8 Byte Order Mark for Microsoft Excel Arabic support
    buffer.write('\uFEFF');

    // Header line
    if (includeValuation) {
      buffer.writeln(
        '"م","الباركود","اسم الصنف","القسم","الوحدة","الرصيد بالمخزن","سعر الشراء (ج.م)","إجمالي القيمة (ج.م)","الحد الأدنى","حالة المخزون"',
      );
    } else {
      buffer.writeln(
        '"م","الباركود","اسم الصنف","القسم","الوحدة","الرصيد بالمخزن","الحد الأدنى","حالة المخزون"',
      );
    }

    int totalValuationPiasters = 0;
    int totalStockMilli = 0;

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      totalStockMilli += item.stockMilli;
      if (item.valuationPiasters > 0) {
        totalValuationPiasters += item.valuationPiasters;
      }

      final statusText = item.isNegativeStock
          ? 'سالب'
          : (item.isLowStock ? 'ناقص' : 'متوفر');

      final barcode = _escapeCsv(item.barcode ?? '');
      final name = _escapeCsv(item.product.name);
      final category = _escapeCsv(item.category?.name ?? 'بدون قسم');
      final unit = _escapeCsv(item.unit.name);
      final stockFormatted = (item.stockMilli / 1000).toStringAsFixed(3);
      final minStockFormatted = (item.product.minStockMilli / 1000).toStringAsFixed(3);

      if (includeValuation) {
        final costPounds = (item.product.costPrice / 100).toStringAsFixed(2);
        final valuePounds = (item.valuationPiasters / 100).toStringAsFixed(2);

        buffer.writeln(
          '${i + 1},"$barcode","$name","$category","$unit",$stockFormatted,$costPounds,$valuePounds,$minStockFormatted,"$statusText"',
        );
      } else {
        buffer.writeln(
          '${i + 1},"$barcode","$name","$category","$unit",$stockFormatted,$minStockFormatted,"$statusText"',
        );
      }
    }

    // Totals row
    if (includeValuation) {
      final totalStockFormatted = (totalStockMilli / 1000).toStringAsFixed(3);
      final totalValueFormatted = (totalValuationPiasters / 100).toStringAsFixed(2);
      buffer.writeln(
        '"الإجمالي","","${items.length} صنف","","",$totalStockFormatted,"",$totalValueFormatted,"",""',
      );
    }

    return buffer.toString();
  }

  static String _escapeCsv(String value) {
    return value.replaceAll('"', '""');
  }
}
