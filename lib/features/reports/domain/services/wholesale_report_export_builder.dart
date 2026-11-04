import 'package:flutter/services.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/wholesale_report_models.dart';

/// Generates printable/shareable multi-page A4 PDF documents and UTF-8 BOM CSV files
/// for Wholesale Reports (docs/03_BUSINESS_RULES.md §12 and docs/07_ROADMAP.md §8.7).
class WholesaleReportExportBuilder {
  const WholesaleReportExportBuilder({
    this.font,
    this.fontBold,
  });

  const WholesaleReportExportBuilder.csv()
      : font = null,
        fontBold = null;

  final pw.Font? font;
  final pw.Font? fontBold;

  pw.Font get _boldFont => fontBold ?? font ?? pw.Font.courier();
  pw.Font get _baseFont => font ?? pw.Font.courier();

  static Future<WholesaleReportExportBuilder> create() async {
    final fontData = await rootBundle.load('assets/fonts/Cairo.ttf');
    final font = pw.Font.ttf(fontData);
    pw.Font fontBold = font;
    try {
      final boldData = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
      fontBold = pw.Font.ttf(boldData);
    } catch (_) {}
    return WholesaleReportExportBuilder(font: font, fontBold: fontBold);
  }

  // ===========================================================================
  // PDF Generation (A4 MultiPage)
  // ===========================================================================

  Future<Uint8List> buildPdf({
    required WholesaleReportsData data,
    required ReceiptBusinessInfo businessInfo,
    bool includeCosts = true,
  }) async {
    final pdf = pw.Document();
    final dateFormat = intl.DateFormat('yyyy/MM/dd hh:mm a');

    final pageTheme = pw.PageTheme(
      pageFormat: PdfPageFormat.a4.copyWith(
        marginTop: 14 * PdfPageFormat.mm,
        marginBottom: 14 * PdfPageFormat.mm,
        marginLeft: 14 * PdfPageFormat.mm,
        marginRight: 14 * PdfPageFormat.mm,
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
          periodLabel: data.period.label ?? 'فترة التقرير',
          dateFormatted: dateFormat.format(DateTime.now()),
        ),
        footer: (context) => _buildFooter(context, businessInfo),
        build: (context) => [
          // 1. KPI Summary Cards
          _buildKpiSummary(data, includeCosts),
          pw.SizedBox(height: 12),

          // 2. Customer Sales Section
          _buildSectionHeader('مبيعات العملاء والذمم المدينة', data.customerSales.length),
          pw.SizedBox(height: 6),
          _buildCustomerSalesTable(data.customerSales),
          pw.SizedBox(height: 16),

          // 3. Product Sales & Profitability Section
          _buildSectionHeader('مبيعات الأصناف وربحيتها', data.productSales.length),
          pw.SizedBox(height: 6),
          _buildProductSalesTable(data.productSales, includeCosts),
          pw.SizedBox(height: 16),

          // 4. Supplier Receipts Section
          _buildSectionHeader('ملخص توريدات الموردين', data.supplierReceipts.length),
          pw.SizedBox(height: 6),
          _buildSupplierReceiptsTable(data.supplierReceipts),
        ],
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildHeader({
    required ReceiptBusinessInfo businessInfo,
    required String periodLabel,
    required String dateFormatted,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      margin: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey400, width: 1),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                businessInfo.name,
                style: pw.TextStyle(
                  font: _boldFont,
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: const PdfColor.fromInt(0xFF0B6B5C),
                ),
              ),
              if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty)
                pw.Text(
                  'هاتف: ${businessInfo.phone}',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              if (businessInfo.address != null && businessInfo.address!.isNotEmpty)
                pw.Text(
                  'العنوان: ${businessInfo.address}',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'تقرير مبيعات وأرباح الجملة',
                style: pw.TextStyle(
                  font: _boldFont,
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey900,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'الفترة: $periodLabel',
                style: pw.TextStyle(
                  font: _boldFont,
                  fontSize: 10,
                  color: const PdfColor.fromInt(0xFF0B6B5C),
                ),
              ),
              pw.Text(
                'تاريخ التقرير: $dateFormatted',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(pw.Context context, ReceiptBusinessInfo businessInfo) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            businessInfo.brandFooter ?? 'برنامج يومية لإدارة نقاط البيع والتجارة',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.Text(
            'صفحة ${context.pageNumber} من ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildKpiSummary(WholesaleReportsData data, bool includeCosts) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFF7F5EF),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        border: pw.Border.all(color: const PdfColor.fromInt(0xFFD5DDD9)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: [
          _buildKpiItem('صافي المبيعات', _formatMoney(data.totalNetSales), isPrimary: true),
          if (includeCosts) ...[
            _buildKpiItem('تكلفة البضاعة', _formatMoney(data.totalCogs)),
            _buildKpiItem('مجمل الربح', _formatMoney(data.totalGrossProfit), isPositive: data.totalGrossProfit.piasters >= 0),
            _buildKpiItem('نسبة الهامش', '${data.overallMarginPercent.toStringAsFixed(1)}%'),
            _buildKpiItem('قيمة المخزون', _formatMoney(data.totalStockValuation)),
          ],
          _buildKpiItem('الآجل والديون', _formatMoney(data.totalReceivables), isAlert: data.totalReceivables.piasters > 0),
        ],
      ),
    );
  }

  pw.Widget _buildKpiItem(String label, String value, {bool isPrimary = false, bool isPositive = false, bool isAlert = false}) {
    PdfColor valColor = PdfColors.grey900;
    if (isPrimary) valColor = const PdfColor.fromInt(0xFF0B6B5C);
    if (isPositive) valColor = const PdfColor.fromInt(0xFF1B7F3B);
    if (isAlert) valColor = const PdfColor.fromInt(0xFF8A5A00);

    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            font: _boldFont,
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: valColor,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildSectionHeader(String title, int count) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: const pw.BoxDecoration(
        color: PdfColor.fromInt(0xFFE6F3F0),
        borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              font: _boldFont,
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: const PdfColor.fromInt(0xFF0B6B5C),
            ),
          ),
          pw.Text(
            'عدد السجلات: $count',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );
  }

  // --- Customer Sales Table ---
  pw.Widget _buildCustomerSalesTable(List<CustomerSalesReportItem> items) {
    if (items.isEmpty) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(8),
        child: pw.Center(
          child: pw.Text('لا توجد مبيعات عملاء خلال الفترة المحددة', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        ),
      );
    }

    final headers = ['م', 'العميل', 'فواتير', 'المبيعات', 'المرتجع', 'صافي المبيعات', 'المقبوض', 'الآجل', 'الرصيد'];

    int sumGross = 0;
    int sumReturn = 0;
    int sumNet = 0;
    int sumCash = 0;
    int sumCredit = 0;
    int sumBalance = 0;

    for (final it in items) {
      sumGross += it.grossSales.piasters;
      sumReturn += it.returnTotal.piasters;
      sumNet += it.netSales.piasters;
      sumCash += it.cashCollected.piasters;
      sumCredit += it.creditSold.piasters;
      sumBalance += it.currentBalance.piasters;
    }

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: items.asMap().entries.map((entry) {
        final i = entry.key;
        final c = entry.value;
        return [
          '${i + 1}',
          c.customerName,
          '${c.invoicesCount}',
          _formatMoney(c.grossSales),
          _formatMoney(c.returnTotal),
          _formatMoney(c.netSales),
          _formatMoney(c.cashCollected),
          _formatMoney(c.creditSold),
          _formatMoney(c.currentBalance),
        ];
      }).toList()
        ..add([
          'الإجمالي',
          '${items.length} عميل',
          '',
          _formatPiasters(sumGross),
          _formatPiasters(sumReturn),
          _formatPiasters(sumNet),
          _formatPiasters(sumCash),
          _formatPiasters(sumCredit),
          _formatPiasters(sumBalance),
        ]),
      headerStyle: pw.TextStyle(font: _boldFont, fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0B6B5C)),
      rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.5))),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFFAFAF7)),
      cellAlignment: pw.Alignment.center,
      cellAlignments: {
        1: pw.Alignment.centerRight,
      },
      cellStyle: const pw.TextStyle(fontSize: 7.5),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    );
  }

  // --- Product Sales Table ---
  pw.Widget _buildProductSalesTable(List<ProductSalesReportItem> items, bool includeCosts) {
    if (items.isEmpty) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(8),
        child: pw.Center(
          child: pw.Text('لا توجد مبيعات أصناف خلال الفترة المحددة', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        ),
      );
    }

    final headers = includeCosts
        ? ['م', 'الصنف', 'القسم', 'الكمية', 'صافي الإيراد', 'التكلفة', 'مجمل الربح', 'الهامش']
        : ['م', 'الصنف', 'القسم', 'الكمية', 'صافي الإيراد'];

    int sumRevenue = 0;
    int sumCogs = 0;
    int sumProfit = 0;

    for (final it in items) {
      sumRevenue += it.netRevenue.piasters;
      sumCogs += it.cogs.piasters;
      sumProfit += it.grossProfit.piasters;
    }

    final double overallMargin = sumRevenue > 0 ? (sumProfit / sumRevenue) * 100 : 0.0;

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: items.asMap().entries.map((entry) {
        final i = entry.key;
        final p = entry.value;
        if (includeCosts) {
          return [
            '${i + 1}',
            p.productName,
            p.categoryName,
            '${_formatQty(p.soldQty)} ${p.unitName}',
            _formatMoney(p.netRevenue),
            _formatMoney(p.cogs),
            _formatMoney(p.grossProfit),
            '${p.profitMarginPercent.toStringAsFixed(1)}%',
          ];
        } else {
          return [
            '${i + 1}',
            p.productName,
            p.categoryName,
            '${_formatQty(p.soldQty)} ${p.unitName}',
            _formatMoney(p.netRevenue),
          ];
        }
      }).toList()
        ..add(includeCosts
            ? [
                'الإجمالي',
                '${items.length} صنف',
                '',
                '',
                _formatPiasters(sumRevenue),
                _formatPiasters(sumCogs),
                _formatPiasters(sumProfit),
                '${overallMargin.toStringAsFixed(1)}%',
              ]
            : [
                'الإجمالي',
                '${items.length} صنف',
                '',
                '',
                _formatPiasters(sumRevenue),
              ]),
      headerStyle: pw.TextStyle(font: _boldFont, fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF14201D)),
      rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.5))),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFFAFAF7)),
      cellAlignment: pw.Alignment.center,
      cellAlignments: {
        1: pw.Alignment.centerRight,
      },
      cellStyle: const pw.TextStyle(fontSize: 7.5),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    );
  }

  // --- Supplier Receipts Table ---
  pw.Widget _buildSupplierReceiptsTable(List<SupplierReceiptsReportItem> items) {
    if (items.isEmpty) {
      return pw.Padding(
        padding: const pw.EdgeInsets.all(8),
        child: pw.Center(
          child: pw.Text('لا توجد أذون استلام توريدات خلال الفترة المحددة', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        ),
      );
    }

    final headers = ['م', 'المورد', 'الهاتف', 'أذون الاستلام', 'إجمالي التوريدات'];

    int sumReceipts = 0;
    int sumCost = 0;

    for (final it in items) {
      sumReceipts += it.receiptsCount;
      sumCost += it.totalCost.piasters;
    }

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: items.asMap().entries.map((entry) {
        final i = entry.key;
        final s = entry.value;
        return [
          '${i + 1}',
          s.supplierName,
          s.phone ?? '-',
          '${s.receiptsCount}',
          _formatMoney(s.totalCost),
        ];
      }).toList()
        ..add([
          'الإجمالي',
          '${items.length} مورد',
          '',
          '$sumReceipts إذن',
          _formatPiasters(sumCost),
        ]),
      headerStyle: pw.TextStyle(font: _boldFont, fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF2C3E50)),
      rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.5))),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFFAFAF7)),
      cellAlignment: pw.Alignment.center,
      cellAlignments: {
        1: pw.Alignment.centerRight,
      },
      cellStyle: const pw.TextStyle(fontSize: 7.5),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    );
  }

  // ===========================================================================
  // CSV Generation (UTF-8 BOM with Excel Compatibility)
  // ===========================================================================

  /// Generates CSV for Customer Sales.
  String buildCustomerSalesCsv(List<CustomerSalesReportItem> items) {
    final buffer = StringBuffer()..write('\uFEFF');
    buffer.writeln(
      '"م","اسم العميل","رقم الهاتف","عدد الفواتير","إجمالي المبيعات (ج.م)","إجمالي المرتجع (ج.م)","صافي المبيعات (ج.م)","المقبوض نقدًا (ج.م)","الآجل (ج.م)","الرصيد الحالي (ج.م)"',
    );

    int sumGross = 0;
    int sumReturn = 0;
    int sumNet = 0;
    int sumCash = 0;
    int sumCredit = 0;
    int sumBalance = 0;

    for (int i = 0; i < items.length; i++) {
      final c = items[i];
      sumGross += c.grossSales.piasters;
      sumReturn += c.returnTotal.piasters;
      sumNet += c.netSales.piasters;
      sumCash += c.cashCollected.piasters;
      sumCredit += c.creditSold.piasters;
      sumBalance += c.currentBalance.piasters;

      final name = _escapeCsv(c.customerName);
      final phone = _escapeCsv(c.phone ?? '');
      final gross = (c.grossSales.piasters / 100).toStringAsFixed(2);
      final ret = (c.returnTotal.piasters / 100).toStringAsFixed(2);
      final net = (c.netSales.piasters / 100).toStringAsFixed(2);
      final cash = (c.cashCollected.piasters / 100).toStringAsFixed(2);
      final credit = (c.creditSold.piasters / 100).toStringAsFixed(2);
      final bal = (c.currentBalance.piasters / 100).toStringAsFixed(2);

      buffer.writeln('${i + 1},"$name","$phone",${c.invoicesCount},$gross,$ret,$net,$cash,$credit,$bal');
    }

    final totalGross = (sumGross / 100).toStringAsFixed(2);
    final totalReturn = (sumReturn / 100).toStringAsFixed(2);
    final totalNet = (sumNet / 100).toStringAsFixed(2);
    final totalCash = (sumCash / 100).toStringAsFixed(2);
    final totalCredit = (sumCredit / 100).toStringAsFixed(2);
    final totalBal = (sumBalance / 100).toStringAsFixed(2);

    buffer.writeln('"الإجمالي","${items.length} عميل","",,$totalGross,$totalReturn,$totalNet,$totalCash,$totalCredit,$totalBal');
    return buffer.toString();
  }

  /// Generates CSV for Product Sales and Profitability.
  String buildProductProfitCsv(List<ProductSalesReportItem> items, {bool includeCosts = true}) {
    final buffer = StringBuffer()..write('\uFEFF');

    if (includeCosts) {
      buffer.writeln(
        '"م","اسم الصنف","القسم","الوحدة","الكمية المباعة","صافي الإيراد (ج.م)","تكلفة البضاعة (ج.م)","مجمل الربح (ج.م)","نسبة الهامش %"',
      );
    } else {
      buffer.writeln(
        '"م","اسم الصنف","القسم","الوحدة","الكمية المباعة","صافي الإيراد (ج.م)"',
      );
    }

    int sumRevenue = 0;
    int sumCogs = 0;
    int sumProfit = 0;

    for (int i = 0; i < items.length; i++) {
      final p = items[i];
      sumRevenue += p.netRevenue.piasters;
      sumCogs += p.cogs.piasters;
      sumProfit += p.grossProfit.piasters;

      final name = _escapeCsv(p.productName);
      final cat = _escapeCsv(p.categoryName);
      final unit = _escapeCsv(p.unitName);
      final qty = (p.soldQty.milli / 1000).toStringAsFixed(3);
      final rev = (p.netRevenue.piasters / 100).toStringAsFixed(2);

      if (includeCosts) {
        final cogs = (p.cogs.piasters / 100).toStringAsFixed(2);
        final profit = (p.grossProfit.piasters / 100).toStringAsFixed(2);
        final margin = p.profitMarginPercent.toStringAsFixed(1);
        buffer.writeln('${i + 1},"$name","$cat","$unit",$qty,$rev,$cogs,$profit,$margin%');
      } else {
        buffer.writeln('${i + 1},"$name","$cat","$unit",$qty,$rev');
      }
    }

    final totalRev = (sumRevenue / 100).toStringAsFixed(2);
    if (includeCosts) {
      final totalCogs = (sumCogs / 100).toStringAsFixed(2);
      final totalProfit = (sumProfit / 100).toStringAsFixed(2);
      final overallMargin = sumRevenue > 0 ? ((sumProfit / sumRevenue) * 100).toStringAsFixed(1) : '0.0';
      buffer.writeln('"الإجمالي","${items.length} صنف","","","",$totalRev,$totalCogs,$totalProfit,$overallMargin%');
    } else {
      buffer.writeln('"الإجمالي","${items.length} صنف","","","",$totalRev');
    }

    return buffer.toString();
  }

  /// Generates CSV for Supplier Receipts.
  String buildSupplierReceiptsCsv(List<SupplierReceiptsReportItem> items) {
    final buffer = StringBuffer()..write('\uFEFF');
    buffer.writeln('"م","اسم المورد","رقم الهاتف","عدد أذون الاستلام","إجمالي التكلفة (ج.م)"');

    int sumReceipts = 0;
    int sumCost = 0;

    for (int i = 0; i < items.length; i++) {
      final s = items[i];
      sumReceipts += s.receiptsCount;
      sumCost += s.totalCost.piasters;

      final name = _escapeCsv(s.supplierName);
      final phone = _escapeCsv(s.phone ?? '');
      final cost = (s.totalCost.piasters / 100).toStringAsFixed(2);

      buffer.writeln('${i + 1},"$name","$phone",${s.receiptsCount},$cost');
    }

    final totalCost = (sumCost / 100).toStringAsFixed(2);
    buffer.writeln('"الإجمالي","${items.length} مورد","",$sumReceipts,$totalCost');
    return buffer.toString();
  }

  /// Generates a comprehensive combined CSV document containing all wholesale reports.
  String buildCombinedCsv(WholesaleReportsData data, {bool includeCosts = true}) {
    final buffer = StringBuffer()..write('\uFEFF');

    buffer.writeln('"تقرير مبيعات وأرباح الجملة - ${data.period.label}"');
    buffer.writeln('"صافي المبيعات (ج.م)","${(data.totalNetSales.piasters / 100).toStringAsFixed(2)}"');
    if (includeCosts) {
      buffer.writeln('"تكلفة البضاعة (ج.م)","${(data.totalCogs.piasters / 100).toStringAsFixed(2)}"');
      buffer.writeln('"مجمل الأرباح (ج.م)","${(data.totalGrossProfit.piasters / 100).toStringAsFixed(2)}"');
      buffer.writeln('"نسبة هامش الربح","${data.overallMarginPercent.toStringAsFixed(1)}%"');
      buffer.writeln('"قيمة المخزون بسعر الشراء (ج.م)","${(data.totalStockValuation.piasters / 100).toStringAsFixed(2)}"');
    }
    buffer.writeln('"إجمالي الذمم والديون المدينة (ج.م)","${(data.totalReceivables.piasters / 100).toStringAsFixed(2)}"');
    buffer.writeln();

    buffer.writeln('"--- أولاً: مبيعات العملاء ---"');
    buffer.writeln(buildCustomerSalesCsv(data.customerSales).replaceFirst('\uFEFF', ''));
    buffer.writeln();

    buffer.writeln('"--- ثانياً: مبيعات وأرباح الأصناف ---"');
    buffer.writeln(buildProductProfitCsv(data.productSales, includeCosts: includeCosts).replaceFirst('\uFEFF', ''));
    buffer.writeln();

    buffer.writeln('"--- ثالثاً: ملخص توريدات الموردين ---"');
    buffer.writeln(buildSupplierReceiptsCsv(data.supplierReceipts).replaceFirst('\uFEFF', ''));

    return buffer.toString();
  }

  // --- Helper formatters ---
  static String _formatMoney(Money money) {
    return '${(money.piasters / 100).toStringAsFixed(2)} ج.م';
  }

  static String _formatPiasters(int piasters) {
    return '${(piasters / 100).toStringAsFixed(2)} ج.م';
  }

  static String _formatQty(Qty qty) {
    final val = qty.milli / 1000.0;
    if (val == val.roundToDouble()) {
      return val.toInt().toString();
    }
    return val.toStringAsFixed(2);
  }

  static String _escapeCsv(String value) {
    return value.replaceAll('"', '""');
  }
}
