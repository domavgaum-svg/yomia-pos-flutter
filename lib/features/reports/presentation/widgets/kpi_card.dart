import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/money_text.dart';

class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.title,
    required this.icon,
    this.moneyValue,
    this.stringValue,
    this.accentColor,
    this.backgroundColor,
    this.subtitle,
    this.onTap,
  }) : assert(moneyValue != null || stringValue != null,
            'Either moneyValue or stringValue must be provided');

  final String title;
  final IconData icon;
  final Money? moneyValue;
  final String? stringValue;
  final Color? accentColor;
  final Color? backgroundColor;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final effectiveAccent = accentColor ?? BrandColors.brandGreen;
    final effectiveBg = backgroundColor ?? BrandColors.card;

    return Material(
      color: effectiveBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(
          color: BrandColors.outlineVariant,
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(BrandSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(BrandSpacing.xs),
                    decoration: BoxDecoration(
                      color: effectiveAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: effectiveAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: BrandSpacing.sm),
              if (moneyValue != null)
                MoneyText(
                  piasters: moneyValue!.piasters,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: effectiveAccent == BrandColors.brandGreen
                        ? BrandColors.ink
                        : effectiveAccent,
                  ),
                )
              else
                Text(
                  stringValue ?? '',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: effectiveAccent == BrandColors.brandGreen
                        ? BrandColors.ink
                        : effectiveAccent,
                  ),
                ),
              if (subtitle != null) ...[
                const SizedBox(height: BrandSpacing.xs),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    color: BrandColors.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
