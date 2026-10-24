import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../l10n/app_localizations.dart';

class StockAlertBanner extends StatelessWidget {
  const StockAlertBanner({
    super.key,
    required this.negativeCount,
    required this.lowStockCount,
  });

  final int negativeCount;
  final int lowStockCount;

  @override
  Widget build(BuildContext context) {
    if (negativeCount == 0 && lowStockCount == 0) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final hasNegative = negativeCount > 0;

    final bgColor = hasNegative
        ? BrandColors.error.withValues(alpha: 0.1)
        : BrandColors.warningContainer;
    final borderColor = hasNegative
        ? BrandColors.error.withValues(alpha: 0.3)
        : BrandColors.warning.withValues(alpha: 0.3);
    final iconColor = hasNegative ? BrandColors.error : BrandColors.warning;
    final textColor = hasNegative ? BrandColors.error : BrandColors.onWarningContainer;

    final message = hasNegative
        ? l10n.negativeStockAlert(negativeCount)
        : l10n.lowStockAlert(lowStockCount);

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: BrandSpacing.md,
        vertical: BrandSpacing.xs,
      ),
      padding: const EdgeInsets.all(BrandSpacing.md),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(
          color: borderColor,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            hasNegative ? Icons.warning_amber_rounded : Icons.inventory_2_outlined,
            size: 20,
            color: iconColor,
          ),
          const SizedBox(width: BrandSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              context.go('/products');
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              foregroundColor: iconColor,
              textStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.viewProductsCta),
          ),
        ],
      ),
    );
  }
}
