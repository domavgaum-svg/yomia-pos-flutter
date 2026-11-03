import 'dart:typed_data';

import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/money/money.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../models/ledger_models.dart';

/// Generates printable and shareable A4 PDF account statements for customers (كشف حساب عميل).
class CustomerStatementPdfBuilder {
  const CustomerStatementPdfBuilder({
    required this.font,
    this.fontBold,
  });

  final pw.Font font;
  final pw.Font? fontBold;

  pw.Font get _boldFont => fontBold ?? font;

  Future<Uint8List> build({
    required CustomerStatement statement,
    required ReceiptBusinessInfo businessInfo,
    String? periodLabel,
  }) async {
    final pdf = pw.Document();

    final pageFormat = PdfPageFormat.a4.copyWith(
      marginTop: 15 * PdfPageFormat.mm,
      marginBottom: 15 * PdfPageFormat.mm,
      marginLeft: 15 * PdfPageFormat.mm,
      marginRight: 15 * PdfPageFormat.mm,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: font,
          bold: _boldFont,
        ),
        header: (context) => _buildHeader(statement, businessInfo, periodLabel),
        footer: (context) => _buildFooter(context, businessInfo),
        build: (context) => [
          _buildSummaryCards(statement),
          pw.SizedBox(height: 16),
          _buildStatementTable(statement),
          pw.SizedBox(height: 24),
          _buildSignaturesBlock(),
        ],
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildHeader(
    CustomerStatement statement,
    ReceiptBusinessInfo businessInfo,
    String? periodLabel,
  ) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final printTime = dateFormat.format(DateTime.now());

    String rangeText = periodLabel ?? 'كل المدة المسجلة';
    if (statement.fromDate != null || statement.toDate != null) {
      final fromStr = statement.fromDate != null
          ? intl.DateFormat('yyyy/MM/dd').format(statement.fromDate!)
          : 'البداية';
      final toStr = statement.toDate != null
          ? intl.DateFormat('yyyy/MM/dd').format(statement.toDate!)
          : 'الآن';
      rangeText = 'من $fromStr إلى $toStr';
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Business Info
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  businessInfo.name,
                  style: pw.TextStyle(
                    font: _boldFont,
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (businessInfo.address != null && businessInfo.address!.isNotEmpty)
                  pw.Text(businessInfo.address!, style: const pw.TextStyle(fontSize: 9.5)),
                if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty)
                  pw.Text('هاتف: ${businessInfo.phone}', style: const pw.TextStyle(fontSize: 9.5)),
              ],
            ),

            // Document Title & Meta
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    border: pw.Border.all(color: PdfColors.grey400),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    'كشف حساب عميل',
                    style: pw.TextStyle(
                      font: _boldFont,
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text('الفترة: $rangeText', style: const pw.TextStyle(fontSize: 9.5)),
                pw.Text('تاريخ الطباعة: $printTime', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700)),
              ],
            ),
          ],
        ),

        pw.SizedBox(height: 10),
        pw.Divider(thickness: 1, color: PdfColors.grey400),
        pw.SizedBox(height: 8),

        // Customer Info Card
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey50,
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Row(
                children: [
                  pw.Text('العميل: ', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  pw.Text(
                    statement.customerName,
                    style: pw.TextStyle(font: _boldFont, fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              if (statement.phone != null && statement.phone!.isNotEmpty)
                pw.Row(
                  children: [
                    pw.Text('الهاتف: ', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    pw.Text(statement.phone!, style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              if (statement.address != null && statement.address!.isNotEmpty)
                pw.Row(
                  children: [
                    pw.Text('العنوان: ', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    pw.Text(statement.address!, style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
            ],
          ),
        ),

        pw.SizedBox(height: 14),
      ],
    );
  }

  pw.Widget _buildSummaryCards(CustomerStatement statement) {
    return pw.Row(
      children: [
        _buildMetricCard(
          title: 'الرصيد الافتتاحي',
          amount: statement.openingBalance,
          isBold: false,
        ),
        pw.SizedBox(width: 8),
        _buildMetricCard(
          title: 'إجمالي المسحوبات (+)',
          amount: statement.totalDebits,
          subtitle: 'مديونيات وفواتير',
          color: PdfColors.red900,
        ),
        pw.SizedBox(width: 8),
        _buildMetricCard(
          title: 'إجمالي المدفوعات (-)',
          amount: statement.totalCredits,
          subtitle: 'سداد ومرتجعات',
          color: PdfColors.green900,
        ),
        pw.SizedBox(width: 8),
        _buildMetricCard(
          title: 'الرصيد الختامي',
          amount: statement.closingBalance,
          subtitle: _getBalanceStatusLabel(statement.closingBalance),
          isBold: true,
          highlight: true,
        ),
      ],
    );
  }

  pw.Widget _buildMetricCard({
    required String title,
    required Money amount,
    String? subtitle,
    PdfColor? color,
    bool isBold = false,
    bool highlight = false,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(
            color: highlight ? PdfColors.black : PdfColors.grey300,
            width: highlight ? 1.5 : 1,
          ),
          borderRadius: pw.BorderRadius.circular(4),
          color: highlight ? PdfColors.grey100 : PdfColors.white,
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              amount.format(),
              style: pw.TextStyle(
                font: isBold ? _boldFont : font,
                fontSize: 12,
                fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: color ?? PdfColors.black,
              ),
            ),
            if (subtitle != null) ...[
              pw.SizedBox(height: 2),
              pw.Text(
                subtitle,
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
            ],
          ],
        ),
      ),
    );
  }

  pw.Widget _buildStatementTable(CustomerStatement statement) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd hh:mm a');

    final tableRows = <pw.TableRow>[
      // Table Header
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          _buildTableCell('#', isHeader: true, flex: 1),
          _buildTableCell('التاريخ والوقت', isHeader: true, flex: 3),
          _buildTableCell('البيان / نوع الحركة', isHeader: true, flex: 6),
          _buildTableCell('مدين (+)', isHeader: true, flex: 3),
          _buildTableCell('دائن (-)', isHeader: true, flex: 3),
          _buildTableCell('الرصيد الجاري', isHeader: true, flex: 4),
        ],
      ),
    ];

    // Optional opening balance row if date range filtered
    if (statement.fromDate != null) {
      tableRows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey50),
          children: [
            _buildTableCell('-', flex: 1),
            _buildTableCell(intl.DateFormat('yyyy/MM/dd').format(statement.fromDate!), flex: 3),
            _buildTableCell('رصيد ما قبل الفترة (رصيد افتتاحي)', flex: 6, isBold: true),
            _buildTableCell('-', flex: 3),
            _buildTableCell('-', flex: 3),
            _buildTableCell(
              _formatBalanceCell(statement.openingBalance),
              flex: 4,
              isBold: true,
            ),
          ],
        ),
      );
    }

    // Ledger line rows
    int index = 1;
    for (final line in statement.lines) {
      final isDebit = line.amount.isPositive;
      final debitStr = isDebit ? line.amount.format() : '-';
      final creditStr = !isDebit && !line.amount.isZero ? line.amount.abs().format() : '-';

      final description = _buildLineDescription(line);

      tableRows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: index.isEven ? PdfColors.grey50 : PdfColors.white,
          ),
          children: [
            _buildTableCell('$index', flex: 1),
            _buildTableCell(dateFormat.format(line.createdAt.toLocal()), flex: 3),
            _buildTableCell(description, flex: 6),
            _buildTableCell(debitStr, flex: 3, textColor: isDebit ? PdfColors.red900 : null),
            _buildTableCell(creditStr, flex: 3, textColor: !isDebit ? PdfColors.green900 : null),
            _buildTableCell(_formatBalanceCell(line.runningBalance), flex: 4, isBold: true),
          ],
        ),
      );
      index++;
    }

    // Empty state if no lines
    if (statement.lines.isEmpty) {
      tableRows.add(
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(16),
              child: pw.Center(
                child: pw.Text(
                  'لا توجد حركات مسجلة للعميل خلال هذه الفترة',
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Total Summary Row
    tableRows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          _buildTableCell('الإجمالي', isHeader: true, flex: 10),
          _buildTableCell(statement.totalDebits.format(), isHeader: true, flex: 3),
          _buildTableCell(statement.totalCredits.format(), isHeader: true, flex: 3),
          _buildTableCell(_formatBalanceCell(statement.closingBalance), isHeader: true, flex: 4),
        ],
      ),
    );

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(1),
        1: pw.FlexColumnWidth(3),
        2: pw.FlexColumnWidth(6),
        3: pw.FlexColumnWidth(3),
        4: pw.FlexColumnWidth(3),
        5: pw.FlexColumnWidth(4),
      },
      children: tableRows,
    );
  }

  String _buildLineDescription(StatementLine line) {
    String typeLabel;
    switch (line.type) {
      case 'opening_balance':
        typeLabel = 'رصيد افتتاحي';
        break;
      case 'invoice':
        typeLabel = line.invoiceNumber != null
            ? 'فاتورة مبيعات (${line.invoiceNumber})'
            : 'فاتورة مبيعات';
        break;
      case 'return':
        typeLabel = line.invoiceNumber != null
            ? 'مرتجع مبيعات (${line.invoiceNumber})'
            : 'مرتجع مبيعات';
        break;
      case 'payment':
        typeLabel = 'سداد نقدي';
        break;
      case 'adjustment':
        typeLabel = 'تسوية حساب';
        break;
      case 'void':
        typeLabel = line.invoiceNumber != null
            ? 'إلغاء فاتورة (${line.invoiceNumber})'
            : 'إلغاء فاتورة';
        break;
      default:
        typeLabel = line.type;
    }

    if (line.note != null && line.note!.trim().isNotEmpty && line.note != typeLabel) {
      return '$typeLabel - ${line.note!.trim()}';
    }
    return typeLabel;
  }

  pw.Widget _buildTableCell(
    String text, {
    bool isHeader = false,
    bool isBold = false,
    int flex = 1,
    PdfColor? textColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: isHeader || isBold ? _boldFont : font,
          fontSize: isHeader ? 9.5 : 8.5,
          fontWeight: isHeader || isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: textColor ?? (isHeader ? PdfColors.black : PdfColors.grey900),
        ),
      ),
    );
  }

  String _formatBalanceCell(Money balance) {
    if (balance.isPositive) {
      return '${balance.format()} (عليه)';
    } else if (balance.isNegative) {
      return '${balance.abs().format()} (له)';
    } else {
      return '0.00 ج.م';
    }
  }

  String _getBalanceStatusLabel(Money balance) {
    if (balance.isPositive) return 'مستحق على العميل (عليه)';
    if (balance.isNegative) return 'رصيد دائن للعميل (له)';
    return 'الحساب مسوّى بالكامل';
  }

  pw.Widget _buildSignaturesBlock() {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
      children: [
        pw.Column(
          children: [
            pw.Text('توقيع المحاسب / الإدارة', style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 25),
            pw.Text('....................................', style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
        pw.Column(
          children: [
            pw.Text('توقيع العميل بالمطابقة', style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 25),
            pw.Text('....................................', style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildFooter(pw.Context context, ReceiptBusinessInfo businessInfo) {
    return pw.Column(
      children: [
        pw.Divider(thickness: 0.5, color: PdfColors.grey300),
        pw.SizedBox(height: 4),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            if (businessInfo.brandFooter != null)
              pw.Text(
                businessInfo.brandFooter!,
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
            pw.Text(
              'صفحة ${context.pageNumber} من ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          ],
        ),
      ],
    );
  }
}
