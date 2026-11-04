import 'package:meta/meta.dart';

import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import 'report_models.dart';

@immutable
class CustomerSalesReportItem {
  const CustomerSalesReportItem({
    required this.customerId,
    required this.customerName,
    this.phone,
    required this.invoicesCount,
    required this.grossSales,
    required this.returnTotal,
    required this.netSales,
    required this.cashCollected,
    required this.creditSold,
    required this.currentBalance,
  });

  final int customerId;
  final String customerName;
  final String? phone;
  final int invoicesCount;
  final Money grossSales;
  final Money returnTotal;
  final Money netSales;
  final Money cashCollected;
  final Money creditSold;
  final Money currentBalance;
}

@immutable
class ProductSalesReportItem {
  const ProductSalesReportItem({
    required this.productId,
    required this.productName,
    required this.categoryName,
    required this.unitName,
    required this.soldQty,
    required this.netRevenue,
    required this.cogs,
    required this.grossProfit,
    required this.profitMarginPercent,
  });

  final int productId;
  final String productName;
  final String categoryName;
  final String unitName;
  final Qty soldQty;
  final Money netRevenue;
  final Money cogs;
  final Money grossProfit;
  final double profitMarginPercent;
}

@immutable
class SupplierReceiptsReportItem {
  const SupplierReceiptsReportItem({
    required this.supplierId,
    required this.supplierName,
    this.phone,
    required this.receiptsCount,
    required this.totalCost,
  });

  final int supplierId;
  final String supplierName;
  final String? phone;
  final int receiptsCount;
  final Money totalCost;
}

@immutable
class WholesaleReportsData {
  const WholesaleReportsData({
    required this.period,
    required this.customerSales,
    required this.productSales,
    required this.supplierReceipts,
    required this.totalNetSales,
    required this.totalCogs,
    required this.totalGrossProfit,
    required this.totalStockValuation,
    required this.totalReceivables,
  });

  final BusinessPeriod period;
  final List<CustomerSalesReportItem> customerSales;
  final List<ProductSalesReportItem> productSales;
  final List<SupplierReceiptsReportItem> supplierReceipts;
  final Money totalNetSales;
  final Money totalCogs;
  final Money totalGrossProfit;
  final Money totalStockValuation;
  final Money totalReceivables;

  double get overallMarginPercent {
    if (totalNetSales.piasters <= 0) return 0.0;
    return (totalGrossProfit.piasters / totalNetSales.piasters) * 100;
  }
}
