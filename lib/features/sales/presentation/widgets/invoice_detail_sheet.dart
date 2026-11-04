import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../shifts/data/shift_providers.dart';
import '../../data/invoice_repository.dart';
import '../../data/sales_providers.dart';
import '../../domain/models/invoice_with_details.dart';
import '../../domain/services/receipt_pdf_builder.dart';
import '../returns_screen.dart';
import 'void_invoice_dialog.dart';

class InvoiceDetailSheet extends ConsumerWidget {
  const InvoiceDetailSheet({
    required this.details,
    super.key,
  });

  final InvoiceWithDetails details;

  static Future<void> show(BuildContext context, InvoiceWithDetails details) {
    return showAppSheet<void>(
      context: context,
      fullHeight: true,
      builder: (_) => InvoiceDetailSheet(details: details),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoice = details.invoice;
    final isVoided = invoice.status == 'voided';
    final isReturn = invoice.type == 'return';
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final formattedDate = dateFormat.format(invoice.createdAt.toLocal());
    final openShiftAsync = ref.watch(openShiftStreamProvider);
    final activeShift = openShiftAsync.value;
    final canVoid = !isVoided &&
        invoice.type == 'sale' &&
        activeShift != null &&
        activeShift.id == invoice.shiftId;
    final canReturn = !isVoided && invoice.type == 'sale' && activeShift != null;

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
                          : isReturn
                              ? const Color(0xFFFFF3E0)
                              : BrandColors.successContainer,
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                    ),
                    child: Text(
                      isVoided ? 'ملغاة' : (isReturn ? 'إشعار مرتجع' : 'مكتملة'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isVoided
                            ? BrandColors.error
                            : (isReturn ? const Color(0xFFE65100) : BrandColors.success),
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
                          isReturn ? 'طريقة الاسترداد' : 'طريقة السداد',
                          isReturn
                              ? (invoice.creditAmount > 0 && invoice.paidAmount > 0
                                  ? 'نقداً + تخفيض آجل'
                                  : (invoice.creditAmount > 0 ? 'تخفيض آجل' : 'نقداً'))
                              : (invoice.creditAmount > 0 ? 'آجل / جزئي' : 'نقداً'),
                        ),
                        if (isReturn && invoice.originalInvoiceId != null) ...[
                          const SizedBox(height: 4),
                          _metaRow('النوع', 'مرتجع مبيعات'),
                          const SizedBox(height: 4),
                          FutureBuilder<Invoice?>(
                            future: ref.read(invoiceRepositoryProvider).getInvoiceById(invoice.originalInvoiceId!),
                            builder: (context, snap) {
                              final orig = snap.data;
                              return _metaRow('فاتورة البيع الأصلية', orig != null ? '#${orig.number}' : '#${invoice.originalInvoiceId}');
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Linked returns banner for sale invoices
                  if (!isReturn && !isVoided)
                    FutureBuilder<List<Invoice>>(
                      future: ref.read(invoiceRepositoryProvider).getReturnsForInvoice(invoice.id),
                      builder: (context, snap) {
                        final returns = snap.data ?? [];
                        if (returns.isEmpty) return const SizedBox.shrink();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(BrandRadii.card),
                            border: Border.all(color: const Color(0xFFFFB74D)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.assignment_return_outlined, size: 18, color: Color(0xFFE65100)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'تم عمل مرتجع على هذه الفاتورة: ${returns.map((r) => '${r.number} (${Money(r.total).format()})').join('، ')}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFE65100),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                  // Line Items Title
                  Text(
                    isReturn ? 'الأصناف المرتجعة' : 'بنود الفاتورة',
                    style: const TextStyle(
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
                            Text(
                              isReturn ? 'إجمالي المسترد' : 'الصافي المطلوب',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isReturn ? const Color(0xFFE65100) : BrandColors.primary,
                              ),
                            ),
                            MoneyText(
                              piasters: invoice.total,
                              fontSize: 18,
                              color: isReturn ? const Color(0xFFE65100) : BrandColors.primary,
                            ),
                          ],
                        ),
                        if (invoice.paidAmount > 0) ...[
                          const SizedBox(height: 6),
                          _totalRow(
                            isReturn ? 'مسترد نقداً' : 'المدفوع نقداً',
                            Money(invoice.paidAmount).format(),
                          ),
                        ],
                        if (invoice.creditAmount > 0) ...[
                          const SizedBox(height: 6),
                          _totalRow(
                            isReturn ? 'تخفيض آجل' : 'المتبقي آجل',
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
                          onPressed: () => _showPrintOptions(context, ref),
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
                          onPressed: () => _showShareOptions(context, ref),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Return / Void actions
                  if (!isVoided && invoice.type == 'sale')
                    Row(
                      children: [
                        Expanded(
                          child: FutureBuilder<List<ReturnableLine>>(
                            future: ref.read(invoiceRepositoryProvider).getReturnableLines(invoice.id),
                            builder: (context, snap) {
                              final lines = snap.data;
                              final isFullyReturned = lines != null &&
                                  lines.isNotEmpty &&
                                  lines.every((l) => l.remainingQtyMilli <= 0);
                              final isPartiallyReturned = lines != null &&
                                  lines.any((l) => l.remainingQtyMilli < l.originalItem.qtyMilli);

                              final isReturnAllowed = canReturn && !isFullyReturned;

                              return OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isFullyReturned ? Colors.grey : BrandColors.brandAmber,
                                  side: BorderSide(color: isFullyReturned ? Colors.grey.shade400 : BrandColors.brandAmber),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(BrandRadii.button),
                                  ),
                                ),
                                icon: const Icon(Icons.replay_rounded, size: 18),
                                label: Text(
                                  isFullyReturned
                                      ? 'مسترجعة بالكامل'
                                      : (isPartiallyReturned ? 'إرجاع باقي الأصناف' : 'مرتجع'),
                                ),
                                onPressed: isReturnAllowed
                                    ? () {
                                        Navigator.of(context).pop();
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => ReturnsScreen(initialInvoice: details),
                                          ),
                                        );
                                      }
                                    : null,
                              );
                            },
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
                            onPressed: canVoid
                                ? () {
                                    showDialog<void>(
                                      context: context,
                                      builder: (_) => VoidInvoiceDialog(
                                        details: details,
                                        onSuccess: () {
                                          Navigator.of(context).pop(); // close sheet
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text('تم إلغاء الفاتورة وتحديث المخزن والحسابات بنجاح'),
                                              backgroundColor: BrandColors.brandGreen,
                                            ),
                                          );
                                        },
                                      ),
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

  void _showPrintOptions(BuildContext context, WidgetRef ref) {
    showAppSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.print_outlined, color: BrandColors.primary),
                title: const Text('طباعة نموذج A4 كامل', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('مناسب للطابعات العادية ومبيعات الجملة والشركات'),
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(receiptServiceProvider).printReceipt(
                        details: details,
                        layout: ReceiptLayout.a4,
                        isReprint: true,
                      );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('طباعة إيصال حراري (80 مم)'),
                subtitle: const Text('مناسب لطابعات الكاشير ورول الفواتير السريع'),
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(receiptServiceProvider).printReceipt(
                        details: details,
                        layout: ReceiptLayout.thermal80mm,
                        isReprint: true,
                      );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showShareOptions(BuildContext context, WidgetRef ref) {
    final customerPhone = details.customer?.phone;

    showAppSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined, color: BrandColors.primary),
                title: const Text('مشاركة ملف A4 PDF (واتساب / تطبيقات)', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('كشف فاتورة كامل متعدد الصفحات للمراجعة والأرشفة'),
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(receiptServiceProvider).shareReceipt(
                        details: details,
                        layout: ReceiptLayout.a4,
                        isReprint: true,
                      );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.receipt_outlined),
                title: const Text('مشاركة إيصال حراري 80 مم'),
                subtitle: const Text('صورة إيصال كاشير سريع'),
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(receiptServiceProvider).shareReceipt(
                        details: details,
                        layout: ReceiptLayout.thermal80mm,
                        isReprint: true,
                      );
                },
              ),
              if (customerPhone != null && customerPhone.trim().isNotEmpty) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.chat_bubble_outline, color: BrandColors.brandGreen),
                  title: const Text('إرسال ملخص الفاتورة على واتساب العميل'),
                  subtitle: Text(customerPhone),
                  onTap: () {
                    Navigator.pop(ctx);
                    final receiptService = ref.read(receiptServiceProvider);
                    final message = receiptService.buildWhatsAppMessage(details: details);
                    receiptService.sendWhatsAppMessage(
                      phone: customerPhone,
                      message: message,
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
