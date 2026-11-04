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
  });

  final String name;
  final String? phone;
  final String? address;
  final String? footer;
  final String? brandFooter;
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

    final pageFormat = layout == ReceiptLayout.thermal80mm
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
        theme: pw.ThemeData.withFont(
          base: font,
          bold: _boldFont,
        ),
        build: (context) {
          if (layout == ReceiptLayout.thermal80mm) {
            return _buildThermalContent(
              details: details,
              businessInfo: businessInfo,
              isReprint: isReprint,
              tenderedPiasters: tenderedPiasters,
            );
          } else {
            return _buildA4Content(
              details: details,
              businessInfo: businessInfo,
              isReprint: isReprint,
              tenderedPiasters: tenderedPiasters,
              previousBalancePiasters: previousBalancePiasters,
            );
          }
        },
      ),
    );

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

  pw.Widget _buildA4Content({
    required InvoiceWithDetails details,
    required ReceiptBusinessInfo businessInfo,
    required bool isReprint,
    int? tenderedPiasters,
    int? previousBalancePiasters,
  }) {
    final invoice = details.invoice;
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final formattedDate = dateFormat.format(invoice.createdAt.toLocal());

    return pw.Directionality(
      textDirection: pw.TextDirection.rtl,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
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
                  if (businessInfo.address != null)
                    pw.Text(businessInfo.address!, style: const pw.TextStyle(fontSize: 10)),
                  if (businessInfo.phone != null)
                    pw.Text('هاتف: ${businessInfo.phone!}', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    invoice.type == 'return' ? 'إشعار مرتجع' : 'فاتورة بيع',
                    style: pw.TextStyle(font: _boldFont, fontSize: 18, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text('رقم: ${invoice.number}', style: const pw.TextStyle(fontSize: 11)),
                  pw.Text('التاريخ: $formattedDate', style: const pw.TextStyle(fontSize: 10)),
                  if (isReprint)
                    pw.Container(
                      margin: const pw.EdgeInsets.only(top: 4),
                      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
                      child: pw.Text(
                        'نسخة (إعادة طباعة)',
                        style: pw.TextStyle(font: _boldFont, fontSize: 9, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // Customer info box (if customer exists)
          if (details.customer != null) ...[
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('العميل: ${details.customer!.name}', style: const pw.TextStyle(fontSize: 10)),
                  if (details.customer!.phone != null)
                    pw.Text('هاتف: ${details.customer!.phone!}', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
          ],

          // Table
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headers: ['م', 'الصنف', 'الوحدة', 'الكمية', 'سعر الوحدة', 'الخصم', 'الإجمالي'],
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
          pw.SizedBox(height: 16),

          // Notes & Totals
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              // Notes block (if present)
              if (invoice.note != null && invoice.note!.trim().isNotEmpty)
                pw.Expanded(
                  child: pw.Container(
                    margin: const pw.EdgeInsets.only(left: 16),
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'ملاحظات:',
                          style: pw.TextStyle(font: _boldFont, fontSize: 10, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          invoice.note!,
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                )
              else
                pw.Spacer(),

              // Totals block
              pw.Container(
                width: 250,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  children: [
                    _metaRow('إجمالي الأصناف:', Money(invoice.subtotal).formatPounds()),
                    if (invoice.discountAmount > 0)
                      _metaRow('الخصم:', '-${Money(invoice.discountAmount).formatPounds()}'),
                    _metaRow(
                      'الصافي المطلوب:',
                      '${Money(invoice.total).formatPounds()} ج.م',
                      isBold: true,
                    ),
                    if (invoice.paidAmount > 0)
                      _metaRow('المدفوع نقدًا:', Money(invoice.paidAmount).formatPounds()),
                    if (invoice.creditAmount > 0)
                      _metaRow('المتبقي آجل:', Money(invoice.creditAmount).formatPounds()),
                    if (previousBalancePiasters != null) ...[
                      pw.Divider(color: PdfColors.grey300, height: 8),
                      _metaRow(
                        'الرصيد السابق:',
                        '${Money(previousBalancePiasters).formatPounds()} ج.م ${previousBalancePiasters >= 0 ? "عليه" : "له"}',
                      ),
                      _metaRow(
                        'الرصيد بعد الفاتورة:',
                        '${(Money(previousBalancePiasters) + Money(invoice.creditAmount)).formatPounds()} ج.م ${(previousBalancePiasters + invoice.creditAmount) >= 0 ? "عليه" : "له"}',
                        isBold: true,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          pw.Spacer(),

          // Signatures
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                children: [
                  pw.Text('توقيع المستلم', style: const pw.TextStyle(fontSize: 10)),
                  pw.SizedBox(height: 25),
                  pw.Text('................................', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.Column(
                children: [
                  pw.Text('توقيع البائع', style: const pw.TextStyle(fontSize: 10)),
                  pw.SizedBox(height: 25),
                  pw.Text('................................', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),

          // Brand Footer
          if (businessInfo.brandFooter != null)
            pw.Center(
              child: pw.Text(
                businessInfo.brandFooter!,
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
              ),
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
