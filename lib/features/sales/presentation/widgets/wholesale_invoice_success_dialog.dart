import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/money_text.dart';
import '../../data/sales_providers.dart';
import '../../domain/models/invoice_with_details.dart';
import '../../domain/services/receipt_pdf_builder.dart';

/// Modal dialog presented immediately after saving a wholesale invoice.
///
/// Provides quick one-tap actions to preview, share (WhatsApp), and print the
/// official A4 invoice per `docs/04 §7` and `docs/07 §8.3`, or start a new invoice.
class WholesaleInvoiceSuccessDialog extends ConsumerWidget {
  const WholesaleInvoiceSuccessDialog({
    required this.invoiceDetails,
    this.previousBalancePiasters,
    this.tenderedPiasters,
    required this.onNewInvoice,
    super.key,
  });

  final InvoiceWithDetails invoiceDetails;
  final int? previousBalancePiasters;
  final int? tenderedPiasters;
  final VoidCallback onNewInvoice;

  static Future<void> show(
    BuildContext context, {
    required InvoiceWithDetails invoiceDetails,
    int? previousBalancePiasters,
    int? tenderedPiasters,
    required VoidCallback onNewInvoice,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => WholesaleInvoiceSuccessDialog(
        invoiceDetails: invoiceDetails,
        previousBalancePiasters: previousBalancePiasters,
        tenderedPiasters: tenderedPiasters,
        onNewInvoice: onNewInvoice,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receiptService = ref.read(receiptServiceProvider);
    final inv = invoiceDetails.invoice;
    final customer = invoiceDetails.customer;
    final customerPhone = customer?.phone;

    final isCredit = inv.creditAmount > 0;
    final isCash = inv.creditAmount == 0;
    final isPartial = inv.paidAmount > 0 && inv.creditAmount > 0;

    final String paymentLabel = isCash
        ? 'نقدي بالكامل'
        : (isPartial ? 'دفع جزئي' : 'آجل بالكامل');

    return Dialog(
      backgroundColor: BrandColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Success Icon
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: BrandColors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: BrandColors.primary,
                  size: 42,
                ),
              ),
            ),
            const SizedBox(height: 12),

            const Center(
              child: Text(
                'تم حفظ الفاتورة بنجاح',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: BrandColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 4),

            Center(
              child: Text(
                'فاتورة رقم: ${inv.number}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: BrandColors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Summary Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandColors.paper,
                borderRadius: BorderRadius.circular(BrandRadii.card),
                border: Border.all(color: BrandColors.outlineVariant),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'إجمالي الفاتورة',
                        style: TextStyle(fontSize: 14, color: BrandColors.onSurfaceVariant),
                      ),
                      MoneyText(
                        piasters: inv.total,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),

                  // Customer & Payment Info
                  if (customer != null) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('العميل', style: TextStyle(fontSize: 12)),
                        Text(
                          customer.name,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('طريقة الدفع', style: TextStyle(fontSize: 12)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isCredit
                              ? BrandColors.warning.withValues(alpha: 0.15)
                              : BrandColors.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          paymentLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isCredit ? BrandColors.warning : BrandColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (inv.paidAmount > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('المدفوع نقدًا', style: TextStyle(fontSize: 12)),
                        MoneyText(piasters: inv.paidAmount, fontSize: 12),
                      ],
                    ),
                  ],

                  if (inv.creditAmount > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('المتبقي آجل', style: TextStyle(fontSize: 12)),
                        MoneyText(
                          piasters: inv.creditAmount,
                          fontSize: 12,
                          style: const TextStyle(fontWeight: FontWeight.bold, color: BrandColors.warning),
                        ),
                      ],
                    ),
                  ],

                  if (previousBalancePiasters != null) ...[
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('الرصيد السابق', style: TextStyle(fontSize: 12)),
                        MoneyText(
                          piasters: previousBalancePiasters!,
                          fontSize: 12,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'الرصيد الإجمالي الجديد',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        MoneyText(
                          piasters: previousBalancePiasters! + inv.creditAmount,
                          fontSize: 13,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: BrandColors.error,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Print & Share buttons (A4 format)
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    text: 'مشاركة A4 (واتساب)',
                    icon: Icons.share,
                    onPressed: () {
                      receiptService.shareReceipt(
                        details: invoiceDetails,
                        layout: ReceiptLayout.a4,
                        previousBalancePiasters: previousBalancePiasters,
                        tenderedPiasters: tenderedPiasters,
                      );
                    },
                  ),
                ),
                if (customerPhone != null && customerPhone.trim().isNotEmpty) ...[
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.chat_bubble_outline),
                    tooltip: 'إرسال رسالة واتساب',
                    onPressed: () {
                      final message = receiptService.buildWhatsAppMessage(
                        details: invoiceDetails,
                        previousBalancePiasters: previousBalancePiasters,
                      );
                      receiptService.sendWhatsAppMessage(
                        phone: customerPhone,
                        message: message,
                      );
                    },
                  ),
                ],
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  icon: const Icon(Icons.print_outlined),
                  tooltip: 'طباعة A4',
                  onPressed: () {
                    receiptService.printReceipt(
                      details: invoiceDetails,
                      layout: ReceiptLayout.a4,
                      previousBalancePiasters: previousBalancePiasters,
                      tenderedPiasters: tenderedPiasters,
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Start New Invoice button
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BrandRadii.button),
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('فاتورة جديدة', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () {
                Navigator.of(context).pop();
                onNewInvoice();
              },
            ),
          ],
        ),
      ),
    );
  }
}
