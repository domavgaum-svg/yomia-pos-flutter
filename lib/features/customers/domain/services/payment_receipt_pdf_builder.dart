import 'dart:typed_data';

import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/money/money.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart'
    show ReceiptBusinessInfo, ReceiptLayout;
import '../models/ledger_models.dart';

/// Generates printable and shareable PDF receipts for customer cash payments (سداد حساب عميل).
///
/// Supports 80mm thermal roll format and A4 document format with Arabic RTL typography.
class PaymentReceiptPdfBuilder {
  const PaymentReceiptPdfBuilder({
    required this.font,
    this.fontBold,
  });

  final pw.Font font;
  final pw.Font? fontBold;

  pw.Font get _boldFont => fontBold ?? font;

  Future<Uint8List> build({
    required CustomerPaymentResult payment,
    required ReceiptBusinessInfo businessInfo,
    ReceiptLayout layout = ReceiptLayout.thermal80mm,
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
            return _buildThermalContent(payment, businessInfo);
          } else {
            return _buildA4Content(payment, businessInfo);
          }
        },
      ),
    );

    return pdf.save();
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Thermal 80mm
  // ───────────────────────────────────────────────────────────────────────────

  pw.Widget _buildThermalContent(
    CustomerPaymentResult payment,
    ReceiptBusinessInfo businessInfo,
  ) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final formattedDate = dateFormat.format(payment.createdAt.toLocal());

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
                style: const pw.TextStyle(fontSize: 9),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
          if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Center(
              child: pw.Text(
                'هاتف: ${businessInfo.phone}',
                style: const pw.TextStyle(fontSize: 9),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
          pw.SizedBox(height: 8),

          // Title badge
          pw.Center(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                'إيصال استلام نقدية (سداد حساب)',
                style: pw.TextStyle(
                  font: _boldFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ),
          pw.SizedBox(height: 6),

          _buildDashedLine(),
          pw.SizedBox(height: 4),

          // Metadata rows
          _buildInfoRow('رقم السند:', '#PAY-${payment.ledgerId}'),
          _buildInfoRow('التاريخ:', formattedDate),
          _buildInfoRow('اسم العميل:', payment.customerName),
          if (payment.customerPhone != null && payment.customerPhone!.isNotEmpty)
            _buildInfoRow('هاتف العميل:', payment.customerPhone!),
          _buildInfoRow('المستلم (الكاشير):', payment.operatorName),
          _buildInfoRow('الوردية:', '#${payment.shiftId}'),

          pw.SizedBox(height: 4),
          _buildDashedLine(),
          pw.SizedBox(height: 6),

          // Paid Amount Box
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 1.5),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              children: [
                pw.Text(
                  'المبلغ المستلم نقداً',
                  style: pw.TextStyle(
                    font: _boldFont,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  payment.amount.format(),
                  style: pw.TextStyle(
                    font: _boldFont,
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (payment.note != null && payment.note!.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'البيان: ${payment.note}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
              ],
            ),
          ),

          pw.SizedBox(height: 8),
          _buildDashedLine(),
          pw.SizedBox(height: 4),

          // Account Balance Summary
          _buildBalanceRow('الرصيد السابق:', _formatBalanceWithLabel(payment.previousBalance)),
          _buildBalanceRow('المبلغ المسدد:', '- ${payment.amount.format()}'),
          _buildDashedLine(),
          pw.SizedBox(height: 2),
          _buildBalanceRow(
            'الرصيد المتبقي:',
            _formatBalanceWithLabel(payment.balance),
            isBold: true,
          ),

          pw.SizedBox(height: 10),
          _buildDashedLine(),
          pw.SizedBox(height: 12),

          // Signatures row
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text('توقيع المستلم', style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 18),
                  pw.Text('....................', style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text('توقيع العميل', style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 18),
                  pw.Text('....................', style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 14),
          if (businessInfo.footer != null && businessInfo.footer!.isNotEmpty) ...[
            pw.Center(
              child: pw.Text(
                businessInfo.footer!,
                style: const pw.TextStyle(fontSize: 8),
                textAlign: pw.TextAlign.center,
              ),
            ),
            pw.SizedBox(height: 4),
          ],
          if (businessInfo.brandFooter != null)
            pw.Center(
              child: pw.Text(
                businessInfo.brandFooter!,
                style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
                textAlign: pw.TextAlign.center,
              ),
            ),
          pw.SizedBox(height: 10),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // A4 Document
  // ───────────────────────────────────────────────────────────────────────────

  pw.Widget _buildA4Content(
    CustomerPaymentResult payment,
    ReceiptBusinessInfo businessInfo,
  ) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final formattedDate = dateFormat.format(payment.createdAt.toLocal());

    return pw.Directionality(
      textDirection: pw.TextDirection.rtl,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // Header Bar
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Business side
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
                    pw.Text(businessInfo.address!, style: const pw.TextStyle(fontSize: 10)),
                  if (businessInfo.phone != null && businessInfo.phone!.isNotEmpty)
                    pw.Text('هاتف: ${businessInfo.phone}', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              // Document metadata
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey100,
                      border: pw.Border.all(color: PdfColors.grey400),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      'سند قبض نقدية',
                      style: pw.TextStyle(
                        font: _boldFont,
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'رقم السند: #PAY-${payment.ledgerId}',
                    style: pw.TextStyle(font: _boldFont, fontSize: 11),
                  ),
                  pw.Text('التاريخ: $formattedDate', style: const pw.TextStyle(fontSize: 10)),
                  pw.Text('الوردية: #${payment.shiftId}', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 16),
          pw.Divider(thickness: 1, color: PdfColors.grey400),
          pw.SizedBox(height: 12),

          // Customer info card
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
              borderRadius: pw.BorderRadius.circular(6),
              color: PdfColors.grey50,
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'استلمنا من السيد / العميل:',
                        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        payment.customerName,
                        style: pw.TextStyle(
                          font: _boldFont,
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (payment.customerPhone != null && payment.customerPhone!.isNotEmpty)
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'رقم الهاتف:',
                        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        payment.customerPhone!,
                        style: pw.TextStyle(font: _boldFont, fontSize: 12),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          pw.SizedBox(height: 20),

          // Big Amount Banner
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 1.5),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'مبلغ وقدره (نقداً):',
                      style: pw.TextStyle(
                        font: _boldFont,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (payment.note != null && payment.note!.isNotEmpty) ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'وذلك عن: ${payment.note}',
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                    ],
                  ],
                ),
                pw.Text(
                  payment.amount.format(),
                  style: pw.TextStyle(
                    font: _boldFont,
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 24),

          // Statement Reconcile Table
          pw.Text(
            'حركة وتأثير السداد على الحساب:',
            style: pw.TextStyle(
              font: _boldFont,
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),

          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            columnWidths: const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(3),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text('البيان', style: pw.TextStyle(font: _boldFont, fontSize: 11)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text('المبلغ / الرصيد', style: pw.TextStyle(font: _boldFont, fontSize: 11)),
                  ),
                ],
              ),
              pw.TableRow(
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text('الرصيد السابق قبل السداد:', style: const pw.TextStyle(fontSize: 11)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(_formatBalanceWithLabel(payment.previousBalance), style: const pw.TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              pw.TableRow(
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text('المبلغ المحصل والمسدد نقداً:', style: const pw.TextStyle(fontSize: 11)),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(payment.amount.format(), style: const pw.TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey50),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      'الرصيد الحالي المتبقي بعد السداد:',
                      style: pw.TextStyle(font: _boldFont, fontSize: 11, fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      _formatBalanceWithLabel(payment.balance),
                      style: pw.TextStyle(font: _boldFont, fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),

          pw.Spacer(),

          // Signatures section
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              pw.Column(
                children: [
                  pw.Text('المحصل (الكاشير): ${payment.operatorName}', style: const pw.TextStyle(fontSize: 11)),
                  pw.SizedBox(height: 30),
                  pw.Text('التوقيع: ....................................', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.Column(
                children: [
                  pw.Text('توقيع العميل المستلم منه', style: const pw.TextStyle(fontSize: 11)),
                  pw.SizedBox(height: 30),
                  pw.Text('التوقيع: ....................................', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey300),
          pw.SizedBox(height: 6),

          // Footer
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              if (businessInfo.footer != null)
                pw.Text(businessInfo.footer!, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
              if (businessInfo.brandFooter != null)
                pw.Text(businessInfo.brandFooter!, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
            ],
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Helpers
  // ───────────────────────────────────────────────────────────────────────────

  String _formatBalanceWithLabel(Money balance) {
    if (balance.isPositive) {
      return '${balance.format()} (عليه)';
    } else if (balance.isNegative) {
      return '${balance.abs().format()} (له)';
    } else {
      return '0.00 ج.م (مسوّى)';
    }
  }

  pw.Widget _buildInfoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: _boldFont,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildBalanceRow(String label, String value, {bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: isBold ? _boldFont : font,
              fontSize: isBold ? 11 : 9.5,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: _boldFont,
              fontSize: isBold ? 11 : 9.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildDashedLine() {
    return pw.Container(
      margin: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Text(
        '- ' * 32,
        style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey500),
        maxLines: 1,
      ),
    );
  }
}
