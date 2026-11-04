import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permission.dart';
import '../../../core/auth/role.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../shifts/data/shift_providers.dart';
import '../data/report_providers.dart';
import '../domain/models/report_models.dart';
import '../domain/services/report_pdf_builder.dart';
import 'widgets/backup_reminder_banner.dart';
import 'widgets/cashier_shift_view.dart';
import 'widgets/kpi_grid.dart';
import 'widgets/period_selector_chips.dart';
import 'widgets/sales_chart_card.dart';
import 'widgets/shifts_summary_card.dart';
import 'widgets/stock_alert_banner.dart';
import 'widgets/top_products_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final currentUser = ref.watch(currentUserProvider);
    final userRole = currentUser != null
        ? UserRole.fromValue(currentUser.role)
        : UserRole.owner;

    final isCashier = userRole == UserRole.cashier;

    // Check if user has permission to see profit/costs
    final flags = ref.watch(settingsRepositoryProvider).getFeatureFlags();
    final canViewCosts = ref.watch(permissionServiceProvider).hasPermission(
          role: userRole,
          permission: Permission.viewCostPricesProfit,
          flags: flags,
        );

    return Scaffold(
      backgroundColor: BrandColors.paper,
      appBar: AppBar(
        title: Text(
          isCashier ? l10n.myShiftTitle : l10n.navDashboard,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        centerTitle: false,
        actions: [
          if (!isCashier) ...[
            IconButton(
              icon: const Icon(Icons.credit_score),
              tooltip: 'المديونيات والأعمار',
              onPressed: () => context.push('/customers/debts'),
            ),
            IconButton(
              icon: const Icon(Icons.analytics_outlined),
              tooltip: 'تقارير الجملة والأرباح',
              onPressed: () => context.push('/reports/wholesale'),
            ),
            IconButton(
              icon: const Icon(Icons.rule_folder_outlined),
              tooltip: 'تقرير الاستثناءات والرقابة',
              onPressed: () => context.push('/reports/exceptions'),
            ),
            IconButton(
              icon: const Icon(Icons.event_available_outlined),
              tooltip: 'نهاية اليوم',
              onPressed: () => context.push('/end-of-day'),
            ),
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              tooltip: 'تقرير الفترة (PDF)',
              onPressed: () => _showDayReportDialog(context, ref),
            ),
          ],
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث البيانات',
            onPressed: () => _refreshAll(ref),
          ),
        ],
      ),
      body: isCashier
          ? RefreshIndicator(
              onRefresh: () async => _refreshAll(ref),
              child: const SingleChildScrollView(
                physics: AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: BrandSpacing.md),
                  child: CashierShiftView(),
                ),
              ),
            )
          : _ManagerDashboardView(
              canViewCosts: canViewCosts,
              onRefresh: () => _refreshAll(ref),
            ),
    );
  }

  void _refreshAll(WidgetRef ref) {
    ref.invalidate(dashboardMetricsProvider);
    ref.invalidate(salesChartSeriesProvider);
    ref.invalidate(hourlySalesSeriesProvider);
    ref.invalidate(topProductsProvider);
    ref.invalidate(shiftsInPeriodProvider);
    ref.invalidate(openShiftStreamProvider);
    ref.invalidate(activeShiftSummaryProvider);
    ref.invalidate(dayReportDataProvider);
  }

  void _showDayReportDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تقرير مبيعات اليوم (PDF)'),
        content: const Text(
          'يمكنك طباعة التقرير الشامل لليوم أو مشاركته بصيغة PDF عبر واتساب:',
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.share, size: 18),
            label: const Text('مشاركة واتساب (A4)'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final dayReport = await ref.read(dayReportDataProvider.future);
              await ref.read(reportPdfServiceProvider).shareDayReport(
                    data: dayReport,
                    layout: ReportPdfLayout.a4,
                  );
            },
          ),
          FilledButton.icon(
            icon: const Icon(Icons.print, size: 18),
            label: const Text('طباعة (A4)'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final dayReport = await ref.read(dayReportDataProvider.future);
              await ref.read(reportPdfServiceProvider).printDayReport(
                    data: dayReport,
                    layout: ReportPdfLayout.a4,
                  );
            },
          ),
        ],
      ),
    );
  }
}

class _ManagerDashboardView extends ConsumerWidget {
  const _ManagerDashboardView({
    required this.canViewCosts,
    required this.onRefresh,
  });

  final bool canViewCosts;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metricsAsync = ref.watch(dashboardMetricsProvider);
    final chartPointsAsync = ref.watch(salesChartSeriesProvider);
    final topProductsAsync = ref.watch(topProductsProvider);
    final shiftsAsync = ref.watch(shiftsInPeriodProvider);
    final isBackupDue = ref.watch(isBackupDueProvider);
    final selectedPeriod = ref.watch(selectedReportPeriodTypeProvider);

    final isHourly = selectedPeriod == ReportPeriodType.today ||
        selectedPeriod == ReportPeriodType.yesterday;

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: BrandSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Period selector chips
            const PeriodSelectorChips(),
            const SizedBox(height: BrandSpacing.xs),

            // End-of-day prompt when today's shifts are closed
            if (selectedPeriod == ReportPeriodType.today)
              shiftsAsync.when(
                data: (shifts) {
                  final allClosed =
                      shifts.isNotEmpty && shifts.every((s) => s.status == 'closed');
                  if (!allClosed) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: BrandSpacing.md,
                      vertical: BrandSpacing.xs,
                    ),
                    padding: const EdgeInsets.all(BrandSpacing.md),
                    decoration: BoxDecoration(
                      color: BrandColors.primaryContainer,
                      borderRadius: BorderRadius.circular(BrandRadii.card),
                      border: Border.all(
                        color: BrandColors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.nightlight_round, color: BrandColors.primary),
                        const SizedBox(width: BrandSpacing.sm),
                        const Expanded(
                          child: Text(
                            'تم إغلاق ورديات اليوم — هل تود مراجعة نهاية اليوم؟',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: BrandColors.primary,
                            ),
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: () => context.push('/end-of-day'),
                          child: const Text('نهاية اليوم'),
                        ),
                      ],
                    ),
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),

            // Backup reminder banner
            if (isBackupDue) ...[
              const BackupReminderBanner(),
              const SizedBox(height: BrandSpacing.xs),
            ],

            // Metrics Async
            metricsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(BrandSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, stack) => Padding(
                padding: const EdgeInsets.all(BrandSpacing.md),
                child: Center(
                  child: Text(
                    'حدث خطأ أثناء تحميل المؤشرات: $err',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      color: BrandColors.error,
                    ),
                  ),
                ),
              ),
              data: (metrics) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stock alerts
                  StockAlertBanner(
                    negativeCount: metrics.negativeStockCount,
                    lowStockCount: metrics.lowStockCount,
                  ),
                  const SizedBox(height: BrandSpacing.xs),

                  // KPI 2-column grid
                  KpiGrid(
                    metrics: metrics,
                    showProfit: canViewCosts,
                  ),
                ],
              ),
            ),

            const SizedBox(height: BrandSpacing.md),

            // Sales Chart
            chartPointsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(BrandSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => const SizedBox.shrink(),
              data: (points) => SalesChartCard(
                points: points,
                isHourly: isHourly,
              ),
            ),

            const SizedBox(height: BrandSpacing.md),

            // Top Products
            topProductsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(BrandSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => const SizedBox.shrink(),
              data: (topProducts) => TopProductsCard(
                topProducts: topProducts,
              ),
            ),

            const SizedBox(height: BrandSpacing.md),

            // Shifts in Period
            shiftsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(BrandSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => const SizedBox.shrink(),
              data: (shifts) => ShiftsSummaryCard(
                shifts: shifts,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
