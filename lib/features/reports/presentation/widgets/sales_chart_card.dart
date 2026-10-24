import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/models/report_models.dart';

class SalesChartCard extends StatelessWidget {
  const SalesChartCard({
    super.key,
    required this.points,
    required this.isHourly,
  });

  final List<SalesSeriesPoint> points;
  final bool isHourly;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    // Calculate maximum sales in EGP for Y-axis scaling
    double maxEgp = 0;
    for (final p in points) {
      final egp = p.salesAmount.piasters / 100.0;
      if (egp > maxEgp) {
        maxEgp = egp;
      }
    }

    final hasData = maxEgp > 0;
    final maxY = hasData ? (maxEgp * 1.2).ceilToDouble() : 100.0;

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
                  color: BrandColors.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: const Icon(
                  Icons.bar_chart,
                  size: 20,
                  color: BrandColors.brandGreen,
                ),
              ),
              const SizedBox(width: BrandSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.salesTrend,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.ink,
                      ),
                    ),
                    Text(
                      isHourly
                          ? l10n.salesHourlySubtitle
                          : l10n.salesDailySubtitle,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        color: BrandColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: BrandSpacing.md),
          if (!hasData)
            Container(
              height: 180,
              alignment: Alignment.center,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.show_chart,
                    size: 40,
                    color: BrandColors.outlineVariant,
                  ),
                  const SizedBox(height: BrandSpacing.xs),
                  Text(
                    l10n.noSalesInPeriod,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      color: BrandColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  minY: 0,
                  barGroups: _buildBarGroups(),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY > 0 ? (maxY / 4) : 25,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: BrandColors.outlineVariant.withValues(alpha: 0.5),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    show: true,
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 42,
                        interval: maxY > 0 ? (maxY / 4) : 25,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox.shrink();
                          return Text(
                            value >= 1000
                                ? '${(value / 1000).toStringAsFixed(1)}k'
                                : value.toInt().toString(),
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 10,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= points.length) {
                            return const SizedBox.shrink();
                          }
                          // If hourly, only show every 4th label to avoid overcrowding
                          if (isHourly && idx % 4 != 0) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              points[idx].label,
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => BrandColors.ink,
                      tooltipBorderRadius: BorderRadius.circular(8),
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final point = points[group.x];
                        final egp = (point.salesAmount.piasters / 100.0)
                            .toStringAsFixed(2);
                        return BarTooltipItem(
                          '${point.label}\n',
                          const TextStyle(
                            fontFamily: 'Cairo',
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          children: [
                            TextSpan(
                              text: '$egp ج.م\n',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                color: BrandColors.brandAmber,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(
                              text: '(${point.invoicesCount} فاتورة)',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                color: Colors.white70,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<BarChartGroupData> _buildBarGroups() {
    return List.generate(points.length, (index) {
      final point = points[index];
      final egp = point.salesAmount.piasters / 100.0;
      final isHigh = egp > 0;

      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: egp,
            color: isHigh ? BrandColors.brandGreen : BrandColors.outlineVariant,
            width: isHourly ? 8 : 16,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ],
      );
    });
  }
}
