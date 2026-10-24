import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/report_models.dart';

enum ReportPdfLayout {
  thermal80mm,
  a4,
}

/// Generates printable & shareable PDF reports for Shift (Z-Report) and Day Reports.
///
/// Implements `docs/04_SCREENS_AND_UX.md §7` and `docs/03_BUSINESS_RULES.md §12`:
/// - Thermal 80mm roll & A4 layouts
/// - Offline generation with Cairo Arabic font and RTL shaping
/// - Exact reconciliation (expected vs counted vs difference)
/// - Sales, returns, voids, cash movements, customer collections, and top products
class ReportPdfBuilder {
  const ReportPdfBuilder({
    required this.font,
    this.fontBold,
  });

  final pw.Font font;
  final pw.Font? fontBold;

  pw.Font get _boldFont => fontBold ?? font;

  // ---------------------------------------------------------------------------
  // Shift (Z) Report
  // ---------------------------------------------------------------------------

  Future<Uint8List> buildShiftZReportPdf({
    required ZReportData data,
    required ReceiptBusinessInfo businessInfo,
    ReportPdfLayout layout = ReportPdfLayout.thermal80mm,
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

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: _boldFont),
        build: (context) {
          if (layout == ReportPdfLayout.thermal80mm) {
            return _buildShiftThermalContent(data, businessInfo);
          } else {
            return _buildShiftA4Content(data, businessInfo);
          }
        },
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildShiftThermalContent(
    ZReportData data,
    ReceiptBusinessInfo businessInfo,
  ) {
    final diff = data.difference?.piasters ?? 0;
    final isMatched = diff == 0;
    final isShortage = diff < 0;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // Business header
        pw.Center(
          child: pw.Text(
            businessInfo.name,
            style: pw.TextStyle(
              font: _boldFont,
              fontSize: 14,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty) ...[
          pw.SizedBox(height: 2),
          pw.Center(
            child: pw.Text(
              businessInfo.phone!,
              style: const pw.TextStyle(fontSize: 9),
            ),
          ),
        ],
        pw.SizedBox(height: 4),
        pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),

        // Title
        pw.Center(
          child: pw.Text(
            'تقرير الوردية (Z-Report)',
            style: pw.TextStyle(
              font: _boldFont,
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.SizedBox(height: 4),

        // Metadata
        _buildThermalRow('رقم الوردية:', '#${data.shiftId}'),
        _buildThermalRow('الجهاز:', data.deviceId),
        _buildThermalRow('الكاشير:', data.openerName),
        _buildThermalRow('تاريخ الفتح:', _formatDateTime(data.openedAt)),
        if (data.closedAt != null)
          _buildThermalRow('تاريخ الإغلاق:', _formatDateTime(data.closedAt!)),
        _buildThermalRow('الحالة:', data.status == 'closed' ? 'مغلقة' : 'مفتوحة'),

        pw.SizedBox(height: 4),
        pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),

        // Section: Cash Drawer Reconciliation
        pw.Center(
          child: pw.Text(
            'حركة النقدية في الدرج',
            style: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.SizedBox(height: 2),
        _buildThermalRow('رصيد البداية:', data.openingCash.format()),
        _buildThermalRow('مبيعات نقدية (+):', data.cashCollectedOnSales.format()),
        if (data.totalDebtCollected.piasters > 0)
          _buildThermalRow('تحصيل ديون (+):', data.totalDebtCollected.format()),
        if (data.totalDeposits.piasters > 0)
          _buildThermalRow('إيداعات (+):', data.totalDeposits.format()),
        if (data.totalExpenses.piasters > 0)
          _buildThermalRow('مصروفات (-):', data.totalExpenses.format()),
        if (data.totalWithdrawals.piasters > 0)
          _buildThermalRow('مسحوبات (-):', data.totalWithdrawals.format()),
        if (data.cashRefundedOnReturns.piasters > 0)
          _buildThermalRow('مرتجع نقدي (-):', data.cashRefundedOnReturns.format()),

        pw.Divider(thickness: 0.5),
        _buildThermalRow(
          'النقدية المتوقعة:',
          data.expectedCash.format(),
          isBold: true,
          fontSize: 10,
        ),
        if (data.countedCash != null)
          _buildThermalRow(
            'النقدية المحصاة:',
            data.countedCash!.format(),
            isBold: true,
            fontSize: 10,
          ),

        // Difference Box
        if (data.difference != null) ...[
          pw.SizedBox(height: 3),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 1),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  isMatched
                      ? 'الدرج مطابق'
                      : isShortage
                          ? 'عجز في الدرج:'
                          : 'زيادة في الدرج:',
                  style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  Money(diff.abs()).format(),
                  style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
        ],

        pw.SizedBox(height: 6),
        pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),

        // Section: Sales Performance Summary
        pw.Center(
          child: pw.Text(
            'ملخص المبيعات',
            style: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.SizedBox(height: 2),
        _buildThermalRow('عدد الفواتير:', '${data.salesCount}'),
        _buildThermalRow('إجمالي المبيعات:', data.grossSales.format()),
        if (data.creditSold.piasters > 0)
          _buildThermalRow('مبيعات آجلة:', data.creditSold.format()),
        if (data.partialSalesCount > 0)
          _buildThermalRow('فواتير جزئية:', '${data.partialSalesCount}'),
        if (data.returnsCount > 0)
          _buildThermalRow('المرتجعات (${data.returnsCount}):', data.returnTotal.format()),
        if (data.voidsCount > 0)
          _buildThermalRow('فواتير ملغاة (${data.voidsCount}):', data.voidsTotal.format()),
        pw.Divider(thickness: 0.5),
        _buildThermalRow(
          'صافي المبيعات:',
          data.netSales.format(),
          isBold: true,
          fontSize: 11,
        ),

        // Section: Expenses breakdown if any
        if (data.expenses.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),
          pw.Text(
            'تفاصيل المصروفات:',
            style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          ...data.expenses.map(
            (e) => _buildThermalRow(e.reason, e.amount.format(), fontSize: 8),
          ),
        ],

        // Section: Debt collections breakdown if any
        if (data.debtPayments.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),
          pw.Text(
            'تحصيل مديونيات:',
            style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          ...data.debtPayments.map(
            (d) => _buildThermalRow(
              d.customerName ?? 'عميل',
              d.amount.format(),
              fontSize: 8,
            ),
          ),
        ],

        // Section: Top 5 products
        if (data.topProducts.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),
          pw.Text(
            'أكثر 5 أصناف مبيعاً:',
            style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          ...data.topProducts.map(
            (p) => _buildThermalRow(
              '${p.productName} (${Qty(p.soldQtyMilli).format()} ${p.unitName})',
              p.revenue.format(),
              fontSize: 8,
            ),
          ),
        ],

        // Closing note
        if (data.note != null && data.note!.trim().isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),
          pw.Text(
            'ملاحظات: ${data.note}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ],

        pw.SizedBox(height: 8),
        pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
        if (businessInfo.brandFooter != null)
          pw.Center(
            child: pw.Text(
              businessInfo.brandFooter!,
              style: const pw.TextStyle(fontSize: 7),
            ),
          ),
        pw.SizedBox(height: 4),
      ],
    );
  }

  pw.Widget _buildShiftA4Content(
    ZReportData data,
    ReceiptBusinessInfo businessInfo,
  ) {
    final diff = data.difference?.piasters ?? 0;
    final isMatched = diff == 0;
    final isShortage = diff < 0;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // A4 Header
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  businessInfo.name,
                  style: pw.TextStyle(font: _boldFont, fontSize: 18, fontWeight: pw.FontWeight.bold),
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
                  'تقرير الوردية (Z-Report)',
                  style: pw.TextStyle(font: _boldFont, fontSize: 16, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text('وردية رقم #${data.shiftId}', style: const pw.TextStyle(fontSize: 11)),
                pw.Text('الكاشير: ${data.openerName}', style: const pw.TextStyle(fontSize: 10)),
                pw.Text('الجهاز: ${data.deviceId}', style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
          ],
        ),
        pw.Divider(thickness: 1.5),

        // Timestamps Bar
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('تاريخ الفتح: ${_formatDateTime(data.openedAt)}', style: const pw.TextStyle(fontSize: 10)),
              if (data.closedAt != null)
                pw.Text('تاريخ الإغلاق: ${_formatDateTime(data.closedAt!)}', style: const pw.TextStyle(fontSize: 10)),
              pw.Text('الحالة: ${data.status == 'closed' ? 'مغلقة ومطابقة' : 'مفتوحة'}',
                  style: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold)),
            ],
          ),
        ),
        pw.SizedBox(height: 16),

        // 2-Column Summary: Cash Reconciliation vs Sales Summary
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Left Column: Cash Drawer
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Text(
                      'تسوية نقدية الدرج',
                      style: pw.TextStyle(font: _boldFont, fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Divider(thickness: 0.5),
                    _buildA4Row('رصيد بداية الوردية:', data.openingCash.format()),
                    _buildA4Row('مبيعات نقدية محصلة (+):', data.cashCollectedOnSales.format()),
                    _buildA4Row('تحصيل مديونيات (+):', data.totalDebtCollected.format()),
                    _buildA4Row('إيداعات في الدرج (+):', data.totalDeposits.format()),
                    _buildA4Row('مصروفات نثرية (-):', data.totalExpenses.format()),
                    _buildA4Row('مسحوبات نقدية (-):', data.totalWithdrawals.format()),
                    _buildA4Row('مرتجعات نقدية (-):', data.cashRefundedOnReturns.format()),
                    pw.Divider(thickness: 1),
                    _buildA4Row('النقدية المتوقعة في الدرج:', data.expectedCash.format(), isBold: true),
                    if (data.countedCash != null)
                      _buildA4Row('النقدية الفعلية المحصاة:', data.countedCash!.format(), isBold: true),
                    if (data.difference != null) ...[
                      pw.SizedBox(height: 4),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(6),
                        decoration: pw.BoxDecoration(
                          color: isMatched
                              ? PdfColors.green50
                              : isShortage
                                  ? PdfColors.red50
                                  : PdfColors.amber50,
                          border: pw.Border.all(
                            color: isMatched
                                ? PdfColors.green700
                                : isShortage
                                    ? PdfColors.red700
                                    : PdfColors.amber700,
                          ),
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              isMatched
                                  ? 'الدرج مطابق تماماً'
                                  : isShortage
                                      ? 'عجز في الدرج:'
                                      : 'زيادة في الدرج:',
                              style: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold),
                            ),
                            pw.Text(
                              Money(diff.abs()).format(),
                              style: pw.TextStyle(font: _boldFont, fontSize: 11, fontWeight: pw.FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 16),

            // Right Column: Sales Performance
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Text(
                      'أداء المبيعات والفواتير',
                      style: pw.TextStyle(font: _boldFont, fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Divider(thickness: 0.5),
                    _buildA4Row('عدد فواتير البيع:', '${data.salesCount}'),
                    _buildA4Row('إجمالي المبيعات:', data.grossSales.format()),
                    _buildA4Row('مبيعات نقدية:', data.cashCollectedOnSales.format()),
                    _buildA4Row('مبيعات آجلة:', data.creditSold.format()),
                    _buildA4Row('فواتير سداد جزئي:', '${data.partialSalesCount}'),
                    _buildA4Row('المرتجعات (${data.returnsCount}):', data.returnTotal.format()),
                    _buildA4Row('الفواتير الملغاة (${data.voidsCount}):', data.voidsTotal.format()),
                    pw.Divider(thickness: 1),
                    _buildA4Row('صافي المبيعات:', data.netSales.format(), isBold: true, fontSize: 13),
                    if (data.salesCount > 0)
                      _buildA4Row(
                        'متوسط الفاتورة:',
                        Money((data.grossSales.piasters / data.salesCount).round()).format(),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // Section: Top 5 products table
        if (data.topProducts.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            'الأصناف الأكثر مبيعاً في الوردية',
            style: pw.TextStyle(font: _boldFont, fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            columnWidths: {
              0: const pw.FlexColumnWidth(4),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                children: [
                  _buildTableCell('الصنف', isHeader: true),
                  _buildTableCell('الكمية', isHeader: true),
                  _buildTableCell('الإجمالي', isHeader: true),
                ],
              ),
              ...data.topProducts.map(
                (p) => pw.TableRow(
                  children: [
                    _buildTableCell(p.productName),
                    _buildTableCell('${Qty(p.soldQtyMilli).format()} ${p.unitName}'),
                    _buildTableCell(p.revenue.format()),
                  ],
                ),
              ),
            ],
          ),
        ],

        // Section: Expenses table
        if (data.expenses.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          pw.Text(
            'المصروفات النثرية خلال الوردية',
            style: pw.TextStyle(font: _boldFont, fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            columnWidths: {
              0: const pw.FlexColumnWidth(5),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                children: [
                  _buildTableCell('بيان المصروف', isHeader: true),
                  _buildTableCell('الوقت', isHeader: true),
                  _buildTableCell('المبلغ', isHeader: true),
                ],
              ),
              ...data.expenses.map(
                (e) => pw.TableRow(
                  children: [
                    _buildTableCell(e.reason),
                    _buildTableCell(_formatTime(e.createdAt)),
                    _buildTableCell(e.amount.format()),
                  ],
                ),
              ),
            ],
          ),
        ],

        // Signatures block
        pw.Spacer(),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
          children: [
            pw.Column(
              children: [
                pw.Text('توقيع الكاشير (${data.openerName})', style: const pw.TextStyle(fontSize: 10)),
                pw.SizedBox(height: 25),
                pw.Container(width: 140, height: 1, color: PdfColors.black),
              ],
            ),
            pw.Column(
              children: [
                pw.Text('توقيع المدير المسؤول', style: const pw.TextStyle(fontSize: 10)),
                pw.SizedBox(height: 25),
                pw.Container(width: 140, height: 1, color: PdfColors.black),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Center(
          child: pw.Text(
            businessInfo.brandFooter ?? 'برنامج يومية لإدارة نقاط البيع',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Day Report PDF
  // ---------------------------------------------------------------------------

  Future<Uint8List> buildDayReportPdf({
    required DayReportData data,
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
            children: _buildDayThermalContent(data, businessInfo),
          ),
        ),
      );
    } else {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: pageFormat,
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(base: font, bold: _boldFont),
          build: (context) => _buildDayA4Content(data, businessInfo),
        ),
      );
    }

    return pdf.save();
  }

  List<pw.Widget> _buildDayThermalContent(
    DayReportData data,
    ReceiptBusinessInfo businessInfo,
  ) {
    final m = data.metrics;

    return [
      pw.Center(
        child: pw.Text(
          businessInfo.name,
          style: pw.TextStyle(font: _boldFont, fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
      ),
      pw.SizedBox(height: 4),
      pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
      pw.Center(
        child: pw.Text(
          'تقرير اليوم (Day Report)',
          style: pw.TextStyle(font: _boldFont, fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
      ),
      pw.Center(
        child: pw.Text(
          'الفترة: ${_formatDate(data.period.start)}',
          style: const pw.TextStyle(fontSize: 9),
        ),
      ),
      pw.SizedBox(height: 4),
      pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),

      // KPIs
      _buildThermalRow('صافي المبيعات:', m.netSales.format(), isBold: true, fontSize: 11),
      _buildThermalRow('إجمالي المبيعات:', m.grossSales.format()),
      _buildThermalRow('عدد الفواتير:', '${m.invoicesCount}'),
      _buildThermalRow('متوسط الفاتورة:', m.averageInvoice.format()),
      _buildThermalRow('مبيعات نقدية:', m.cashCollectedOnSales.format()),
      if (m.creditSold.piasters > 0)
        _buildThermalRow('مبيعات آجلة:', m.creditSold.format()),
      if (m.debtCollected.piasters > 0)
        _buildThermalRow('تحصيل ديون:', m.debtCollected.format()),
      if (m.expenses.piasters > 0)
        _buildThermalRow('مصروفات:', m.expenses.format()),
      if (m.returnTotal.piasters > 0)
        _buildThermalRow('مرتجعات:', m.returnTotal.format()),
      if (m.grossProfit.piasters > 0)
        _buildThermalRow('مجمل الربح التقريبي:', m.grossProfit.format()),
      if (m.estimatedNetProfit.piasters > 0)
        _buildThermalRow('صافي الربح التقريبي:', m.estimatedNetProfit.format(), isBold: true),

      // Shifts Summary
      if (data.shifts.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),
        pw.Text(
          'ملخص الورديات (${data.shifts.length}):',
          style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
        ),
        ...data.shifts.map((s) {
          final diff = s.difference?.piasters ?? 0;
          final diffText = diff == 0 ? 'مطابق' : Money(diff).format();
          return _buildThermalRow(
            '#${s.shiftId} ${s.openerName} ($diffText)',
            s.salesTotal.format(),
            fontSize: 8,
          );
        }),
      ],

      // Top Products
      if (data.topProducts.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dotted),
        pw.Text(
          'أعلى الأصناف مبيعاً:',
          style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
        ),
        ...data.topProducts.take(5).map(
              (p) => _buildThermalRow(
                '${p.productName} (${Qty(p.soldQtyMilli).format()} ${p.unitName})',
                p.revenue.format(),
                fontSize: 8,
              ),
            ),
      ],

      pw.SizedBox(height: 8),
      pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
      if (businessInfo.brandFooter != null)
        pw.Center(
          child: pw.Text(
            businessInfo.brandFooter!,
            style: const pw.TextStyle(fontSize: 7),
          ),
        ),
      pw.SizedBox(height: 4),
    ];
  }

  List<pw.Widget> _buildDayA4Content(
    DayReportData data,
    ReceiptBusinessInfo businessInfo,
  ) {
    final m = data.metrics;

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
                'تقرير اليوم والمبيعات (Day Report)',
                style: pw.TextStyle(font: _boldFont, fontSize: 16, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                'تاريخ التقرير: ${_formatDateTime(DateTime.now())}',
                style: const pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                'الفترة: ${_formatDateTime(data.period.start)} إلى ${_formatDateTime(data.period.end)}',
                style: const pw.TextStyle(fontSize: 9),
              ),
            ],
          ),
        ],
      ),
      pw.Divider(thickness: 1.5),
      pw.SizedBox(height: 8),

      // 4-Box Key Metrics Overview
      pw.Row(
        children: [
          pw.Expanded(
            child: _buildMetricCard('صافي المبيعات', m.netSales.format(), isPrimary: true),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard('عدد الفواتير', '${m.invoicesCount} فاتورة'),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard('متوسط الفاتورة', m.averageInvoice.format()),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard(
              'الربح التقديري',
              m.estimatedNetProfit.piasters > 0 ? m.estimatedNetProfit.format() : '---',
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 8),

      // Secondary Metrics Row
      pw.Row(
        children: [
          pw.Expanded(
            child: _buildMetricCard('مبيعات نقدية', m.cashCollectedOnSales.format()),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard('مبيعات آجلة', m.creditSold.format()),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard('تحصيل ديون', m.debtCollected.format()),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard('مصروفات تشغيلية', m.expenses.format()),
          ),
        ],
      ),
      pw.SizedBox(height: 16),

      // Shifts Table
      pw.Text(
        'جدول الورديات في اليوم (${data.shifts.length} وردية)',
        style: pw.TextStyle(font: _boldFont, fontSize: 12, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 4),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey300),
        columnWidths: {
          0: const pw.FlexColumnWidth(1),
          1: const pw.FlexColumnWidth(2),
          2: const pw.FlexColumnWidth(2),
          3: const pw.FlexColumnWidth(2),
          4: const pw.FlexColumnWidth(2),
          5: const pw.FlexColumnWidth(2),
          6: const pw.FlexColumnWidth(2),
          7: const pw.FlexColumnWidth(1.8),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey100),
            children: [
              _buildTableCell('الوردية', isHeader: true),
              _buildTableCell('الكاشير', isHeader: true),
              _buildTableCell('الفتح', isHeader: true),
              _buildTableCell('الإغلاق', isHeader: true),
              _buildTableCell('المبيعات', isHeader: true),
              _buildTableCell('المتوقع', isHeader: true),
              _buildTableCell('المحصى', isHeader: true),
              _buildTableCell('الفرق', isHeader: true),
            ],
          ),
          ...data.shifts.map((s) {
            final diff = s.difference?.piasters ?? 0;
            final isMatched = diff == 0;
            final isShortage = diff < 0;
            final diffStr = isMatched
                ? 'مطابق'
                : '${isShortage ? '-' : '+'}${Money(diff.abs()).format()}';

            return pw.TableRow(
              children: [
                _buildTableCell('#${s.shiftId}'),
                _buildTableCell(s.openerName),
                _buildTableCell(_formatTime(s.openedAt)),
                _buildTableCell(s.closedAt != null ? _formatTime(s.closedAt!) : 'مفتوحة'),
                _buildTableCell(s.salesTotal.format()),
                _buildTableCell(s.expectedCash.format()),
                _buildTableCell(s.countedCash?.format() ?? '---'),
                _buildTableCell(diffStr),
              ],
            );
          }),
        ],
      ),
      pw.SizedBox(height: 16),

      // Top Products Table
      if (data.topProducts.isNotEmpty) ...[
        pw.Text(
          'الأصناف الأكثر مبيعاً في اليوم (Top 10)',
          style: pw.TextStyle(font: _boldFont, fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300),
          columnWidths: {
            0: const pw.FlexColumnWidth(4),
            1: const pw.FlexColumnWidth(2),
            2: const pw.FlexColumnWidth(2),
            3: const pw.FlexColumnWidth(2),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey100),
              children: [
                _buildTableCell('اسم الصنف', isHeader: true),
                _buildTableCell('الكمية المباعة', isHeader: true),
                _buildTableCell('إجمالي الإيراد', isHeader: true),
                _buildTableCell('الربح التقديري', isHeader: true),
              ],
            ),
            ...data.topProducts.map(
              (p) => pw.TableRow(
                children: [
                  _buildTableCell(p.productName),
                  _buildTableCell('${Qty(p.soldQtyMilli).format()} ${p.unitName}'),
                  _buildTableCell(p.revenue.format()),
                  _buildTableCell(p.profit?.format() ?? '---'),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
      ],

      // Inventory & Receivables Summary
      pw.Row(
        children: [
          pw.Expanded(
            child: _buildMetricCard('تقييم البضاعة بالمخزن', m.stockValuationCost.format()),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard('أصناف بالنواقص', '${m.lowStockCount} صنف'),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard('أصناف بالسالب', '${m.negativeStockCount} صنف'),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: _buildMetricCard('إجمالي مديونيات العملاء', m.totalReceivables.format()),
          ),
        ],
      ),

      pw.SizedBox(height: 25),
      // Signatures
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: [
          pw.Column(
            children: [
              pw.Text('توقيع المحاسب / المشرف', style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 25),
              pw.Container(width: 140, height: 1, color: PdfColors.black),
            ],
          ),
          pw.Column(
            children: [
              pw.Text('اعتماد صاحب العمل', style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 25),
              pw.Container(width: 140, height: 1, color: PdfColors.black),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Center(
        child: pw.Text(
          businessInfo.brandFooter ?? 'برنامج يومية لإدارة نقاط البيع',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ),
    ];
  }

  // Helper widgets

  pw.Widget _buildMetricCard(String title, String value, {bool isPrimary = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
        color: isPrimary ? PdfColors.green50 : PdfColors.grey50,
        border: pw.Border.all(color: isPrimary ? PdfColors.green700 : PdfColors.grey300),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
          pw.SizedBox(height: 2),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: _boldFont,
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: isPrimary ? PdfColors.green900 : PdfColors.black,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildThermalRow(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 9,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(
                font: isBold ? _boldFont : font,
                fontSize: fontSize,
                fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
          pw.SizedBox(width: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: isBold ? _boldFont : font,
              fontSize: fontSize,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildA4Row(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 10,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: isBold ? _boldFont : font,
              fontSize: fontSize,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: isBold ? _boldFont : font,
              fontSize: fontSize,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildTableCell(String text, {bool isHeader = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          font: isHeader ? _boldFont : font,
          fontSize: 8,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.year}/${local.month}/${local.day} $h:$m';
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}/${local.month}/${local.day}';
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
