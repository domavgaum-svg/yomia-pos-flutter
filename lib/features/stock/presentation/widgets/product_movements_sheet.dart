import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/stock_providers.dart';
import 'stock_adjustment_sheet.dart';

class ProductMovementsSheet extends ConsumerWidget {
  const ProductMovementsSheet({
    required this.productId,
    required this.productName,
    required this.unitName,
    required this.currentStockMilli,
    super.key,
  });

  final int productId;
  final String productName;
  final String unitName;
  final int currentStockMilli;

  static Future<void> show(
    BuildContext context, {
    required int productId,
    required String productName,
    required String unitName,
    required int currentStockMilli,
  }) {
    return showAppSheet<void>(
      context: context,
      builder: (context) => ProductMovementsSheet(
        productId: productId,
        productName: productName,
        unitName: unitName,
        currentStockMilli: currentStockMilli,
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final y = dt.year;
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$y/$m/$d - $h:$min';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movementsAsync = ref.watch(productStockMovementsStreamProvider(productId));
    final stockAsync = ref.watch(productCurrentStockStreamProvider(productId));
    final liveStock = stockAsync.value ?? currentStockMilli;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Handle bar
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

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BrandColors.primaryContainer.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.history, color: BrandColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      productName,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'الرصيد الحالي بالمخزن: ',
                          style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                        ),
                        Text(
                          Qty(liveStock).format(unitName),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: liveStock < 0 ? BrandColors.error : BrandColors.primary,
                          ),
                        ),
                      ],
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

          // Action buttons: Quick Adjust & Quick Damage
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.tune, size: 18),
                  label: const Text('تسوية رصيد'),
                  onPressed: () {
                    StockAdjustmentSheet.show(
                      context,
                      productId: productId,
                      productName: productName,
                      unitName: unitName,
                      currentStockMilli: liveStock,
                      mode: AdjustmentMode.manualAdjustment,
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.delete_outline, size: 18, color: BrandColors.error),
                  label: const Text('تسجيل تالف', style: TextStyle(color: BrandColors.error)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: BrandColors.error),
                  ),
                  onPressed: () {
                    StockAdjustmentSheet.show(
                      context,
                      productId: productId,
                      productName: productName,
                      unitName: unitName,
                      currentStockMilli: liveStock,
                      mode: AdjustmentMode.damage,
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),

          // Movements list
          Expanded(
            child: movementsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('تعذر تحميل الحركات: $err')),
              data: (movements) {
                if (movements.isEmpty) {
                  return const EmptyState(
                    title: 'لا توجد حركات مخزن',
                    description: 'لم تسجل أي حركة وارد أو منصرف أو تسوية لهذا المنتج بعد.',
                    icon: Icons.inventory_2_outlined,
                  );
                }

                return ListView.separated(
                  itemCount: movements.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = movements[index];
                    final isPositive = item.isPositive;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Type badge icon
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: item.type.badgeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(BrandRadii.card),
                            ),
                            child: Icon(item.type.icon, color: item.type.badgeColor, size: 20),
                          ),
                          const SizedBox(width: 12),

                          // Movement info & user & note
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      item.type.arabicName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const Spacer(),
                                    // Signed quantity
                                    Text(
                                      '${isPositive ? '+' : ''}${item.qty.format(unitName)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: isPositive
                                            ? BrandColors.brandGreen
                                            : BrandColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                                if (item.runningBalanceMilli != null) ...[
                                  const SizedBox(height: 2),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      const Text(
                                        'الرصيد بعد الحركة: ',
                                        style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                                      ),
                                      Text(
                                        Qty(item.runningBalanceMilli!).format(unitName),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: item.runningBalanceMilli! < 0
                                              ? BrandColors.error
                                              : BrandColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 4),

                                // User & timestamp
                                Row(
                                  children: [
                                    const Icon(Icons.person_outline, size: 14, color: BrandColors.onSurfaceVariant),
                                    const SizedBox(width: 4),
                                    Text(
                                      item.userName,
                                      style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                                    ),
                                    const SizedBox(width: 12),
                                    const Icon(Icons.access_time, size: 14, color: BrandColors.onSurfaceVariant),
                                    const SizedBox(width: 4),
                                    Text(
                                      _formatDateTime(item.movement.createdAt),
                                      style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                                    ),
                                  ],
                                ),

                                // Note
                                if (item.movement.note != null &&
                                    item.movement.note!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: BrandColors.paper,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'ملاحظة: ${item.movement.note!}',
                                      style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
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
