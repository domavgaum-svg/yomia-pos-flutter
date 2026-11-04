import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../catalog/data/catalog_providers.dart';
import '../../../stock/data/stock_providers.dart';
import '../../domain/models/cart_line.dart';
import 'quantity_edit_sheet.dart';

/// Renders a single line item in the sale cart list with a quantity stepper,
/// unit badge, price, live stock indicators, and swipe-to-delete.
class CartItemTile extends ConsumerWidget {
  const CartItemTile({
    required this.line,
    required this.onIncrement,
    required this.onDecrement,
    required this.onQuantitySet,
    required this.onDelete,
    this.stockMilli,
    this.allowNegativeStock,
    super.key,
  });

  final CartLine line;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final ValueChanged<Qty> onQuantitySet;
  final VoidCallback onDelete;
  final int? stockMilli;
  final bool? allowNegativeStock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveStockAsync = ref.watch(productCurrentStockStreamProvider(line.productId));
    final liveProductAsync = ref.watch(productWithDetailsStreamProvider(line.productId));
    final flags = ref.watch(currentFeatureFlagsProvider);
    final settingsRepo = ref.watch(settingsRepositoryProvider);

    final effectiveAllowNegative = allowNegativeStock ??
        settingsRepo.getBool(SettingsKeys.allowNegativeStock, defaultValue: true);

    final product = liveProductAsync.value;
    final isTracked = product?.trackStock ?? true;
    final minStockMilli = product?.minStockMilli ?? 0;
    final currentStock = stockMilli ?? liveStockAsync.value;

    final isExceedingStock = isTracked && currentStock != null && line.baseQty.milli > currentStock;
    final isNegativeStock = isTracked && currentStock != null && currentStock < 0;
    final isLowStock = isTracked &&
        currentStock != null &&
        flags.lowStockAlerts &&
        currentStock >= 0 &&
        minStockMilli > 0 &&
        currentStock <= minStockMilli &&
        !isExceedingStock;
    return Dismissible(
      key: ValueKey(line.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        color: BrandColors.error,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: BrandColors.surface,
          border: Border(
            bottom: BorderSide(
              color: BrandColors.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.productName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: BrandColors.paper,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              line.unitName,
                              style: const TextStyle(
                                fontSize: 11,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (line.packageId != null && line.packageFactorMilli != 1000)
                            Text(
                              '(= ${(line.baseQty.milli / 1000).toStringAsFixed(line.baseQty.milli % 1000 == 0 ? 0 : 2)} وحدة)',
                              style: const TextStyle(
                                fontSize: 11,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                          MoneyText(
                            piasters: line.unitPrice.piasters,
                            style: const TextStyle(
                              fontSize: 13,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          ),
                          if (line.lineDiscount > const Money.zero()) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: BrandColors.brandAmber.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.discount,
                                    size: 11,
                                    color: BrandColors.brandAmber,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    'خصم: ${line.lineDiscount.pounds}.${line.lineDiscount.remainingPiasters.toString().padLeft(2, '0')}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: BrandColors.brandAmber,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      piasters: line.lineTotal.piasters,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildStepper(context),
                  ],
                ),
              ],
            ),
            if (isNegativeStock) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: BrandColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(BrandRadii.pill),
                  border: Border.all(color: BrandColors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 14, color: BrandColors.error),
                    const SizedBox(width: 4),
                    Text(
                      'رصيد سالب بالمخزن: ${(currentStock / 1000).toStringAsFixed(1)} ${line.unitName}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: BrandColors.error,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isExceedingStock) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: effectiveAllowNegative
                      ? BrandColors.warningContainer
                      : BrandColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                  border: Border.all(
                    color: effectiveAllowNegative
                        ? BrandColors.warning.withValues(alpha: 0.5)
                        : BrandColors.error.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      effectiveAllowNegative ? Icons.warning_amber_rounded : Icons.block,
                      size: 16,
                      color: effectiveAllowNegative ? BrandColors.warning : BrandColors.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        effectiveAllowNegative
                            ? 'الكمية تتجاوز الرصيد المتاح (المتاح: ${(currentStock / 1000).toStringAsFixed(1)} ${line.unitName})'
                            : 'غير مسموح بالبيع بالسالب (المتاح: ${(currentStock / 1000).toStringAsFixed(1)} ${line.unitName})',
                        style: TextStyle(
                          fontSize: 12,
                          color: effectiveAllowNegative ? BrandColors.warning : BrandColors.error,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (isLowStock) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: BrandColors.warningContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(BrandRadii.pill),
                  border: Border.all(color: BrandColors.warning.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.info_outline, size: 13, color: BrandColors.warning),
                    const SizedBox(width: 4),
                    Text(
                      'نواقص (المتاح بالمخزن: ${(currentStock / 1000).toStringAsFixed(1)} ${line.unitName})',
                      style: const TextStyle(
                        fontSize: 11,
                        color: BrandColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStepper(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: BrandColors.paper,
        borderRadius: BorderRadius.circular(BrandRadii.button),
        border: Border.all(color: BrandColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepperButton(
            icon: Icons.remove,
            onPressed: onDecrement,
          ),
          InkWell(
            onTap: () => _openQuantityDialog(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              constraints: const BoxConstraints(minWidth: 38),
              alignment: Alignment.center,
              child: Text(
                line.qty.isWhole
                    ? line.qty.units.toString()
                    : (line.qty.milli / 1000).toStringAsFixed(3).replaceAll(RegExp(r'0+$'), ''),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: BrandColors.ink,
                ),
              ),
            ),
          ),
          _stepperButton(
            icon: Icons.add,
            onPressed: onIncrement,
          ),
        ],
      ),
    );
  }

  Widget _stepperButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onPressed();
      },
      borderRadius: BorderRadius.circular(BrandRadii.button),
      child: Container(
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(8),
        child: Icon(icon, size: 18, color: BrandColors.ink),
      ),
    );
  }

  void _openQuantityDialog(BuildContext context) {
    showAppSheet<Qty>(
      context: context,
      builder: (_) => QuantityEditSheet(
        initialQty: line.qty,
        unitName: line.unitName,
        onSubmitted: (qty) {
          Navigator.of(context).pop();
          onQuantitySet(qty);
        },
      ),
    );
  }
}
