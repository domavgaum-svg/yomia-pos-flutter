import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../data/stock_count_providers.dart';
import '../../domain/models/stock_count_models.dart';
import 'stock_count_start_sheet.dart';

class StockCountsListScreen extends ConsumerWidget {
  const StockCountsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeDraftAsync = ref.watch(activeDraftStockCountProvider);
    final pastCountsAsync = ref.watch(pastStockCountsProvider);
    final currentUser = ref.watch(currentUserProvider);
    final isManagerOrOwner = currentUser != null &&
        (UserRole.fromValue(currentUser.role) == UserRole.manager ||
            UserRole.fromValue(currentUser.role) == UserRole.owner);

    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل جرد المخزن'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(pastStockCountsProvider);
              ref.invalidate(activeDraftStockCountProvider);
            },
          ),
        ],
      ),
      floatingActionButton: isManagerOrOwner
          ? FloatingActionButton.extended(
              heroTag: 'fab_new_stock_count',
              backgroundColor: BrandColors.brandGreen,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('بدء جرد جديد'),
              onPressed: () => StockCountStartSheet.show(context),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Active Draft Banner
          activeDraftAsync.when(
            data: (draft) {
              if (draft == null) return const SizedBox.shrink();

              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: BrandColors.warningContainer,
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(color: BrandColors.brandAmber),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pending_actions, color: BrandColors.brandAmber, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'يوجد جرد قيد التنفيذ (#${draft.number})',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'نطاق: ${StockCountScope.fromValue(draft.scope).label}',
                            style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: BrandColors.brandAmber),
                      onPressed: () => context.push('/stock/counts/${draft.id}'),
                      child: const Text('متابعة الجرد'),
                    ),
                  ],
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text('خطأ في تحميل الجرد الحالي: $e', style: const TextStyle(color: BrandColors.error, fontSize: 12)),
            ),
          ),

          // Header
          const Text(
            'العمليات السابقة:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),

          // Past counts list
          pastCountsAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (e, _) => Center(child: Text('خطأ في تحميل السجل: $e')),
            data: (counts) {
              if (counts.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        const Text('لا توجد عمليات جرد سابقة مسجلة'),
                        const SizedBox(height: 8),
                        if (isManagerOrOwner)
                          TextButton.icon(
                            icon: const Icon(Icons.add),
                            label: const Text('بدء أول جرد الآن'),
                            onPressed: () => StockCountStartSheet.show(context),
                          ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: counts.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = counts[index];
                  final dateFormat = intl.DateFormat('yyyy/MM/dd HH:mm');
                  final dateStr = dateFormat.format(item.count.startedAt.toLocal());

                  return Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.card),
                      side: const BorderSide(color: BrandColors.outlineVariant),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      title: Row(
                        children: [
                          Text(
                            '#${item.count.number}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: item.status.badgeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(BrandRadii.pill),
                            ),
                            child: Text(
                              item.status.label,
                              style: TextStyle(fontSize: 11, color: item.status.badgeColor, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            item.scope.label,
                            style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'بواسطة: ${item.startedByName} | $dateStr',
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text('الأصناف: ${item.totalItemsCount}', style: const TextStyle(fontSize: 12)),
                                const SizedBox(width: 12),
                                if (item.shortagesCount > 0)
                                  Text(
                                    'عجز: ${item.shortagesCount} (${item.totalShortageValue.format()})',
                                    style: const TextStyle(fontSize: 12, color: BrandColors.error),
                                  ),
                                const SizedBox(width: 8),
                                if (item.overagesCount > 0)
                                  Text(
                                    'زيادة: ${item.overagesCount}',
                                    style: const TextStyle(fontSize: 12, color: BrandColors.brandGreen),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      onTap: () {
                        if (item.status == StockCountStatus.draft) {
                          context.push('/stock/counts/${item.count.id}');
                        } else {
                          context.push('/stock/counts/${item.count.id}/detail');
                        }
                      },
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
