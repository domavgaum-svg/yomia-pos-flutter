import 'dart:typed_data';

import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../models/invoice_with_details.dart';

enum ReceiptLayout {
  thermal80mm,
  a4,
}

class ReceiptBusinessInfo {
  const ReceiptBusinessInfo({
    required this.name,
    this.phone,
    this.address,
    this.footer,
    this.brandFooter = 'برنامج يومية لإدارة نقاط البيع',
    this.taxNumber,
    this.commercialRegister,
  });

  final String name;
  final String? phone;
  final String? address;
  final String? footer;
  final String? brandFooter;
  final String? taxNumber;
  final String? commercialRegister;
}

/// Generates printable and shareable PDF receipts for 80mm thermal printers and A4 format.
///
/// Implements all formatting rules in `docs/04_SCREENS_AND_UX.md §7`:
/// - Thermal 80mm roll format + A4 format
/// - Arabic typography & RTL direction
/// - Prominent "*** نسخة ***" reprint badge when [isReprint] is true
/// - Line items snapshot (name, unit, qty, price, discount, total)
/// - Subtotal, discount, net total (large), tendered and change / credit
/// - Business phone, address, and footer notes
class ReceiptPdfBuilder {
  const ReceiptPdfBuilder({
    required this.font,
    this.fontBold,
  });

  final pw.Font font;
  final pw.Font? fontBold;

  pw.Font get _boldFont => fontBold ?? font;

  Future<Uint8List> build({
    required InvoiceWithDetails details,
    required ReceiptBusinessInfo businessInfo,
    ReceiptLayout layout = ReceiptLayout.thermal80mm,
    bool isReprint = false,
    int? tenderedPiasters,
    int? previousBalancePiasters,
  }) async {
    final pdf = pw.Document();

    if (layout == ReceiptLayout.thermal80mm) {
      final pageFormat = const PdfPageFormat(
        80 * PdfPageFormat.mm,
        double.infinity,
        marginAll: 4 * PdfPageFormat.mm,
      );

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          textDirection: pw.TextDirection.rtl,
          theme: pw.ThemeData.withFont(
            base: font,
            bold: _boldFont,
          ),
          build: (context) {
            return _buildThermalContent(
              details: details,
              businessInfo: businessInfo,
              isReprint: isReprint,
              tenderedPiasters: tenderedPiasters,
            );
          },
        ),
      );
    } else {
      final pageTheme = pw.PageTheme(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginTop: 14 * PdfPageFormat.mm,
          marginBottom: 14 * PdfPageFormat.mm,
          marginLeft: 14 * PdfPageFormat.mm,
          marginRight: 14 * PdfPageFormat.mm,
        ),
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: font,
          bold: _boldFont,
        ),
      );

      pdf.addPage(
        pw.MultiPage(
          pageTheme: pageTheme,
          header: (context) => _buildA4Header(
            context: context,
            details: details,
            businessInfo: businessInfo,
            isReprint: isReprint,
          ),
          footer: (context) => _buildA4Footer(
            context: context,
            businessInfo: businessInfo,
          ),
          build: (context) => _buildA4Body(
            context: context,
            details: details,
            businessInfo: businessInfo,
            tenderedPiasters: tenderedPiasters,
            previousBalancePiasters: previousBalancePiasters,
          ),
        ),
      );
    }

    return pdf.save();
  }

  pw.Widget _buildThermalContent({
    required InvoiceWithDetails details,
    required ReceiptBusinessInfo businessInfo,
    required bool isReprint,
    int? tenderedPiasters,
  }) {
    final invoice = details.invoice;
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final formattedDate = dateFormat.format(invoice.createdAt.toLocal());

    final changePiasters = tenderedPiasters != null && tenderedPiasters > invoice.paidAmount
        ? tenderedPiasters - invoice.paidAmount
        : 0;

    return pw.Directionality(
      textDirection: pw.TextDirection.rtl,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // Business Name
          pw.Center(
            child: pw.Text(
              businessInfo.name,
              style: pw.TextStyle(
                font: _boldFont,
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ),
          if (businessInfo.address != null && businessInfo.address!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Center(
              child: pw.Text(
                businessInfo.address!,
                style: const pw.TextStyle(fontSize: 8),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
          if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Center(
              child: pw.Text(
                'هاتف: ${businessInfo.phone!}',
                style: const pw.TextStyle(fontSize: 8),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],

          // Return Banner
          if (invoice.type == 'return') ...[
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 1),
              ),
              child: pw.Center(
                child: pw.Text(
                  '*** إشعار مرتجع ***',
                  style: pw.TextStyle(
                    font: _boldFont,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],

          // Reprint Badge
          if (isReprint) ...[
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 1),
              ),
              child: pw.Center(
                child: pw.Text(
                  '*** نسخة (إعادة طباعة) ***',
                  style: pw.TextStyle(
                    font: _boldFont,
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],

          _dividerDashed(),

          // Invoice Meta
          _metaRow('رقم الفاتورة:', invoice.number, isBold: true),
          _metaRow('التاريخ:', formattedDate),
          if (details.cashier != null)
            _metaRow('الكاشير:', details.cashier!.name),
          if (details.customer != null)
            _metaRow('العميل:', details.customer!.name),
          _metaRow('نوع الدفع:', _paymentMethodLabel(invoice.paymentMethod, invoice.creditAmount)),

          _dividerDashed(),

          // Table Header
          pw.Row(
            children: [
              pw.Expanded(
                flex: 5,
                child: pw.Text(
                  'الصنف',
                  style: pw.TextStyle(font: _boldFont, fontSize: 8, fontWeight: pw.FontWeight.bold),
                ),
              ),
              pw.Expanded(
                flex: 2,
                child: pw.Text(
                  'الكمية',
                  style: pw.TextStyle(font: _boldFont, fontSize: 8, fontWeight: pw.FontWeight.bold),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.Expanded(
                flex: 3,
                child: pw.Text(
                  'السعر',
                  style: pw.TextStyle(font: _boldFont, fontSize: 8, fontWeight: pw.FontWeight.bold),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.Expanded(
                flex: 3,
                child: pw.Text(
                  'الإجمالي',
                  style: pw.TextStyle(font: _boldFont, fontSize: 8, fontWeight: pw.FontWeight.bold),
                  textAlign: pw.TextAlign.left,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 4),

          // Items
          ...details.items.map((item) {
            final qtyStr = Qty(item.qtyMilli).format();
            final priceStr = Money(item.unitPrice).formatPounds();
            final totalStr = Money(item.lineTotal).formatPounds();

            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        flex: 5,
                        child: pw.Text(
                          item.productName,
                          style: const pw.TextStyle(fontSize: 8),
                        ),
                      ),
                      pw.Expanded(
                        flex: 2,
                        child: pw.Text(
                          qtyStr,
                          style: const pw.TextStyle(fontSize: 8),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                      pw.Expanded(
                        flex: 3,
                        child: pw.Text(
                          priceStr,
                          style: const pw.TextStyle(fontSize: 8),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                      pw.Expanded(
                        flex: 3,
                        child: pw.Text(
                          totalStr,
                          style: const pw.TextStyle(fontSize: 8),
                          textAlign: pw.TextAlign.left,
                        ),
                      ),
                    ],
                  ),
                  if (item.lineDiscount > 0)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 1),
                      child: pw.Text(
                        '(خصم: -${Money(item.lineDiscount).formatPounds()})',
                        style: const pw.TextStyle(fontSize: 7),
                      ),
                    ),
                ],
              ),
            );
          }),

          _dividerDashed(),

          // Totals
          _totalRow('إجمالي الأصناف:', Money(invoice.subtotal).formatPounds()),
          if (invoice.discountAmount > 0)
            _totalRow('الخصم:', '-${Money(invoice.discountAmount).formatPounds()}'),
          pw.SizedBox(height: 2),
          _totalRow(
            'الإجمالي النهائي:',
            '${Money(invoice.total).formatPounds()} ج.م',
            isLarge: true,
          ),
          pw.SizedBox(height: 2),

          // Payments
          if (invoice.paidAmount > 0)
            _totalRow('المدفوع نقدًا:', Money(invoice.paidAmount).formatPounds()),
          if (changePiasters > 0)
            _totalRow('الباقي للعميل:', '${Money(changePiasters).formatPounds()} ج.م', isBold: true),
          if (invoice.creditAmount > 0)
            _totalRow('المتبقي آجل:', '${Money(invoice.creditAmount).formatPounds()} ج.م', isBold: true),

          _dividerDashed(),

          // Footer
          if (businessInfo.footer != null && businessInfo.footer!.isNotEmpty) ...[
            pw.Center(
              child: pw.Text(
                businessInfo.footer!,
                style: const pw.TextStyle(fontSize: 8),
                textAlign: pw.TextAlign.center,
              ),
            ),
            pw.SizedBox(height: 2),
          ],
          pw.Center(
            child: pw.Text(
              'شكراً لزيارتكم',
              style: pw.TextStyle(
                font: _boldFont,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ),
          if (businessInfo.brandFooter != null && businessInfo.brandFooter!.isNotEmpty) ...[
            pw.SizedBox(height: 4),
            pw.Center(
              child: pw.Text(
                businessInfo.brandFooter!,
                style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _buildA4Header({
    required pw.Context context,
    required InvoiceWithDetails details,
    required ReceiptBusinessInfo businessInfo,
    required bool isReprint,
  }) {
    final invoice = details.invoice;
    final isReturn = invoice.type == 'return';
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final formattedDate = dateFormat.format(invoice.createdAt.toLocal());

    // Page 2+ compact running header
    if (context.pageNumber > 1) {
      return pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 12),
        padding: const pw.EdgeInsets.only(bottom: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              businessInfo.name,
              style: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              '${isReturn ? "إشعار مرتجع" : "فاتورة مبيعات"} رقم ${invoice.number} (تابع صفحة ${context.pageNumber})',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
            pw.Text(formattedDate, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          ],
        ),
      );
    }

    // Page 1 Full Header
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Business Details
            pw.Expanded(
              flex: 3,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    businessInfo.name,
                    style: pw.TextStyle(
                      font: _boldFont,
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.teal900,
                    ),
                  ),
                  if (businessInfo.address != null && businessInfo.address!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text('العنوان: ${businessInfo.address!}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                  if (businessInfo.phone != null && businessInfo.phone!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text('الهاتف: ${businessInfo.phone!}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                  if (businessInfo.taxNumber != null && businessInfo.taxNumber!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text('الرقم الضريبي: ${businessInfo.taxNumber!}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                  if (businessInfo.commercialRegister != null && businessInfo.commercialRegister!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text('س.ت: ${businessInfo.commercialRegister!}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ],
              ),
            ),

            // Invoice Title & Meta Card
            pw.Expanded(
              flex: 2,
              child: pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: pw.BoxDecoration(
                        color: isReturn ? PdfColors.amber800 : PdfColors.teal800,
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      ),
                      child: pw.Text(
                        isReturn
                            ? 'إشعار مرتجع مبيعات'
                            : (invoice.creditAmount > 0 ? 'فاتورة مبيعات آجل' : 'فاتورة مبيعات نقدية'),
                        style: pw.TextStyle(font: _boldFont, fontSize: 10, color: PdfColors.white, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text('رقم الفاتورة: ${invoice.number}', style: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    pw.Text('التاريخ: $formattedDate', style: const pw.TextStyle(fontSize: 8.5)),
                    if (details.cashier?.name != null)
                      pw.Text('المسؤول: ${details.cashier!.name}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    if (isReprint) ...[
                      pw.SizedBox(height: 3),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.red700, width: 0.8),
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                        ),
                        child: pw.Text(
                          '*** نسخة (إعادة طباعة) ***',
                          style: pw.TextStyle(font: _boldFont, fontSize: 8, color: PdfColors.red800, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),

        // Customer Details Box (if customer present)
        if (details.customer != null) ...[
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
              color: PdfColors.grey50,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.RichText(
                    text: pw.TextSpan(
                      children: [
                        pw.TextSpan(text: 'العميل: ', style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                        pw.TextSpan(text: details.customer!.name, style: const pw.TextStyle(fontSize: 9)),
                      ],
                    ),
                  ),
                ),
                if (details.customer!.phone != null && details.customer!.phone!.isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8),
                    child: pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(text: 'الهاتف: ', style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                          pw.TextSpan(text: details.customer!.phone!, style: const pw.TextStyle(fontSize: 9)),
                        ],
                      ),
                    ),
                  ),
                if (details.customer!.address != null && details.customer!.address!.isNotEmpty)
                  pw.Expanded(
                    child: pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(text: 'العنوان: ', style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                          pw.TextSpan(text: details.customer!.address!, style: const pw.TextStyle(fontSize: 9)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
        ],
      ],
    );
  }

  List<pw.Widget> _buildA4Body({
    required pw.Context context,
    required InvoiceWithDetails details,
    required ReceiptBusinessInfo businessInfo,
    int? tenderedPiasters,
    int? previousBalancePiasters,
  }) {
    final invoice = details.invoice;

    return [
      // Items Table with Alternating Shading & Explicit Column Widths
      pw.TableHelper.fromTextArray(
        headerStyle: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        cellStyle: const pw.TextStyle(fontSize: 8.5),
        rowDecoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
        ),
        oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey50),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        headers: ['م', 'البيان / اسم الصنف', 'الوحدة', 'الكمية', 'سعر الوحدة', 'الخصم', 'الإجمالي'],
        columnWidths: {
          0: const pw.FixedColumnWidth(22),
          1: const pw.FlexColumnWidth(3.8),
          2: const pw.FlexColumnWidth(1.2),
          3: const pw.FlexColumnWidth(1.2),
          4: const pw.FlexColumnWidth(1.4),
          5: const pw.FlexColumnWidth(1.0),
          6: const pw.FlexColumnWidth(1.5),
        },
        cellAlignments: {
          0: pw.Alignment.center,
          1: pw.Alignment.centerRight,
          2: pw.Alignment.center,
          3: pw.Alignment.center,
          4: pw.Alignment.centerLeft,
          5: pw.Alignment.centerLeft,
          6: pw.Alignment.centerLeft,
        },
        data: List.generate(details.items.length, (i) {
          final item = details.items[i];
          return [
            '${i + 1}',
            item.productName,
            item.unitName,
            Qty(item.qtyMilli).format(),
            Money(item.unitPrice).formatPounds(),
            item.lineDiscount > 0 ? Money(item.lineDiscount).formatPounds() : '—',
            Money(item.lineTotal).formatPounds(),
          ];
        }),
      ),
      pw.SizedBox(height: 14),

      // Notes & Totals Container (kept together to avoid orphan totals)
      pw.Wrap(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              // Notes & Terms Box
              pw.Expanded(
                flex: 3,
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'ملاحظات وشروط البيع:',
                        style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 4),
                      if (invoice.note != null && invoice.note!.trim().isNotEmpty) ...[
                        pw.Text(invoice.note!.trim(), style: const pw.TextStyle(fontSize: 8.5)),
                        pw.SizedBox(height: 4),
                      ],
                      pw.Text(
                        '• البضاعة المباعة ترد وتستبدل طبقاً لأحكام القانون وخلال 14 يوماً بالفاتورة الأصلية.',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        '• توقيع العميل أدناه يعد إقراراً رسمياً باستلام كافة الأصناف الموضحة أعلاه بحالة ممتازة.',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 14),

              // Totals & Balance Breakdown Box
              pw.Expanded(
                flex: 2,
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                  ),
                  child: pw.Column(
                    children: [
                      _metaRow('إجمالي الأصناف:', Money(invoice.subtotal).formatPounds()),
                      if (invoice.discountAmount > 0)
                        _metaRow('الخصم:', '-${Money(invoice.discountAmount).formatPounds()}'),
                      pw.Container(
                        margin: const pw.EdgeInsets.symmetric(vertical: 3),
                        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: const pw.BoxDecoration(
                          color: PdfColors.grey200,
                          borderRadius: pw.BorderRadius.all(pw.Radius.circular(3)),
                        ),
                        child: _metaRow(
                          'الصافي المطلوب:',
                          '${Money(invoice.total).formatPounds()} ج.م',
                          isBold: true,
                        ),
                      ),
                      if (invoice.paidAmount > 0)
                        _metaRow('المدفوع نقدًا:', Money(invoice.paidAmount).formatPounds()),
                      if (invoice.creditAmount > 0)
                        _metaRow('المتبقي آجل:', Money(invoice.creditAmount).formatPounds()),

                      // Customer Balance Block
                      if (previousBalancePiasters != null) ...[
                        pw.Divider(color: PdfColors.grey300, height: 6),
                        _metaRow(
                          'الرصيد السابق:',
                          '${Money(previousBalancePiasters.abs()).formatPounds()} ج.م ${previousBalancePiasters >= 0 ? "(عليه)" : "(له)"}',
                        ),
                        _metaRow(
                          'آجل هذه الفاتورة:',
                          '+${Money(invoice.creditAmount).formatPounds()} ج.م',
                        ),
                        pw.Container(
                          margin: const pw.EdgeInsets.only(top: 2),
                          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
                          ),
                          child: _metaRow(
                            'الرصيد المستحق بعد الفاتورة:',
                            '${Money((previousBalancePiasters + invoice.creditAmount).abs()).formatPounds()} ج.م ${(previousBalancePiasters + invoice.creditAmount) >= 0 ? "(عليه)" : "(له)"}',
                            isBold: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 24),

          // Signatures Block
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text('توقيع المستلم (المشتري)', style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 30),
                  pw.Text('......................................................', style: const pw.TextStyle(fontSize: 8)),
                  pw.SizedBox(height: 2),
                  pw.Text('الاسم: ............................................', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text('توقيع المسؤول (البائع)', style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 30),
                  pw.Text('......................................................', style: const pw.TextStyle(fontSize: 8)),
                  pw.SizedBox(height: 2),
                  pw.Text('الاسم: ${details.cashier?.name ?? "المسؤول"}', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                ],
              ),
            ],
          ),
        ],
      ),
    ];
  }

  pw.Widget _buildA4Footer({
    required pw.Context context,
    required ReceiptBusinessInfo businessInfo,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            businessInfo.footer ?? 'شكراً لتعاملكم معنا',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
          pw.Text(
            businessInfo.brandFooter ?? 'برنامج يومية - Yomia POS',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600),
          ),
          pw.Text(
            'صفحة ${context.pageNumber} من ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );
  }

  pw.Widget _metaRow(String label, String value, {bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: isBold ? _boldFont : font,
              fontSize: 8,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: isBold ? _boldFont : font,
              fontSize: 8,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _totalRow(String label, String value, {bool isLarge = false, bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: isLarge || isBold ? _boldFont : font,
              fontSize: isLarge ? 11 : 8,
              fontWeight: isLarge || isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: isLarge || isBold ? _boldFont : font,
              fontSize: isLarge ? 11 : 8,
              fontWeight: isLarge || isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _dividerDashed() {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Text(
        '- - - - - - - - - - - - - - - - - - - - - - - - - - - - - -',
        style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
        textAlign: pw.TextAlign.center,
        maxLines: 1,
      ),
    );
  }

  String _paymentMethodLabel(String method, int creditAmount) {
    if (creditAmount > 0 && method == 'cash') {
      return 'جزئي (نقدي + آجل)';
    }
    switch (method) {
      case 'credit':
        return 'آجل';
      case 'cash':
      default:
        return 'نقداً';
    }
  }
}
