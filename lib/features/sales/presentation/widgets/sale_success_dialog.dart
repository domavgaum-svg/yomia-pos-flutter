import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/money_text.dart';
import '../../domain/models/invoice_with_details.dart';

class SaleSuccessDialog extends StatelessWidget {
  const SaleSuccessDialog({
    required this.invoiceDetails,
    required this.tenderedPiasters,
    required this.onNewSale,
    this.onPrintReceipt,
    super.key,
  });

  final InvoiceWithDetails invoiceDetails;
  final int tenderedPiasters;
  final VoidCallback onNewSale;
  final VoidCallback? onPrintReceipt;

  static Future<void> show(
    BuildContext context, {
    required InvoiceWithDetails invoiceDetails,
    required int tenderedPiasters,
    required VoidCallback onNewSale,
    VoidCallback? onPrintReceipt,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SaleSuccessDialog(
        invoiceDetails: invoiceDetails,
        tenderedPiasters: tenderedPiasters,
        onNewSale: onNewSale,
        onPrintReceipt: onPrintReceipt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invoice = invoiceDetails.invoice;
    final changePiasters = tenderedPiasters > invoice.paidAmount
        ? tenderedPiasters - invoice.paidAmount
        : 0;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Success icon
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: BrandColors.successContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: BrandColors.success,
                size: 48,
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'تم حفظ الفاتورة بنجاح',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: BrandColors.ink,
              ),
            ),
            const SizedBox(height: 6),

            Text(
              'فاتورة رقم: ${invoice.number}',
              style: const TextStyle(
                fontSize: 14,
                color: BrandColors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),

            // Change display if customer tendered more than total
            if (changePiasters > 0) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: BrandColors.successContainer,
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                  border: Border.all(color: BrandColors.success.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    const Text(
                      'المتبقي للعميل (الباقي)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.onSuccessContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    MoneyText(
                      piasters: changePiasters,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: BrandColors.success,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Summary table
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandColors.paper,
                borderRadius: BorderRadius.circular(BrandRadii.input),
              ),
              child: Column(
                children: [
                  _summaryRow(
                    'إجمالي الفاتورة',
                    Money(invoice.total).format(),
                    isBold: true,
                  ),
                  if (invoice.paidAmount > 0) ...[
                    const SizedBox(height: 6),
                    _summaryRow(
                      'المدفوع نقدًا',
                      Money(invoice.paidAmount).format(),
                    ),
                  ],
                  if (invoice.creditAmount > 0) ...[
                    const SizedBox(height: 6),
                    _summaryRow(
                      'المتبقي آجل',
                      Money(invoice.creditAmount).format(),
                      valueColor: BrandColors.brandAmber,
                    ),
                  ],
                  const SizedBox(height: 6),
                  _summaryRow(
                    'عدد الأصناف',
                    '${invoiceDetails.items.length}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Action buttons
            SizedBox(
              width: double.infinity,
              child: AppButton(
                text: 'فاتورة جديدة',
                onPressed: () {
                  Navigator.of(context).pop();
                  onNewSale();
                },
              ),
            ),
            const SizedBox(height: 10),
            if (onPrintReceipt != null)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.button),
                    ),
                    side: const BorderSide(color: BrandColors.outlineVariant),
                  ),
                  icon: const Icon(Icons.print_outlined, size: 20),
                  label: const Text('طباعة / مشاركة الإيصال'),
                  onPressed: onPrintReceipt,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value,
      {bool isBold = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: BrandColors.onSurfaceVariant,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: valueColor ?? BrandColors.ink,
          ),
        ),
      ],
    );
  }
}
