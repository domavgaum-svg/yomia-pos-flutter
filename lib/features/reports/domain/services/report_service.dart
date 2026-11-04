import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/money/money.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../../core/utils/clock.dart';
import '../../data/report_repository.dart';
import '../models/report_models.dart';
import '../models/wholesale_report_models.dart';
import 'report_period_helper.dart';

class ReportService {
  ReportService({
    required this.reportRepo,
    required this.settingsRepo,
    required this.clock,
    this.permissionService = const PermissionService(),
  });

  final ReportRepository reportRepo;
  final SettingsRepository settingsRepo;
  final Clock clock;
  final PermissionService permissionService;

  int get _businessDayStartHour => settingsRepo.getInt(
        SettingsKeys.businessDayStartHour,
        defaultValue: 0,
      );

  ReportPeriodHelper get periodHelper => ReportPeriodHelper(
        businessDayStartHour: _businessDayStartHour,
      );

  BusinessPeriod resolvePeriod(
    ReportPeriodType type, {
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    return periodHelper.resolvePeriod(
      type,
      now: clock.now(),
      customStart: customStart,
      customEnd: customEnd,
    );
  }

  /// Calculates dashboard metrics for [periodType] with permission awareness.
  ///
  /// If the requesting [userRole] does not have permission to view profit/costs,
  /// the sensitive fields (cogs, profit, stock valuation) are redacted to 0.
  Future<DashboardMetrics> getDashboardMetrics({
    ReportPeriodType periodType = ReportPeriodType.today,
    DateTime? customStart,
    DateTime? customEnd,
    UserRole userRole = UserRole.owner,
  }) async {
    final period = resolvePeriod(
      periodType,
      customStart: customStart,
      customEnd: customEnd,
    );

    final rawMetrics = await reportRepo.computeDashboardMetrics(period);

    final flags = settingsRepo.getFeatureFlags();

    final canViewCosts = permissionService.hasPermission(
      role: userRole,
      permission: Permission.viewCostPricesProfit,
      flags: flags,
    );

    if (!canViewCosts) {
      // Redact cost/profit information for unauthorized roles
      return DashboardMetrics(
        period: rawMetrics.period,
        grossSales: rawMetrics.grossSales,
        returnTotal: rawMetrics.returnTotal,
        netSales: rawMetrics.netSales,
        invoicesCount: rawMetrics.invoicesCount,
        averageInvoice: rawMetrics.averageInvoice,
        cashCollectedOnSales: rawMetrics.cashCollectedOnSales,
        creditSold: rawMetrics.creditSold,
        debtCollected: rawMetrics.debtCollected,
        expenses: rawMetrics.expenses,
        withdrawals: rawMetrics.withdrawals,
        deposits: rawMetrics.deposits,
        cogs: const Money.zero(),
        grossProfit: const Money.zero(),
        estimatedNetProfit: const Money.zero(),
        lowStockCount: rawMetrics.lowStockCount,
        negativeStockCount: rawMetrics.negativeStockCount,
        totalProductsCount: rawMetrics.totalProductsCount,
        stockValuationCost: const Money.zero(),
        totalReceivables: rawMetrics.totalReceivables,
      );
    }

    return rawMetrics;
  }

  /// Retrieves 24 hourly sales points for charts.
  Future<List<SalesSeriesPoint>> getHourlySalesSeries({
    ReportPeriodType periodType = ReportPeriodType.today,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final period = resolvePeriod(
      periodType,
      customStart: customStart,
      customEnd: customEnd,
    );
    return reportRepo.getHourlySalesSeries(
      period,
      businessDayStartHour: _businessDayStartHour,
    );
  }

  /// Retrieves daily sales points for charts across week/month.
  Future<List<SalesSeriesPoint>> getDailySalesSeries({
    ReportPeriodType periodType = ReportPeriodType.thisWeek,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final period = resolvePeriod(
      periodType,
      customStart: customStart,
      customEnd: customEnd,
    );
    return reportRepo.getDailySalesSeries(period);
  }

  /// Retrieves top products by revenue.
  Future<List<TopProductMetric>> getTopProducts({
    ReportPeriodType periodType = ReportPeriodType.today,
    int limit = 10,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final period = resolvePeriod(
      periodType,
      customStart: customStart,
      customEnd: customEnd,
    );
    return reportRepo.getTopProducts(period, limit: limit);
  }

  /// Retrieves shifts in the period.
  Future<List<ShiftReportItem>> getShiftsInPeriod({
    ReportPeriodType periodType = ReportPeriodType.today,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final period = resolvePeriod(
      periodType,
      customStart: customStart,
      customEnd: customEnd,
    );
    return reportRepo.getShiftsInPeriod(period);
  }

  /// Retrieves full Z-Report details for [shiftId].
  Future<ZReportData> getShiftReportData(int shiftId) {
    return reportRepo.getShiftReportData(shiftId);
  }

  /// Retrieves aggregated data for Day Report PDF over [periodType].
  Future<DayReportData> getDayReportData({
    ReportPeriodType periodType = ReportPeriodType.today,
    DateTime? customStart,
    DateTime? customEnd,
    UserRole userRole = UserRole.owner,
  }) async {
    final period = resolvePeriod(
      periodType,
      customStart: customStart,
      customEnd: customEnd,
    );

    final rawDayReport = await reportRepo.getDayReportData(period);
    final metrics = await getDashboardMetrics(
      periodType: periodType,
      customStart: customStart,
      customEnd: customEnd,
      userRole: userRole,
    );

    final flags = settingsRepo.getFeatureFlags();
    final canViewCosts = permissionService.hasPermission(
      role: userRole,
      permission: Permission.viewCostPricesProfit,
      flags: flags,
    );

    final sanitizedTopProducts = canViewCosts
        ? rawDayReport.topProducts
        : rawDayReport.topProducts
            .map((p) => TopProductMetric(
                  productId: p.productId,
                  productName: p.productName,
                  unitName: p.unitName,
                  soldQtyMilli: p.soldQtyMilli,
                  revenue: p.revenue,
                  profit: null,
                ))
            .toList();

    return DayReportData(
      period: period,
      metrics: metrics,
      shifts: rawDayReport.shifts,
      topProducts: sanitizedTopProducts,
      expenses: rawDayReport.expenses,
    );
  }

  /// Retrieves full wholesale reports data for [period] with role-based redactions.
  Future<WholesaleReportsData> getWholesaleReportsData({
    required BusinessPeriod period,
    UserRole userRole = UserRole.owner,
  }) async {
    final rawData = await reportRepo.getWholesaleReportsData(period);

    final flags = settingsRepo.getFeatureFlags();
    final canViewCosts = permissionService.hasPermission(
      role: userRole,
      permission: Permission.viewCostPricesProfit,
      flags: flags,
    );

    if (canViewCosts) {
      return rawData;
    }

    // Redact COGS, profit, and stock valuation if role lacks permission
    final sanitizedProductSales = rawData.productSales.map((p) {
      return ProductSalesReportItem(
        productId: p.productId,
        productName: p.productName,
        categoryName: p.categoryName,
        unitName: p.unitName,
        soldQty: p.soldQty,
        netRevenue: p.netRevenue,
        cogs: const Money(0),
        grossProfit: const Money(0),
        profitMarginPercent: 0.0,
      );
    }).toList();

    return WholesaleReportsData(
      period: period,
      customerSales: rawData.customerSales,
      productSales: sanitizedProductSales,
      supplierReceipts: rawData.supplierReceipts,
      totalNetSales: rawData.totalNetSales,
      totalCogs: const Money(0),
      totalGrossProfit: const Money(0),
      totalStockValuation: const Money(0),
      totalReceivables: rawData.totalReceivables,
    );
  }
}
