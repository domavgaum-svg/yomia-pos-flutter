import 'dart:typed_data';

import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/money/money.dart';
import '../../../reports/domain/services/report_pdf_builder.dart' show ReportPdfLayout;
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/stock_count_models.dart';

class StockCountPdfBuilder {
  const StockCountPdfBuilder({
    required this.font,
    this.fontBold,
  });

  final pw.Font font;
  final pw.Font? fontBold;

  pw.Font get _boldFont => fontBold ?? font;

  /// Generates a printable and shareable PDF report for a stock count.
  Future<Uint8List> buildStockCountPdf({
    required StockCountReviewData data,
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
          build: (context) => _buildA4Content(data, businessInfo),
        ),
      );
    }

    return pdf.save();
  }

  List<pw.Widget> _buildThermalContent(
    StockCountReviewData data,
    ReceiptBusinessInfo businessInfo,
  ) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd HH:mm');
    final startedStr = dateFormat.format(data.count.startedAt.toLocal());

    return [
      pw.Center(
        child: pw.Text(
          businessInfo.name,
          style: pw.TextStyle(font: _boldFont, fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
      ),
      pw.SizedBox(height: 3),
      pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
      pw.Center(
        child: pw.Text(
          'تقرير جرد المخزن',
          style: pw.TextStyle(font: _boldFont, fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
      ),
      pw.Center(
        child: pw.Text(
          'رقم: #${data.count.number} (${data.scope.label})',
          style: const pw.TextStyle(fontSize: 9),
        ),
      ),
      pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),

      _buildThermalRow('القائم بالجرد:', data.startedByName, fontSize: 8),
      _buildThermalRow('تاريخ البدء:', startedStr, fontSize: 8),
      _buildThermalRow('الحالة:', data.status.label, fontSize: 8),
      if (data.confirmedByName != null)
        _buildThermalRow('معتمد من:', data.confirmedByName!, fontSize: 8),

      pw.SizedBox(height: 6),
      pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),

      // Summary
      pw.Text(
        'ملخص الفروقات:',
        style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
      ),
      _buildThermalRow('إجمالي الأصناف:', '${data.countedItems.length}', fontSize: 8),
      _buildThermalRow('أصناف بها عجز (-):', '${data.shortages.length}', fontSize: 8),
      _buildThermalRow('أصناف بها زيادة (+):', '${data.overages.length}', fontSize: 8),
      _buildThermalRow('أصناف مطابقة:', '${data.matched.length}', fontSize: 8),
      _buildThermalRow('قيمة العجز:', data.totalShortageValue.format(), fontSize: 8),
      _buildThermalRow('قيمة الزيادة:', data.totalOverageValue.format(), fontSize: 8),
      _buildThermalRow('صافي الفارق:', data.netDiffValue.format(), fontSize: 8),

      pw.SizedBox(height: 6),
      pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),

      // Counted Items Table
      pw.Text(
        'تفاصيل الأصناف المجرودة:',
        style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 4),

      ...data.countedItems.map((item) {
        final diffStr = '${item.diffQty.format()} ${item.unitName}';
        final sign = item.isOverage ? '+' : '';
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              item.productName,
              style: pw.TextStyle(font: _boldFont, fontSize: 8, fontWeight: pw.FontWeight.bold),
            ),
            _buildThermalRow(
              'س: ${item.systemQty.format()} | ج: ${item.countedQty.format()}',
              'فارق: $sign$diffStr (${item.diffValue.format()})',
              fontSize: 7.5,
            ),
            pw.SizedBox(height: 2),
          ],
        );
      }),

      pw.SizedBox(height: 6),
      pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
      pw.Center(
        child: pw.Text(
          businessInfo.brandFooter ?? 'برنامج يومية لإدارة نقاط البيع',
          style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
        ),
      ),
    ];
  }

  List<pw.Widget> _buildA4Content(
    StockCountReviewData data,
    ReceiptBusinessInfo businessInfo,
  ) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd HH:mm');
    final startedStr = dateFormat.format(data.count.startedAt.toLocal());
    final confirmedStr = data.count.confirmedAt != null
        ? dateFormat.format(data.count.confirmedAt!.toLocal())
        : '—';

    return [
      // Header
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                businessInfo.name,
                style: pw.TextStyle(font: _boldFont, fontSize: 20, fontWeight: pw.FontWeight.bold),
              ),
              if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty)
                pw.Text('هاتف: ${businessInfo.phone}', style: const pw.TextStyle(fontSize: 10)),
              if (businessInfo.address != null && businessInfo.address!.isNotEmpty)
                pw.Text('العنوان: ${businessInfo.address}', style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'تقرير جرد المخزن (Stock Count)',
                style: pw.TextStyle(font: _boldFont, fontSize: 16, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 4),
              pw.Text('رقم الإذن: #${data.count.number}', style: const pw.TextStyle(fontSize: 11)),
              pw.Text('نوع الجرد: ${data.scope.label}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('الحالة: ${data.status.label}', style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Divider(thickness: 1.5),

      // Meta info bar
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: const pw.BoxDecoration(
          color: PdfColors.grey100,
          borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('القائم بالجرد: ${data.startedByName}', style: const pw.TextStyle(fontSize: 10)),
            pw.Text('تاريخ البدء: $startedStr', style: const pw.TextStyle(fontSize: 10)),
            if (data.confirmedByName != null)
              pw.Text('معتمد من: ${data.confirmedByName}', style: const pw.TextStyle(fontSize: 10)),
            pw.Text('تاريخ الاعتماد: $confirmedStr', style: const pw.TextStyle(fontSize: 10)),
          ],
        ),
      ),
      pw.SizedBox(height: 14),

      // KPI Metric Cards
      pw.Row(
        children: [
          pw.Expanded(
            child: _buildA4KpiCard(
              'أصناف تم جردها',
              '${data.countedItems.length}',
              PdfColors.blueGrey800,
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildA4KpiCard(
              'أصناف العجز (-)',
              '${data.shortages.length}',
              PdfColors.red700,
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildA4KpiCard(
              'قيمة العجز',
              data.totalShortageValue.format(),
              PdfColors.red700,
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildA4KpiCard(
              'أصناف الزيادة (+)',
              '${data.overages.length}',
              PdfColors.green700,
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildA4KpiCard(
              'قيمة الزيادة',
              data.totalOverageValue.format(),
              PdfColors.green700,
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 16),

      // Counted Items Table
      pw.Text(
        'بيان الأصناف المجرودة والفروقات:',
        style: pw.TextStyle(font: _boldFont, fontSize: 12, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 6),

      pw.TableHelper.fromTextArray(
        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
        headerStyle: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        cellStyle: const pw.TextStyle(fontSize: 8.5),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        headers: [
          '#',
          'الصنف',
          'الوحدة',
          'رصيد النظام',
          'الرصيد الفعلي',
          'الفارق',
          'سعر التكلفة',
          'قيمة الفارق',
          'الحالة',
        ],
        data: List.generate(data.countedItems.length, (index) {
          final item = data.countedItems[index];
          final sign = item.isOverage ? '+' : '';
          final diffStr = '$sign${item.diffQty.format()}';
          final statusStr = item.isMatched ? 'مطابق' : (item.isShortage ? 'عجز' : 'زيادة');

          return [
            '${index + 1}',
            item.productName,
            item.unitName,
            item.systemQty.format(),
            item.countedQty.format(),
            diffStr,
            Money(item.unitCost).format(),
            item.diffValue.format(),
            statusStr,
          ];
        }),
      ),

      // Uncounted items if any
      if (data.uncountedProducts.isNotEmpty) ...[
        pw.SizedBox(height: 16),
        pw.Text(
          'أصناف لم يتم جردها (${data.uncountedProducts.length}):',
          style: pw.TextStyle(font: _boldFont, fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.amber800),
        ),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          headerStyle: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
          cellStyle: const pw.TextStyle(fontSize: 8),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          headers: ['#', 'الصنف', 'الوحدة', 'رصيد النظام الحالي', 'سعر التكلفة', 'إجمالي القيمة'],
          data: List.generate(data.uncountedProducts.length, (index) {
            final item = data.uncountedProducts[index];
            return [
              '${index + 1}',
              item.productName,
              item.unitName,
              item.currentStock.format(),
              Money(item.unitCost).format(),
              item.valuationCost.format(),
            ];
          }),
        ),
      ],

      // Signatures
      pw.SizedBox(height: 25),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: [
          pw.Column(
            children: [
              pw.Text('توقيع القائم بالجرد (${data.startedByName})', style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 25),
              pw.Container(width: 140, height: 1, color: PdfColors.black),
            ],
          ),
          pw.Column(
            children: [
              pw.Text('توقيع المسؤول / المدير', style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 25),
              pw.Container(width: 140, height: 1, color: PdfColors.black),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Center(
        child: pw.Text(
          businessInfo.brandFooter ?? 'برنامج يومية لإدارة نقاط البيع',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ),
    ];
  }

  pw.Widget _buildA4KpiCard(String label, String value, PdfColor color) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: color.shade(0.3)),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        color: color.shade(0.05),
      ),
      child: pw.Column(
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
          pw.SizedBox(height: 3),
          pw.Text(
            value,
            style: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildThermalRow(String label, String value, {double fontSize = 8}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(font: _boldFont, fontSize: fontSize)),
          pw.Text(value, style: pw.TextStyle(font: _boldFont, fontSize: fontSize, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }
}
