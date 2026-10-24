import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../reports/domain/services/report_pdf_builder.dart' show ReportPdfLayout;
import '../../data/stock_count_providers.dart';
import '../../domain/models/stock_count_models.dart';

class StockCountDetailScreen extends ConsumerWidget {
  const StockCountDetailScreen({
    required this.countId,
    super.key,
  });

  final int countId;

  void _showPdfOptions(BuildContext context, WidgetRef ref, StockCountReviewData review) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تقرير الجرد (PDF)'),
        content: const Text('اختر صيغة التقرير للطباعة أو المشاركة:'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.print, size: 18),
            label: const Text('بون حراري (80 مم)'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(stockCountPdfServiceProvider).printStockCount(
                    data: review,
                    layout: ReportPdfLayout.thermal80mm,
                  );
            },
          ),
          FilledButton.icon(
            icon: const Icon(Icons.share, size: 18),
            label: const Text('مشاركة تقرير A4'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(stockCountPdfServiceProvider).shareStockCount(
                    data: review,
                    layout: ReportPdfLayout.a4,
                  );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewAsync = ref.watch(stockCountReviewDataProvider(countId));

    return Scaffold(
      appBar: AppBar(
        title: Text('تفاصيل الجرد #$countId'),
        actions: [
          reviewAsync.maybeWhen(
            data: (review) => IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              tooltip: 'تقرير PDF',
              onPressed: () => _showPdfOptions(context, ref, review),
            ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: reviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('خطأ: $e')),
        data: (review) {
          final dateFormat = intl.DateFormat('yyyy/MM/dd HH:mm');
          final startedStr = dateFormat.format(review.count.startedAt.toLocal());
          final confirmedStr = review.count.confirmedAt != null
              ? dateFormat.format(review.count.confirmedAt!.toLocal())
              : '—';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header Card
              Card(
                elevation: 0,
                color: BrandColors.paper,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'إذن جرد رقم: #${review.count.number}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: review.status.badgeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(BrandRadii.pill),
                            ),
                            child: Text(
                              review.status.label,
                              style: TextStyle(
                                color: review.status.badgeColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('نطاق الجرد: ${review.scope.label}', style: const TextStyle(fontSize: 13)),
                      Text('القائم بالجرد: ${review.startedByName} | البدء: $startedStr',
                          style: const TextStyle(fontSize: 13)),
                      if (review.confirmedByName != null)
                        Text('تم الاعتماد بواسطة: ${review.confirmedByName} | في: $confirmedStr',
                            style: const TextStyle(fontSize: 13)),
                      if (review.count.note != null && review.count.note!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'ملاحظات: ${review.count.note}',
                            style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // KPI Row
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      'أصناف الجرد',
                      '${review.countedItems.length}',
                      BrandColors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMetricCard(
                      'قيمة العجز (-)',
                      review.totalShortageValue.format(),
                      BrandColors.error,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMetricCard(
                      'قيمة الزيادة (+)',
                      review.totalOverageValue.format(),
                      BrandColors.brandGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Items Section Title
              const Text(
                'بيان الأصناف والفروقات:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),

              // Items List
              ...review.countedItems.map((item) {
                final sign = item.isOverage ? '+' : '';
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.card),
                    side: const BorderSide(color: BrandColors.outlineVariant),
                  ),
                  child: ListTile(
                    title: Text(item.productName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      'رصيد النظام: ${item.systemQty.format()} | الفعلي: ${item.countedQty.format()} | الفارق: $sign${item.diffQty.format()}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          item.isMatched ? 'مطابق' : item.diffValue.format(),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: item.isMatched
                                ? BrandColors.brandGreen
                                : (item.isShortage ? BrandColors.error : BrandColors.brandGreen),
                          ),
                        ),
                        Text(
                          item.isMatched ? '0 ج.م' : (item.isShortage ? 'عجز' : 'زيادة'),
                          style: TextStyle(
                            fontSize: 11,
                            color: item.isMatched
                                ? BrandColors.brandGreen
                                : (item.isShortage ? BrandColors.error : BrandColors.brandGreen),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.share, size: 18),
                      label: const Text('مشاركة PDF'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => _showPdfOptions(context, ref, review),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      text: 'طباعة التقرير',
                      icon: Icons.print,
                      onPressed: () => _showPdfOptions(context, ref, review),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
