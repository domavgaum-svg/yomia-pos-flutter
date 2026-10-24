import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/widgets/money_text.dart';
import '../../data/sales_providers.dart';
import '../../domain/models/invoice_with_details.dart';
import '../../domain/services/receipt_pdf_builder.dart';

class InvoiceDetailSheet extends ConsumerWidget {
  const InvoiceDetailSheet({
    required this.details,
    super.key,
  });

  final InvoiceWithDetails details;

  static Future<void> show(BuildContext context, InvoiceWithDetails details) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => InvoiceDetailSheet(details: details),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoice = details.invoice;
    final isVoided = invoice.status == 'voided';
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final formattedDate = dateFormat.format(invoice.createdAt.toLocal());
    final currentUser = ref.watch(currentUserProvider);
    final isManagerOrHigher = currentUser?.role == 'manager' || currentUser?.role == 'owner';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      child: Column(
        crossAxisAlignment: pwCrossStretch(),
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: BrandColors.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    invoice.number,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isVoided
                          ? BrandColors.error.withValues(alpha: 0.1)
                          : BrandColors.successContainer,
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                    ),
                    child: Text(
                      isVoided ? 'ملغاة' : 'مكتملة',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isVoided ? BrandColors.error : BrandColors.success,
                      ),
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 6),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Meta Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BrandColors.paper,
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                      border: Border.all(color: BrandColors.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        _metaRow('التاريخ والوقت', formattedDate),
                        const SizedBox(height: 4),
                        _metaRow('الكاشير', details.cashier?.name ?? '—'),
                        if (details.customer != null) ...[
                          const SizedBox(height: 4),
                          _metaRow('العميل', details.customer!.name),
                        ],
                        const SizedBox(height: 4),
                        _metaRow(
                          'طريقة السداد',
                          invoice.creditAmount > 0 ? 'آجل / جزئي' : 'نقداً',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Line Items Title
                  const Text(
                    'بنود الفاتورة',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Items list
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: details.items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = details.items[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.productName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: BrandColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${Qty(item.qtyMilli).format()} × ${Money(item.unitPrice).format()}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: BrandColors.onSurfaceVariant,
                                    ),
                                  ),
                                  if (item.lineDiscount > 0)
                                    Text(
                                      'خصم: -${Money(item.lineDiscount).format()}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: BrandColors.brandAmber,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            MoneyText(
                              piasters: item.lineTotal,
                              fontSize: 14,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  // Totals Summary Box
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BrandColors.paper,
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                      border: Border.all(color: BrandColors.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        _totalRow('إجمالي الأصناف', Money(invoice.subtotal).format()),
                        if (invoice.discountAmount > 0) ...[
                          const SizedBox(height: 6),
                          _totalRow('الخصم', '-${Money(invoice.discountAmount).format()}'),
                        ],
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'الصافي المطلوب',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.primary,
                              ),
                            ),
                            MoneyText(
                              piasters: invoice.total,
                              fontSize: 18,
                              color: BrandColors.primary,
                            ),
                          ],
                        ),
                        if (invoice.paidAmount > 0) ...[
                          const SizedBox(height: 6),
                          _totalRow('المدفوع نقداً', Money(invoice.paidAmount).format()),
                        ],
                        if (invoice.creditAmount > 0) ...[
                          const SizedBox(height: 6),
                          _totalRow(
                            'المتبقي آجل',
                            Money(invoice.creditAmount).format(),
                            valueColor: BrandColors.brandAmber,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Actions
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(BrandRadii.button),
                            ),
                            side: const BorderSide(color: BrandColors.outlineVariant),
                          ),
                          icon: const Icon(Icons.print_outlined, size: 18),
                          label: const Text('إعادة طباعة (نسخة)'),
                          onPressed: () {
                            ref.read(receiptServiceProvider).printReceipt(
                              details: details,
                              isReprint: true,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(BrandRadii.button),
                            ),
                            side: const BorderSide(color: BrandColors.outlineVariant),
                          ),
                          icon: const Icon(Icons.share_outlined, size: 18),
                          label: const Text('مشاركة PDF'),
                          onPressed: () {
                            ref.read(receiptServiceProvider).shareReceipt(
                              details: details,
                              layout: ReceiptLayout.thermal80mm,
                              isReprint: true,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Step 4.6 Return / Void actions placeholders
                  if (!isVoided)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: BrandColors.brandAmber,
                              side: const BorderSide(color: BrandColors.brandAmber),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(BrandRadii.button),
                              ),
                            ),
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: const Text('مرتجع'),
                            onPressed: isManagerOrHigher
                                ? () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('شاشة المرتجعات تكتمل في الخطوة 4.6')),
                                    );
                                  }
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: BrandColors.error,
                              side: const BorderSide(color: BrandColors.error),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(BrandRadii.button),
                              ),
                            ),
                            icon: const Icon(Icons.cancel_outlined, size: 18),
                            label: const Text('إلغاء الفاتورة'),
                            onPressed: isManagerOrHigher
                                ? () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('إلغاء الفاتورة يكتمل في الخطوة 4.6')),
                                    );
                                  }
                                : null,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static CrossAxisAlignment pwCrossStretch() => CrossAxisAlignment.stretch;

  Widget _metaRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: BrandColors.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: BrandColors.ink,
          ),
        ),
      ],
    );
  }

  Widget _totalRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: BrandColors.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: valueColor ?? BrandColors.ink,
          ),
        ),
      ],
    );
  }
}
