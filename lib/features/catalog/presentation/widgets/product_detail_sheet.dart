import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../stock/presentation/widgets/stock_adjustment_sheet.dart';
import '../../data/catalog_providers.dart';
import '../../domain/models/product_models.dart';
import 'product_form_sheet.dart';

class ProductDetailSheet extends ConsumerWidget {
  const ProductDetailSheet({
    super.key,
    required this.productWithDetails,
  });

  final ProductWithDetails productWithDetails;

  static Future<void> show(
    BuildContext context, {
    required ProductWithDetails productWithDetails,
  }) {
    return showAppSheet<void>(
      context: context,
      fullHeight: false,
      builder: (context) => ProductDetailSheet(productWithDetails: productWithDetails),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final p = productWithDetails;
    final unit = p.unit;
    final currentUser = ref.watch(currentUserProvider);
    final canSeeCost =
        currentUser != null && UserRole.fromValue(currentUser.role) != UserRole.cashier;

    final movementsAsync = ref.watch(productStockMovementsFamily(p.id));

    final stockQty = Qty(p.stockMilli);
    final formattedStock = stockQty.format();
    final formattedSellPrice = Money(p.sellPrice).format();
    final formattedCostPrice = Money(p.costPrice).format();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: BrandColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (p.category != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: BrandColors.paper,
                              borderRadius: BorderRadius.circular(BrandRadii.pill),
                              border: Border.all(color: BrandColors.outlineVariant),
                            ),
                            child: Text(
                              p.category!.name,
                              style: const TextStyle(
                                fontSize: 12,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: BrandColors.paper,
                            borderRadius: BorderRadius.circular(BrandRadii.pill),
                          ),
                          child: Text(
                            'الوحدة: ${unit.name}',
                            style: const TextStyle(fontSize: 12, color: BrandColors.ink),
                          ),
                        ),
                        if (!p.isActive) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: BrandColors.error.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(BrandRadii.pill),
                            ),
                            child: Text(
                              l10n.inactive,
                              style: const TextStyle(
                                fontSize: 12,
                                color: BrandColors.error,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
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
          const Divider(height: 24),

          // Price & Margin Card
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: BrandColors.paper,
                          borderRadius: BorderRadius.circular(BrandRadii.card),
                          border: Border.all(color: BrandColors.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.sellPrice,
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formattedSellPrice,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.brandGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (canSeeCost) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: BrandColors.paper,
                            borderRadius: BorderRadius.circular(BrandRadii.card),
                            border: Border.all(color: BrandColors.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.costPrice,
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                formattedCostPrice,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: BrandColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),

                // Stock Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.isNegativeStock
                        ? BrandColors.error.withValues(alpha: 0.08)
                        : (p.isLowStock
                            ? BrandColors.warningContainer.withValues(alpha: 0.4)
                            : BrandColors.primaryContainer.withValues(alpha: 0.3)),
                    borderRadius: BorderRadius.circular(BrandRadii.card),
                    border: Border.all(
                      color: p.isNegativeStock
                          ? BrandColors.error.withValues(alpha: 0.3)
                          : (p.isLowStock
                              ? BrandColors.warning.withValues(alpha: 0.4)
                              : BrandColors.brandGreen.withValues(alpha: 0.3)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        p.isNegativeStock
                            ? Icons.error_outline
                            : (p.isLowStock ? Icons.warning_amber : Icons.inventory_2_outlined),
                        size: 32,
                        color: p.isNegativeStock
                            ? BrandColors.error
                            : (p.isLowStock ? BrandColors.warning : BrandColors.brandGreen),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.stockNow,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              p.trackStock
                                  ? '$formattedStock ${unit.name}'
                                  : 'غير مخزّن (خدمة / بند غير ملموس)',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: p.isNegativeStock
                                    ? BrandColors.error
                                    : (p.isLowStock ? BrandColors.warning : BrandColors.brandGreen),
                              ),
                            ),
                            if (p.trackStock && p.minStockMilli > 0)
                              Text(
                                'الحد الأدنى للطلب: ${Qty(p.minStockMilli).format()} ${unit.name}',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (p.trackStock) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.tune, size: 16),
                          label: const Text('تسوية رصيد'),
                          onPressed: () {
                            StockAdjustmentSheet.show(
                              context,
                              productId: p.id,
                              productName: p.name,
                              unitName: unit.name,
                              currentStockMilli: p.stockMilli,
                              mode: AdjustmentMode.manualAdjustment,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.delete_outline, size: 16, color: BrandColors.error),
                          label: const Text('تسجيل تالف', style: TextStyle(color: BrandColors.error)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: BrandColors.error),
                          ),
                          onPressed: () {
                            StockAdjustmentSheet.show(
                              context,
                              productId: p.id,
                              productName: p.name,
                              unitName: unit.name,
                              currentStockMilli: p.stockMilli,
                              mode: AdjustmentMode.damage,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),

                // Barcodes
                if (p.barcodes.isNotEmpty) ...[
                  Text(
                    l10n.barcodes,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: p.barcodes.map((b) {
                      return Chip(
                        avatar: b.isPrimary
                            ? const Icon(Icons.star, size: 14, color: BrandColors.brandAmber)
                            : const Icon(Icons.qr_code, size: 14, color: Colors.grey),
                        label: Text(
                          b.barcode,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                        ),
                        backgroundColor: BrandColors.paper,
                        side: const BorderSide(color: BrandColors.outlineVariant),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],

                // Packages
                if (p.packages.isNotEmpty) ...[
                  Text(
                    l10n.packages,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...p.packages.map((pkg) {
                    final factorStr = (pkg.factorMilli / 1000)
                        .toStringAsFixed(pkg.factorMilli % 1000 == 0 ? 0 : 2);
                    final sellPriceStr = pkg.sellPrice != null
                        ? Money(pkg.sellPrice!).format()
                        : l10n.autoDerivedPrice;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: BrandColors.paper,
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        border: Border.all(color: BrandColors.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 18, color: BrandColors.brandGreen),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pkg.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                Text(
                                  'التحويل: $factorStr ${unit.name} | البيع: $sellPriceStr'
                                  '${pkg.wholesalePrice != null ? ' | جملة: ${Money(pkg.wholesalePrice!).format()}' : ''}'
                                  '${pkg.barcode != null ? ' | باركود: ${pkg.barcode}' : ''}',
                                  style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                ],

                // Notes
                if (p.notes != null && p.notes!.isNotEmpty) ...[
                  Text(
                    l10n.notes,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BrandColors.paper,
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                    ),
                    child: Text(
                      p.notes!,
                      style: TextStyle(color: Colors.grey.shade800, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Movement History Section
                Text(
                  l10n.movementHistory,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                movementsAsync.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (_, _) => const SizedBox(),
                  data: (movements) {
                    if (movements.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          l10n.noMovementsYet,
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                        ),
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: movements.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final m = movements[index];
                        final isPositive = m.qtyMilli > 0;
                        final qtyFormatted = Qty(m.qtyMilli.abs()).format();

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: isPositive
                                ? BrandColors.primaryContainer.withValues(alpha: 0.5)
                                : BrandColors.error.withValues(alpha: 0.12),
                            child: Icon(
                              isPositive ? Icons.add : Icons.remove,
                              size: 16,
                              color: isPositive ? BrandColors.brandGreen : BrandColors.error,
                            ),
                          ),
                          title: Text(
                            _movementTypeName(m.type),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            m.note ?? m.createdAt.toLocal().toString().split('.').first,
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                          ),
                          trailing: Text(
                            '${isPositive ? '+' : '-'}$qtyFormatted ${unit.name}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isPositive ? BrandColors.brandGreen : BrandColors.error,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),

          const SizedBox(height: 16),

          // Actions Row
          Row(
            children: [
              // Deactivate / Activate Button
              OutlinedButton.icon(
                onPressed: () async {
                  final confirm = await ConfirmDialog.show(
                    context,
                    title: p.isActive ? l10n.deactivate : l10n.activate,
                    message: p.isActive
                        ? l10n.deactivateProductConfirm
                        : l10n.activateProductConfirm,
                    confirmLabel: p.isActive ? l10n.deactivate : l10n.activate,
                    isDestructive: p.isActive,
                  );
                  if (confirm == true && context.mounted) {
                    final service = ref.read(productServiceProvider);
                    if (currentUser != null) {
                      final role = UserRole.fromValue(currentUser.role);
                      if (p.isActive) {
                        await service.deactivateProduct(
                          p.id,
                          userId: currentUser.id,
                          userRole: role,
                        );
                      } else {
                        await service.activateProduct(
                          p.id,
                          userId: currentUser.id,
                          userRole: role,
                        );
                      }
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    }
                  }
                },
                icon: Icon(
                  p.isActive ? Icons.block : Icons.check_circle_outline,
                  size: 18,
                  color: p.isActive ? BrandColors.error : BrandColors.brandGreen,
                ),
                label: Text(
                  p.isActive ? l10n.deactivate : l10n.activate,
                  style: TextStyle(
                    color: p.isActive ? BrandColors.error : BrandColors.brandGreen,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Edit Button
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await ProductFormSheet.show(
                      context,
                      productWithDetails: p,
                    );
                  },
                  icon: const Icon(Icons.edit, size: 18),
                  label: Text(l10n.edit),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BrandColors.brandGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _movementTypeName(String type) {
    switch (type) {
      case 'opening':
        return 'رصيد افتتاحي';
      case 'purchase':
        return 'استلام بضاعة';
      case 'sale':
        return 'فاتورة بيع';
      case 'sale_return':
        return 'مرتجع بيع';
      case 'purchase_return':
        return 'مرتجع للمورد';
      case 'count_adjustment':
        return 'تسوية جرد';
      case 'damage':
        return 'تسجيل تالف';
      case 'manual_adjustment':
        return 'تسوية يدوية';
      case 'void_reversal':
        return 'إلغاء فاتورة';
      default:
        return type;
    }
  }
}
