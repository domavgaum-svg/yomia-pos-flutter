import 'package:meta/meta.dart';

import '../../../../core/money/money.dart';

enum ReportPeriodType {
  today,
  yesterday,
  thisWeek,
  thisMonth,
  custom,
}

@immutable
class BusinessPeriod {
  const BusinessPeriod({
    required this.start,
    required this.end,
    required this.type,
    this.label,
  });

  final DateTime start;
  final DateTime end;
  final ReportPeriodType type;
  final String? label;

  int get startEpoch => start.millisecondsSinceEpoch;
  int get endEpoch => end.millisecondsSinceEpoch;
}

@immutable
class DashboardMetrics {
  const DashboardMetrics({
    required this.period,
    required this.grossSales,
    required this.returnTotal,
    required this.netSales,
    required this.invoicesCount,
    required this.averageInvoice,
    required this.cashCollectedOnSales,
    required this.creditSold,
    required this.debtCollected,
    required this.expenses,
    required this.withdrawals,
    required this.deposits,
    required this.cogs,
    required this.grossProfit,
    required this.estimatedNetProfit,
    required this.lowStockCount,
    required this.negativeStockCount,
    required this.totalProductsCount,
    required this.stockValuationCost,
    required this.totalReceivables,
  });

  factory DashboardMetrics.empty(BusinessPeriod period) {
    return DashboardMetrics(
      period: period,
      grossSales: const Money(0),
      returnTotal: const Money(0),
      netSales: const Money(0),
      invoicesCount: 0,
      averageInvoice: const Money(0),
      cashCollectedOnSales: const Money(0),
      creditSold: const Money(0),
      debtCollected: const Money(0),
      expenses: const Money(0),
      withdrawals: const Money(0),
      deposits: const Money(0),
      cogs: const Money(0),
      grossProfit: const Money(0),
      estimatedNetProfit: const Money(0),
      lowStockCount: 0,
      negativeStockCount: 0,
      totalProductsCount: 0,
      stockValuationCost: const Money(0),
      totalReceivables: const Money(0),
    );
  }

  final BusinessPeriod period;

  /// Gross sales sum of all completed sales
  final Money grossSales;

  /// Total refunded on completed returns
  final Money returnTotal;

  /// Net sales = grossSales − returnTotal
  final Money netSales;

  /// Number of completed sales invoices
  final int invoicesCount;

  /// Average invoice = grossSales / invoicesCount (0 if count is 0)
  final Money averageInvoice;

  /// Cash collected on sales = cash from sales − cash refunded on returns
  final Money cashCollectedOnSales;

  /// Credit sales amount
  final Money creditSold;

  /// Customer debt repayments collected
  final Money debtCollected;

  /// Operating expenses from cash_movements
  final Money expenses;

  /// Cash withdrawals from drawer
  final Money withdrawals;

  /// Cash deposits into drawer
  final Money deposits;

  /// Cost of goods sold: Σ(item.baseQty * item.cost) - return costs
  final Money cogs;

  /// Gross profit = netSales − cogs
  final Money grossProfit;

  /// Estimated net profit = grossProfit − expenses
  final Money estimatedNetProfit;

  /// Products with active stock alert
  final int lowStockCount;

  /// Products with negative stock
  final int negativeStockCount;

  /// Total tracked active products in catalog
  final int totalProductsCount;

  /// Current total stock valuation at cost
  final Money stockValuationCost;

  /// Total unpaid customer balances
  final Money totalReceivables;
}

@immutable
class SalesSeriesPoint {
  const SalesSeriesPoint({
    required this.bucketIndex,
    required this.label,
    required this.salesAmount,
    required this.invoicesCount,
  });

  final int bucketIndex;
  final String label;
  final Money salesAmount;
  final int invoicesCount;
}

@immutable
class TopProductMetric {
  const TopProductMetric({
    required this.productId,
    required this.productName,
    required this.unitName,
    required this.soldQtyMilli,
    required this.revenue,
    this.profit,
  });

  final int productId;
  final String productName;
  final String unitName;
  final int soldQtyMilli;
  final Money revenue;
  final Money? profit;

  double get soldUnits => soldQtyMilli / 1000.0;
}

@immutable
class ShiftReportItem {
  const ShiftReportItem({
    required this.shiftId,
    required this.openerName,
    required this.openedAt,
    this.closedAt,
    required this.status,
    required this.salesTotal,
    required this.expectedCash,
    this.countedCash,
    this.difference,
  });

  final int shiftId;
  final String openerName;
  final DateTime openedAt;
  final DateTime? closedAt;
  final String status;
  final Money salesTotal;
  final Money expectedCash;
  final Money? countedCash;
  final Money? difference;
}

@immutable
class CashMovementItem {
  const CashMovementItem({
    required this.amount,
    required this.reason,
    required this.createdAt,
  });

  final Money amount;
  final String reason;
  final DateTime createdAt;
}

@immutable
class DebtPaymentItem {
  const DebtPaymentItem({
    required this.amount,
    this.customerName,
    required this.createdAt,
  });

  final Money amount;
  final String? customerName;
  final DateTime createdAt;
}

@immutable
class ZReportData {
  const ZReportData({
    required this.shiftId,
    required this.deviceId,
    required this.openerName,
    required this.openedAt,
    this.closedAt,
    required this.status,
    this.note,
    required this.openingCash,
    required this.expectedCash,
    this.countedCash,
    this.difference,
    required this.salesCount,
    required this.grossSales,
    required this.cashCollectedOnSales,
    required this.creditSold,
    required this.partialSalesCount,
    required this.returnsCount,
    required this.returnTotal,
    required this.cashRefundedOnReturns,
    required this.voidsCount,
    required this.voidsTotal,
    required this.expenses,
    required this.withdrawals,
    required this.deposits,
    required this.debtPayments,
    required this.topProducts,
  });

  final int shiftId;
  final String deviceId;
  final String openerName;
  final DateTime openedAt;
  final DateTime? closedAt;
  final String status;
  final String? note;
  final Money openingCash;
  final Money expectedCash;
  final Money? countedCash;
  final Money? difference;

  // Invoices summary
  final int salesCount;
  final Money grossSales;
  final Money cashCollectedOnSales;
  final Money creditSold;
  final int partialSalesCount;
  final int returnsCount;
  final Money returnTotal;
  final Money cashRefundedOnReturns;
  final int voidsCount;
  final Money voidsTotal;

  // Movements breakdown
  final List<CashMovementItem> expenses;
  final List<CashMovementItem> withdrawals;
  final List<CashMovementItem> deposits;
  final List<DebtPaymentItem> debtPayments;

  // Top products in shift
  final List<TopProductMetric> topProducts;

  Money get totalExpenses =>
      Money(expenses.fold(0, (sum, item) => sum + item.amount.piasters));
  Money get totalWithdrawals =>
      Money(withdrawals.fold(0, (sum, item) => sum + item.amount.piasters));
  Money get totalDeposits =>
      Money(deposits.fold(0, (sum, item) => sum + item.amount.piasters));
  Money get totalDebtCollected =>
      Money(debtPayments.fold(0, (sum, item) => sum + item.amount.piasters));
  Money get netSales => Money(grossSales.piasters - returnTotal.piasters);
}

@immutable
class DayReportData {
  const DayReportData({
    required this.period,
    required this.metrics,
    required this.shifts,
    required this.topProducts,
    required this.expenses,
  });

  final BusinessPeriod period;
  final DashboardMetrics metrics;
  final List<ShiftReportItem> shifts;
  final List<TopProductMetric> topProducts;
  final List<CashMovementItem> expenses;
}
