import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../reports/data/report_providers.dart';
import '../../../reports/domain/services/report_pdf_builder.dart';

/// On-screen Z-Report summary modal for a closed shift with PDF Print & Share support.
class ZReportSheet extends ConsumerWidget {
  const ZReportSheet({
    required this.shift,
    super.key,
  });

  final Shift shift;

  static Future<void> show(BuildContext context, Shift shift) {
    return showAppSheet<void>(
      context: context,
      builder: (_) => ZReportSheet(shift: shift),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(shiftZReportDataProvider(shift.id));
    final screenHeight = MediaQuery.of(context).size.height;

    final difference = shift.difference ?? 0;
    final isMatched = difference == 0;
    final isShortage = difference < 0;

    return Container(
      height: screenHeight * 0.9,
      decoration: const BoxDecoration(
        color: BrandColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: BrandColors.brandGreen.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.receipt_long, color: BrandColors.brandGreen, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تقرير الوردية (Z-Report)',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: BrandColors.ink,
                                ),
                          ),
                          Text(
                            'وردية رقم #${shift.id} · جهاز (${shift.deviceId})',
                            style: const TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const Divider(height: 20),

          // Scrollable Body
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Timestamps card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BrandColors.paper,
                      borderRadius: BorderRadius.circular(BrandRadii.card),
                      border: Border.all(color: BrandColors.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        _buildMetaRow('تاريخ الفتح:', _formatDate(shift.openedAt)),
                        if (shift.closedAt != null) ...[
                          const SizedBox(height: 6),
                          _buildMetaRow('تاريخ الإغلاق:', _formatDate(shift.closedAt!)),
                        ],
                        const SizedBox(height: 6),
                        _buildMetaRow('الحالة:', shift.status == 'closed' ? 'مغلقة' : 'مفتوحة'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Cash Breakdown Box
                  const Text(
                    'حركة النقدية في الدرج',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),

                  _buildRow('رصيد بداية الوردية:', Money(shift.openingCash).format()),

                  reportAsync.when(
                    data: (data) => Column(
                      children: [
                        _buildRow('مبيعات نقدية محصلة (+):', data.cashCollectedOnSales.format()),
                        if (data.totalDebtCollected.piasters > 0)
                          _buildRow('تحصيل مديونيات (+):', data.totalDebtCollected.format()),
                        if (data.totalDeposits.piasters > 0)
                          _buildRow('إيداعات في الدرج (+):', data.totalDeposits.format()),
                        if (data.totalExpenses.piasters > 0)
                          _buildRow('مصروفات نثرية (-):', data.totalExpenses.format()),
                        if (data.totalWithdrawals.piasters > 0)
                          _buildRow('مسحوبات نقدية (-):', data.totalWithdrawals.format()),
                        if (data.cashRefundedOnReturns.piasters > 0)
                          _buildRow('مرتجعات نقدية (-):', data.cashRefundedOnReturns.format()),
                      ],
                    ),
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: LinearProgressIndicator(),
                    ),
                    error: (_, _) => const SizedBox.shrink(),
                  ),

                  const Divider(),
                  _buildRow('النقدية المتوقعة في الدرج:', Money(shift.expectedCash ?? 0).format(), isBold: true),
                  _buildRow('النقدية الفعلية المحصاة:', Money(shift.countedCash ?? 0).format(), isBold: true),
                  const Divider(),

                  // Difference Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isMatched
                          ? BrandColors.success.withValues(alpha: 0.1)
                          : isShortage
                              ? BrandColors.error.withValues(alpha: 0.1)
                              : BrandColors.brandAmber.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(BrandRadii.card),
                      border: Border.all(
                        color: isMatched
                            ? BrandColors.success
                            : isShortage
                                ? BrandColors.error
                                : BrandColors.brandAmber,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isMatched
                                ? 'الدرج متطابق تماماً'
                                : isShortage
                                    ? 'عجز في الدرج:'
                                    : 'زيادة في الدرج:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isMatched
                                  ? BrandColors.success
                                  : isShortage
                                      ? BrandColors.error
                                      : BrandColors.warning,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          Money(difference.abs()).format(),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: isMatched
                                ? BrandColors.success
                                : isShortage
                                    ? BrandColors.error
                                    : BrandColors.warning,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Sales Summary when report data is loaded
                  reportAsync.when(
                    data: (data) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 20),
                        const Text(
                          'ملخص المبيعات والفواتير',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        _buildRow('عدد فواتير البيع:', '${data.salesCount}'),
                        _buildRow('إجمالي المبيعات:', data.grossSales.format()),
                        if (data.creditSold.piasters > 0)
                          _buildRow('مبيعات آجلة:', data.creditSold.format()),
                        if (data.partialSalesCount > 0)
                          _buildRow('فواتير سداد جزئي:', '${data.partialSalesCount}'),
                        if (data.returnsCount > 0)
                          _buildRow('المرتجعات (${data.returnsCount}):', data.returnTotal.format()),
                        if (data.voidsCount > 0)
                          _buildRow('الفواتير الملغاة (${data.voidsCount}):', data.voidsTotal.format()),
                        const Divider(),
                        _buildRow('صافي المبيعات:', data.netSales.format(), isBold: true),

                        // Top 5 products
                        if (data.topProducts.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          const Text(
                            'أكثر 5 أصناف مبيعاً في الوردية',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 8),
                          ...data.topProducts.map(
                            (p) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${p.productName} (${Qty(p.soldQtyMilli).format()} ${p.unitName})',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  Text(
                                    p.revenue.format(),
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],

                        // Expenses list
                        if (data.expenses.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          const Text(
                            'المصروفات النثرية في الوردية',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 8),
                          ...data.expenses.map(
                            (e) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(e.reason, style: const TextStyle(fontSize: 13)),
                                  ),
                                  Text(
                                    e.amount.format(),
                                    style: const TextStyle(color: BrandColors.error, fontWeight: FontWeight.w600, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),

                  if (shift.note != null && shift.note!.trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'ملاحظات الإغلاق: ${shift.note}',
                      style: const TextStyle(
                        fontStyle: FontStyle.italic,
                        color: BrandColors.onSurfaceVariant,
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          // Print & Share Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.share, size: 18),
                  label: const Text('مشاركة PDF'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: BrandColors.brandGreen,
                    side: const BorderSide(color: BrandColors.brandGreen),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => _showShareDialog(context, ref),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  text: 'طباعة التقرير',
                  icon: Icons.print,
                  onPressed: () => _showPrintDialog(context, ref),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إغلاق التقرير'),
          ),
        ],
      ),
    );
  }

  void _showPrintDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('طباعة تقرير الوردية'),
        content: const Text('اختر صيغة وتنسيق الطباعة المناسب:'),
        actions: [
          TextButton(
            child: const Text('بون حراري (80 مم)'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final data = await ref.read(shiftZReportDataProvider(shift.id).future);
              await ref.read(reportPdfServiceProvider).printShiftZReport(
                    data: data,
                    layout: ReportPdfLayout.thermal80mm,
                  );
            },
          ),
          FilledButton(
            child: const Text('ورقة A4'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final data = await ref.read(shiftZReportDataProvider(shift.id).future);
              await ref.read(reportPdfServiceProvider).printShiftZReport(
                    data: data,
                    layout: ReportPdfLayout.a4,
                  );
            },
          ),
        ],
      ),
    );
  }

  void _showShareDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مشاركة تقرير الوردية'),
        content: const Text('اختر صيغة الملف المراد مشاركته (واتساب/درايف):'),
        actions: [
          TextButton(
            child: const Text('بون حراري (80 مم)'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final data = await ref.read(shiftZReportDataProvider(shift.id).future);
              await ref.read(reportPdfServiceProvider).shareShiftZReport(
                    data: data,
                    layout: ReportPdfLayout.thermal80mm,
                  );
            },
          ),
          FilledButton(
            child: const Text('ورقة A4'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final data = await ref.read(shiftZReportDataProvider(shift.id).future);
              await ref.read(reportPdfServiceProvider).shareShiftZReport(
                    data: data,
                    layout: ReportPdfLayout.a4,
                  );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: BrandColors.ink,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isBold ? BrandColors.brandGreen : BrandColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant)),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: BrandColors.ink)),
      ],
    );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.year}/${local.month}/${local.day} $h:$m';
  }
}
