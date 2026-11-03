import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/brand_check.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptLayout;
import '../../data/customer_providers.dart';
import '../../domain/models/ledger_models.dart';

class PaymentSuccessDialog extends ConsumerWidget {
  const PaymentSuccessDialog({
    super.key,
    required this.payment,
  });

  final CustomerPaymentResult payment;

  static Future<void> show(
    BuildContext context, {
    required CustomerPaymentResult payment,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PaymentSuccessDialog(payment: payment),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = payment.balance;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandCheck(
              size: 64,
              showLabel: false,
              color: BrandColors.brandGreen,
            ),
            const SizedBox(height: 16),
            const Text(
              'تم تسجيل السداد بنجاح',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: BrandColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'سند رقم: #PAY-${payment.ledgerId}',
              style: const TextStyle(
                fontSize: 14,
                color: BrandColors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),

            // Received Amount Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: BrandColors.primaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(BrandRadii.input),
                border: Border.all(color: BrandColors.primary.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  const Text(
                    'المبلغ المستلم نقداً',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  MoneyText.fromMoney(
                    payment.amount,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: BrandColors.ink,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Account Balance Status Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                color: balance.isPositive
                    ? BrandColors.error.withValues(alpha: 0.05)
                    : balance.isNegative
                        ? BrandColors.successContainer.withValues(alpha: 0.4)
                        : BrandColors.paper,
                borderRadius: BorderRadius.circular(BrandRadii.input),
                border: Border.all(
                  color: balance.isPositive
                      ? BrandColors.error.withValues(alpha: 0.2)
                      : balance.isNegative
                          ? BrandColors.success.withValues(alpha: 0.3)
                          : BrandColors.outlineVariant,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'الرصيد المتبقي:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: BrandColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    balance.isPositive
                        ? 'عليه ${balance.format()}'
                        : balance.isNegative
                            ? 'له ${balance.abs().format()}'
                            : '0.00 ج.م (مسوّى)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: balance.isPositive
                          ? BrandColors.error
                          : balance.isNegative
                              ? BrandColors.success
                              : BrandColors.ink,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Thermal 80mm Print
            AppButton(
              onPressed: () async {
                try {
                  await ref.read(paymentReceiptServiceProvider).printReceipt(
                        payment: payment,
                        layout: ReceiptLayout.thermal80mm,
                      );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تعذر طباعة الإيصال: $e'),
                        backgroundColor: BrandColors.error,
                      ),
                    );
                  }
                }
              },
              text: 'طباعة إيصال (80 مم)',
              icon: Icons.print,
            ),
            const SizedBox(height: 10),

            // A4 Share / Print
            SizedBox(
              height: 48,
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await ref.read(paymentReceiptServiceProvider).shareReceipt(
                          payment: payment,
                          layout: ReceiptLayout.a4,
                        );
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('تعذر مشاركة الإيصال: $e'),
                          backgroundColor: BrandColors.error,
                        ),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.share),
                label: const Text('مشاركة سند قبض (A4)'),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Close
            SizedBox(
              height: 44,
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('إغلاق'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
