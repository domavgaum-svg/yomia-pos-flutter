import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/models/report_models.dart';

class TopProductsCard extends StatelessWidget {
  const TopProductsCard({
    super.key,
    required this.topProducts,
  });

  final List<TopProductMetric> topProducts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: BrandSpacing.md),
      padding: const EdgeInsets.all(BrandSpacing.md),
      decoration: BoxDecoration(
        color: BrandColors.card,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(
          color: BrandColors.outlineVariant,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(BrandSpacing.xs),
                decoration: BoxDecoration(
                  color: BrandColors.secondaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: const Icon(
                  Icons.leaderboard_outlined,
                  size: 20,
                  color: BrandColors.brandAmber,
                ),
              ),
              const SizedBox(width: BrandSpacing.sm),
              Text(
                l10n.topSellingProducts,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: BrandColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: BrandSpacing.md),
          if (topProducts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: BrandSpacing.md),
              child: Center(
                child: Text(
                  l10n.noTopProducts,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    color: BrandColors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: topProducts.length,
              separatorBuilder: (context, index) => const Divider(
                height: 16,
                color: BrandColors.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final item = topProducts[index];
                final rank = index + 1;

                // Format sold quantity cleanly: 2 instead of 2.0 if whole
                final qtyStr = item.soldUnits % 1 == 0
                    ? item.soldUnits.toInt().toString()
                    : item.soldUnits.toStringAsFixed(1);

                return Row(
                  children: [
                    // Rank badge
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: rank <= 3
                            ? BrandColors.brandAmber.withValues(alpha: 0.15)
                            : BrandColors.outlineVariant.withValues(alpha: 0.3),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$rank',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: rank <= 3
                              ? BrandColors.brandAmber
                              : BrandColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: BrandSpacing.sm),
                    // Product name and sold quantity
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.productName,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: BrandColors.ink,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            l10n.soldUnitsCount(qtyStr, item.unitName),
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Revenue
                    MoneyText(
                      piasters: item.revenue.piasters,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.brandGreen,
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
