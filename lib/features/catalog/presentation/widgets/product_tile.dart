import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/models/product_models.dart';

class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.productWithDetails,
    required this.onTap,
  });

  final ProductWithDetails productWithDetails;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final p = productWithDetails;
    final unit = p.unit;

    // Derived stock representation
    final stockQty = Qty(p.stockMilli);
    final formattedStock = stockQty.format();

    final formattedPrice = Money(p.sellPrice).format();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(BrandRadii.card),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(BrandRadii.card),
          border: Border.all(
            color: p.isActive
                ? BrandColors.outlineVariant.withValues(alpha: 0.5)
                : BrandColors.error.withValues(alpha: 0.3),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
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
                        p.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: p.isActive ? BrandColors.ink : Colors.grey.shade600,
                          decoration: p.isActive ? null : TextDecoration.lineThrough,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (p.category != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: BrandColors.paper,
                                borderRadius: BorderRadius.circular(BrandRadii.pill),
                                border: Border.all(color: BrandColors.outlineVariant),
                              ),
                              child: Text(
                                p.category!.name,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                  color: BrandColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (p.primaryBarcodeString != null) ...[
                            Icon(Icons.qr_code, size: 14, color: Colors.grey.shade600),
                            const SizedBox(width: 3),
                            Text(
                              p.primaryBarcodeString!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formattedPrice,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: BrandColors.brandGreen,
                      ),
                    ),
                    Text(
                      '/${unit.name}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (!p.isActive) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                    ),
                    child: Text(
                      l10n.inactive,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (!p.trackStock) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: BrandColors.paper,
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                    ),
                    child: Text(
                      'غير مخزّن',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ] else if (p.isNegativeStock) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: BrandColors.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.warning_amber, size: 13, color: BrandColors.error),
                        const SizedBox(width: 4),
                        Text(
                          '$formattedStock ${unit.name} (بالسالب)',
                          style: const TextStyle(
                            fontSize: 11,
                            color: BrandColors.error,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (p.isLowStock) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: BrandColors.warningContainer,
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                    ),
                    child: Text(
                      '$formattedStock ${unit.name} (نواقص)',
                      style: const TextStyle(
                        fontSize: 11,
                        color: BrandColors.warning,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: BrandColors.primaryContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                    ),
                    child: Text(
                      'المتاح: $formattedStock ${unit.name}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: BrandColors.brandGreen,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                const Icon(
                  Icons.arrow_forward_ios,
                  size: 13,
                  color: Colors.grey,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
