import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/models/report_models.dart';
import 'kpi_card.dart';

class KpiGrid extends StatelessWidget {
  const KpiGrid({
    super.key,
    required this.metrics,
    this.showProfit = true,
  });

  final DashboardMetrics metrics;
  final bool showProfit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final cards = <Widget>[
      // Net Sales (highlighted primary)
      KpiCard(
        title: l10n.netSales,
        icon: Icons.point_of_sale,
        moneyValue: metrics.netSales,
        accentColor: BrandColors.brandGreen,
        backgroundColor: BrandColors.primaryContainer.withValues(alpha: 0.25),
      ),
      // Invoices count
      KpiCard(
        title: l10n.invoicesCount,
        icon: Icons.receipt_long,
        stringValue: metrics.invoicesCount.toString(),
        accentColor: BrandColors.info,
      ),
      // Average invoice
      KpiCard(
        title: l10n.averageInvoice,
        icon: Icons.analytics_outlined,
        moneyValue: metrics.averageInvoice,
        accentColor: BrandColors.brandGreen,
      ),
      // Estimated Profit (if permitted)
      if (showProfit)
        KpiCard(
          title: l10n.approximateProfit,
          icon: Icons.trending_up,
          moneyValue: metrics.estimatedNetProfit,
          accentColor: metrics.estimatedNetProfit.piasters >= 0
              ? BrandColors.success
              : BrandColors.error,
        ),
      // Cash collected on sales
      KpiCard(
        title: l10n.cashSales,
        icon: Icons.payments_outlined,
        moneyValue: metrics.cashCollectedOnSales,
        accentColor: BrandColors.brandGreen,
      ),
      // Credit sold
      KpiCard(
        title: l10n.creditSales,
        icon: Icons.credit_score,
        moneyValue: metrics.creditSold,
        accentColor: BrandColors.brandAmber,
      ),
      // Debt collected
      KpiCard(
        title: l10n.debtCollected,
        icon: Icons.price_check,
        moneyValue: metrics.debtCollected,
        accentColor: BrandColors.info,
      ),
      // Expenses
      KpiCard(
        title: l10n.expenses,
        icon: Icons.account_balance_wallet_outlined,
        moneyValue: metrics.expenses,
        accentColor: BrandColors.warning,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: BrandSpacing.md),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: BrandSpacing.sm,
        crossAxisSpacing: BrandSpacing.sm,
        childAspectRatio: 1.55,
        children: cards,
      ),
    );
  }
}
