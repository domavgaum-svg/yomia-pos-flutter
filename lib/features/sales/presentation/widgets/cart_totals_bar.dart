import 'package:flutter/material.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/money_text.dart';
import '../../domain/models/cart_totals.dart';

class CartTotalsBar extends StatelessWidget {
  const CartTotalsBar({
    required this.totals,
    required this.onDiscountTap,
    required this.onPayTap,
    super.key,
  });

  final CartTotals totals;
  final VoidCallback onDiscountTap;
  final VoidCallback onPayTap;

  @override
  Widget build(BuildContext context) {
    final hasDiscount = totals.discountAmount > const Money.zero();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            offset: const Offset(0, -3),
            blurRadius: 10,
          ),
        ],
        border: const Border(
          top: BorderSide(color: BrandColors.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${totals.linesCount} أصناف (${totals.itemCount.isWhole ? totals.itemCount.units : (totals.itemCount.milli / 1000).toStringAsFixed(1)} قطعة)',
                          style: const TextStyle(
                            fontSize: 13,
                            color: BrandColors.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (hasDiscount) ...[
                        const Text(
                          'قبل: ',
                          style: TextStyle(
                            fontSize: 12,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                        MoneyText(
                          piasters: totals.subtotal.piasters,
                          style: const TextStyle(
                            fontSize: 12,
                            decoration: TextDecoration.lineThrough,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: onDiscountTap,
                  borderRadius: BorderRadius.circular(BrandRadii.pill),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: hasDiscount
                          ? BrandColors.brandAmber.withValues(alpha: 0.15)
                          : BrandColors.paper,
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                      border: Border.all(
                        color: hasDiscount
                            ? BrandColors.brandAmber
                            : BrandColors.outlineVariant,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.discount_outlined,
                          size: 14,
                          color: hasDiscount ? BrandColors.brandAmber : BrandColors.ink,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          hasDiscount
                              ? 'خصم: ${totals.discountAmount.pounds}.${totals.discountAmount.remainingPiasters.toString().padLeft(2, '0')}'
                              : 'إضافة خصم',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: hasDiscount ? BrandColors.brandAmber : BrandColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'الإجمالي المطلوب',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MoneyText(
                    piasters: totals.total.piasters,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: BrandColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: AppButton(
                text: totals.total.piasters > 0
                    ? 'دفع ${totals.total.pounds}.${totals.total.remainingPiasters.toString().padLeft(2, '0')} ج.م'
                    : 'دفع',
                onPressed: totals.linesCount > 0 ? onPayTap : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
