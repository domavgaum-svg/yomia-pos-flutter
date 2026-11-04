import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/money_text.dart';
import '../../data/stock_providers.dart';

class CategoryValuationSheet extends ConsumerWidget {
  const CategoryValuationSheet({
    required this.onSelectCategory,
    super.key,
  });

  final ValueChanged<int?> onSelectCategory;

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<int?> onSelectCategory,
  }) {
    return showAppSheet<void>(
      context: context,
      builder: (context) => CategoryValuationSheet(
        onSelectCategory: onSelectCategory,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valuationsAsync = ref.watch(categoryStockValuationsStreamProvider);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: BrandColors.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Title & close
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BrandColors.primaryContainer.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.pie_chart_outline, color: BrandColors.primary),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'توزيع قيمة المخزون حسب الأقسام',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'اضغط على أي قسم لعرض وتصفية منتجاته بالمخزن',
                      style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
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
          const SizedBox(height: 12),
          const Divider(),

          // Categories list
          Expanded(
            child: valuationsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('خطأ في تحميل البيانات: $err')),
              data: (valuations) {
                if (valuations.isEmpty) {
                  return const EmptyState(
                    title: 'لا توجد بيانات مخزون',
                    description: 'لم تسجل أي منتجات في المخزن بعد.',
                    icon: Icons.inventory_2_outlined,
                  );
                }

                final totalValuation = valuations.fold<int>(
                  0,
                  (sum, v) => sum + v.totalValuationPiasters,
                );

                return ListView.separated(
                  itemCount: valuations.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = valuations[index];
                    final double percentage = totalValuation > 0
                        ? (item.totalValuationPiasters / totalValuation).clamp(0.0, 1.0)
                        : 0.0;

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        side: const BorderSide(color: BrandColors.outlineVariant),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        onTap: () {
                          Navigator.of(context).pop();
                          onSelectCategory(item.categoryId);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.category_outlined, size: 18, color: BrandColors.primary),
                                      const SizedBox(width: 8),
                                      Text(
                                        item.categoryName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                      ),
                                    ],
                                  ),
                                  MoneyText(
                                    piasters: item.totalValuationPiasters,
                                    fontSize: 14,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: BrandColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${item.productsCount} صنف بالمخزن',
                                    style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                                  ),
                                  Text(
                                    '${(percentage * 100).toStringAsFixed(1)}%',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              LinearProgressIndicator(
                                value: percentage,
                                backgroundColor: BrandColors.paper,
                                color: BrandColors.primary,
                                minHeight: 6,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
