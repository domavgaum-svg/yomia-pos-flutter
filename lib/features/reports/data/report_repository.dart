import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../domain/models/exceptions_report_models.dart';
import '../domain/models/report_models.dart';
import '../domain/models/wholesale_report_models.dart';

class ReportRepository {
  const ReportRepository({
    required this.db,
  });

  final AppDatabase db;

  /// Computes all KPI dashboard metrics for the given [period].
  Future<DashboardMetrics> computeDashboardMetrics(BusinessPeriod period) async {
    final startEpoch = period.startEpoch;
    final endEpoch = period.endEpoch;

    // 1. Invoices (sales & returns, excluding voided)
    final invoiceRows = await (db.select(db.invoices)
          ..where(
            (tbl) =>
                tbl.status.isNotValue('voided') &
                tbl.createdAt.isBiggerOrEqualValue(startEpoch) &
                tbl.createdAt.isSmallerThanValue(endEpoch),
          ))
        .get();

    int grossSalesPiasters = 0;
    int returnTotalPiasters = 0;
    int salesCount = 0;
    int cashFromSalesPiasters = 0;
    int cashRefundedOnReturnsPiasters = 0;
    int creditSoldPiasters = 0;

    for (final inv in invoiceRows) {
      if (inv.type == 'sale') {
        grossSalesPiasters += inv.total;
        salesCount++;
        cashFromSalesPiasters += inv.paidAmount;
        creditSoldPiasters += inv.creditAmount;
      } else if (inv.type == 'return') {
        returnTotalPiasters += inv.total;
        cashRefundedOnReturnsPiasters += inv.paidAmount;
      }
    }

    final netSalesPiasters = grossSalesPiasters - returnTotalPiasters;
    final averageInvoicePiasters =
        salesCount > 0 ? (grossSalesPiasters / salesCount).round() : 0;
    final cashCollectedOnSalesPiasters =
        cashFromSalesPiasters - cashRefundedOnReturnsPiasters;

    // 2. Cost of Goods Sold (COGS)
    // Join invoice_items with invoices in period
    final itemsQuery = db.select(db.invoiceItems).join([
      innerJoin(
        db.invoices,
        db.invoices.id.equalsExp(db.invoiceItems.invoiceId),
      ),
    ])
      ..where(
        db.invoices.status.isNotValue('voided') &
            db.invoices.createdAt.isBiggerOrEqualValue(startEpoch) &
            db.invoices.createdAt.isSmallerThanValue(endEpoch),
      );

    final itemRows = await itemsQuery.get();

    int salesCogsPiasters = 0;
    int returnCogsPiasters = 0;

    for (final row in itemRows) {
      final item = row.readTable(db.invoiceItems);
      final invoice = row.readTable(db.invoices);

      // (baseQtyMilli * unitCost) / 1000 half-up
      final itemCost = ((item.baseQtyMilli * item.unitCost) + 500) ~/ 1000;
      if (invoice.type == 'sale') {
        salesCogsPiasters += itemCost;
      } else if (invoice.type == 'return') {
        returnCogsPiasters += itemCost;
      }
    }

    final cogsPiasters = salesCogsPiasters - returnCogsPiasters;
    final grossProfitPiasters = netSalesPiasters - cogsPiasters;

    // 3. Cash movements (expenses, withdrawals, deposits)
    final movementRows = await (db.select(db.cashMovements)
          ..where(
            (tbl) =>
                tbl.createdAt.isBiggerOrEqualValue(startEpoch) &
                tbl.createdAt.isSmallerThanValue(endEpoch),
          ))
        .get();

    int expensesPiasters = 0;
    int withdrawalsPiasters = 0;
    int depositsPiasters = 0;

    for (final m in movementRows) {
      switch (m.type) {
        case 'expense':
          expensesPiasters += m.amount;
          break;
        case 'withdrawal':
          withdrawalsPiasters += m.amount;
          break;
        case 'deposit':
          depositsPiasters += m.amount;
          break;
      }
    }

    final estimatedNetProfitPiasters = grossProfitPiasters - expensesPiasters;

    // 4. Customer ledger debt collections
    final ledgerRows = await (db.select(db.customerLedger)
          ..where(
            (tbl) =>
                tbl.type.equals('payment') &
                tbl.createdAt.isBiggerOrEqualValue(startEpoch) &
                tbl.createdAt.isSmallerThanValue(endEpoch),
          ))
        .get();

    int debtCollectedPiasters = 0;
    for (final entry in ledgerRows) {
      debtCollectedPiasters += -entry.amount; // payment amounts are negative in ledger
    }

    // 5. Total customer receivables (outstanding balances)
    final allLedger = await db.select(db.customerLedger).get();
    final customerBalances = <int, int>{};
    for (final entry in allLedger) {
      customerBalances[entry.customerId] =
          (customerBalances[entry.customerId] ?? 0) + entry.amount;
    }
    int totalReceivablesPiasters = 0;
    customerBalances.forEach((_, balance) {
      if (balance > 0) totalReceivablesPiasters += balance;
    });

    // 6. Products stock valuation & low-stock counts
    final activeProducts = await (db.select(db.products)
          ..where((tbl) => tbl.isActive.equals(true)))
        .get();

    final allMovements = await db.select(db.stockMovements).get();
    final stockByProduct = <int, int>{};
    for (final sm in allMovements) {
      stockByProduct[sm.productId] =
          (stockByProduct[sm.productId] ?? 0) + sm.qtyMilli;
    }

    int lowStockCount = 0;
    int negativeStockCount = 0;
    int stockValuationPiasters = 0;

    for (final p in activeProducts) {
      final stockMilli = stockByProduct[p.id] ?? 0;
      if (p.trackStock) {
        if (stockMilli < 0) {
          negativeStockCount++;
        } else if (p.minStockMilli > 0 && stockMilli <= p.minStockMilli) {
          lowStockCount++;
        }

        if (stockMilli > 0 && p.costPrice > 0) {
          stockValuationPiasters +=
              ((stockMilli * p.costPrice) + 500) ~/ 1000;
        }
      }
    }

    return DashboardMetrics(
      period: period,
      grossSales: Money(grossSalesPiasters),
      returnTotal: Money(returnTotalPiasters),
      netSales: Money(netSalesPiasters),
      invoicesCount: salesCount,
      averageInvoice: Money(averageInvoicePiasters),
      cashCollectedOnSales: Money(cashCollectedOnSalesPiasters),
      creditSold: Money(creditSoldPiasters),
      debtCollected: Money(debtCollectedPiasters),
      expenses: Money(expensesPiasters),
      withdrawals: Money(withdrawalsPiasters),
      deposits: Money(depositsPiasters),
      cogs: Money(cogsPiasters),
      grossProfit: Money(grossProfitPiasters),
      estimatedNetProfit: Money(estimatedNetProfitPiasters),
      lowStockCount: lowStockCount,
      negativeStockCount: negativeStockCount,
      totalProductsCount: activeProducts.length,
      stockValuationCost: Money(stockValuationPiasters),
      totalReceivables: Money(totalReceivablesPiasters),
    );
  }

  /// Returns 24 hourly buckets for the given period.
  Future<List<SalesSeriesPoint>> getHourlySalesSeries(
    BusinessPeriod period, {
    int businessDayStartHour = 0,
  }) async {
    final startEpoch = period.startEpoch;
    final endEpoch = period.endEpoch;

    final invoiceRows = await (db.select(db.invoices)
          ..where(
            (tbl) =>
                tbl.status.isNotValue('voided') &
                tbl.createdAt.isBiggerOrEqualValue(startEpoch) &
                tbl.createdAt.isSmallerThanValue(endEpoch),
          ))
        .get();

    final hourlySales = List<int>.filled(24, 0);
    final hourlyCounts = List<int>.filled(24, 0);

    for (final inv in invoiceRows) {
      final localTime = inv.createdAt.toLocal();
      final hour = localTime.hour; // 0..23
      if (inv.type == 'sale') {
        hourlySales[hour] += inv.total;
        hourlyCounts[hour]++;
      } else if (inv.type == 'return') {
        hourlySales[hour] -= inv.total;
      }
    }

    final points = <SalesSeriesPoint>[];
    for (int i = 0; i < 24; i++) {
      final hour24 = (businessDayStartHour + i) % 24;
      final displayHour = hour24 == 0
          ? '12 ص'
          : hour24 < 12
              ? '$hour24 ص'
              : hour24 == 12
                  ? '12 م'
                  : '${hour24 - 12} م';

      points.add(
        SalesSeriesPoint(
          bucketIndex: hour24,
          label: displayHour,
          salesAmount: Money(hourlySales[hour24]),
          invoicesCount: hourlyCounts[hour24],
        ),
      );
    }

    return points;
  }

  /// Returns daily sales buckets for week or month periods.
  Future<List<SalesSeriesPoint>> getDailySalesSeries(BusinessPeriod period) async {
    final startEpoch = period.startEpoch;
    final endEpoch = period.endEpoch;

    final invoiceRows = await (db.select(db.invoices)
          ..where(
            (tbl) =>
                tbl.status.isNotValue('voided') &
                tbl.createdAt.isBiggerOrEqualValue(startEpoch) &
                tbl.createdAt.isSmallerThanValue(endEpoch),
          ))
        .get();

    final salesByDate = <String, int>{};
    final countsByDate = <String, int>{};

    for (final inv in invoiceRows) {
      final d = inv.createdAt.toLocal();
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      if (inv.type == 'sale') {
        salesByDate[key] = (salesByDate[key] ?? 0) + inv.total;
        countsByDate[key] = (countsByDate[key] ?? 0) + 1;
      } else if (inv.type == 'return') {
        salesByDate[key] = (salesByDate[key] ?? 0) - inv.total;
      }
    }

    final points = <SalesSeriesPoint>[];
    var cursor = period.start.toLocal();
    final localEnd = period.end.toLocal();
    int index = 0;

    while (cursor.isBefore(localEnd)) {
      final key = '${cursor.year}-${cursor.month.toString().padLeft(2, '0')}-${cursor.day.toString().padLeft(2, '0')}';
      final label = '${cursor.day}/${cursor.month}';
      points.add(
        SalesSeriesPoint(
          bucketIndex: index++,
          label: label,
          salesAmount: Money(salesByDate[key] ?? 0),
          invoicesCount: countsByDate[key] ?? 0,
        ),
      );
      cursor = cursor.add(const Duration(days: 1));
    }

    return points;
  }

  /// Returns the top [limit] products sold in the period ranked by revenue.
  Future<List<TopProductMetric>> getTopProducts(
    BusinessPeriod period, {
    int limit = 10,
  }) async {
    final startEpoch = period.startEpoch;
    final endEpoch = period.endEpoch;

    final itemsQuery = db.select(db.invoiceItems).join([
      innerJoin(
        db.invoices,
        db.invoices.id.equalsExp(db.invoiceItems.invoiceId),
      ),
    ])
      ..where(
        db.invoices.status.isNotValue('voided') &
            db.invoices.createdAt.isBiggerOrEqualValue(startEpoch) &
            db.invoices.createdAt.isSmallerThanValue(endEpoch),
      );

    final rows = await itemsQuery.get();

    final productAggregates = <int, _ProductAgg>{};

    for (final row in rows) {
      final item = row.readTable(db.invoiceItems);
      final invoice = row.readTable(db.invoices);

      final isSale = invoice.type == 'sale';
      final qtyFactor = isSale ? 1 : -1;

      final agg = productAggregates.putIfAbsent(
        item.productId,
        () => _ProductAgg(
          productId: item.productId,
          productName: item.productName,
          unitName: item.unitName,
        ),
      );

      agg.soldQtyMilli += item.qtyMilli * qtyFactor;
      agg.revenuePiasters += item.lineTotal * qtyFactor;

      final itemCost = ((item.baseQtyMilli * item.unitCost) + 500) ~/ 1000;
      agg.profitPiasters += (item.lineTotal - itemCost) * qtyFactor;
    }

    final list = productAggregates.values.map((agg) {
      return TopProductMetric(
        productId: agg.productId,
        productName: agg.productName,
        unitName: agg.unitName,
        soldQtyMilli: agg.soldQtyMilli,
        revenue: Money(agg.revenuePiasters),
        profit: Money(agg.profitPiasters),
      );
    }).toList();

    // Sort descending by revenue
    list.sort((a, b) => b.revenue.piasters.compareTo(a.revenue.piasters));

    return list.take(limit).toList();
  }

  /// Returns shifts opened in the period with summary performance.
  Future<List<ShiftReportItem>> getShiftsInPeriod(BusinessPeriod period) async {
    final startEpoch = period.startEpoch;
    final endEpoch = period.endEpoch;

    final query = db.select(db.shifts).join([
      innerJoin(
        db.users,
        db.users.id.equalsExp(db.shifts.openedBy),
      ),
    ])
      ..where(
        db.shifts.openedAt.isBiggerOrEqualValue(startEpoch) &
            db.shifts.openedAt.isSmallerThanValue(endEpoch),
      )
      ..orderBy([OrderingTerm.desc(db.shifts.openedAt)]);

    final rows = await query.get();

    final items = <ShiftReportItem>[];
    for (final row in rows) {
      final shift = row.readTable(db.shifts);
      final user = row.readTable(db.users);

      // Compute sales total for this specific shift
      final shiftInvoices = await (db.select(db.invoices)
            ..where(
              (tbl) =>
                  tbl.shiftId.equals(shift.id) &
                  tbl.status.isNotValue('voided') &
                  tbl.type.equals('sale'),
            ))
          .get();

      final salesTotal = shiftInvoices.fold<int>(0, (sum, inv) => sum + inv.total);

      items.add(
        ShiftReportItem(
          shiftId: shift.id,
          openerName: user.name,
          openedAt: shift.openedAt,
          closedAt: shift.closedAt,
          status: shift.status,
          salesTotal: Money(salesTotal),
          expectedCash: Money(shift.expectedCash ?? shift.openingCash),
          countedCash: shift.countedCash != null ? Money(shift.countedCash!) : null,
          difference: shift.difference != null ? Money(shift.difference!) : null,
        ),
      );
    }

    return items;
  }

  /// Returns full Z-Report metrics and breakdown for a single [shiftId].
  Future<ZReportData> getShiftReportData(int shiftId) async {
    // 1. Shift record with opener user
    final shiftQuery = db.select(db.shifts).join([
      innerJoin(
        db.users,
        db.users.id.equalsExp(db.shifts.openedBy),
      ),
    ])..where(db.shifts.id.equals(shiftId));

    final shiftRow = await shiftQuery.getSingleOrNull();
    if (shiftRow == null) {
      throw StateError('Shift #$shiftId not found');
    }

    final shift = shiftRow.readTable(db.shifts);
    final user = shiftRow.readTable(db.users);

    // 2. Invoices in this shift
    final invoices = await (db.select(db.invoices)
          ..where((tbl) => tbl.shiftId.equals(shiftId)))
        .get();

    int salesCount = 0;
    int grossSales = 0;
    int cashCollectedOnSales = 0;
    int creditSold = 0;
    int partialSalesCount = 0;
    int returnsCount = 0;
    int returnTotal = 0;
    int cashRefundedOnReturns = 0;
    int voidsCount = 0;
    int voidsTotal = 0;

    for (final inv in invoices) {
      if (inv.status == 'voided') {
        voidsCount++;
        voidsTotal += inv.total;
        continue;
      }

      if (inv.type == 'sale') {
        salesCount++;
        grossSales += inv.total;
        cashCollectedOnSales += inv.paidAmount;
        creditSold += inv.creditAmount;
        if (inv.paidAmount > 0 && inv.creditAmount > 0) {
          partialSalesCount++;
        }
      } else if (inv.type == 'return') {
        returnsCount++;
        returnTotal += inv.total;
        cashRefundedOnReturns += inv.paidAmount;
      }
    }

    // 3. Cash movements in this shift
    final movements = await (db.select(db.cashMovements)
          ..where((tbl) => tbl.shiftId.equals(shiftId))
          ..orderBy([(tbl) => OrderingTerm.asc(tbl.createdAt)]))
        .get();

    final expenses = <CashMovementItem>[];
    final withdrawals = <CashMovementItem>[];
    final deposits = <CashMovementItem>[];

    for (final m in movements) {
      final item = CashMovementItem(
        amount: Money(m.amount),
        reason: m.reason,
        createdAt: m.createdAt,
      );
      switch (m.type) {
        case 'expense':
          expenses.add(item);
          break;
        case 'withdrawal':
          withdrawals.add(item);
          break;
        case 'deposit':
          deposits.add(item);
          break;
      }
    }

    // 4. Customer debt payments collected during shift
    final ledgerQuery = db.select(db.customerLedger).join([
      leftOuterJoin(
        db.customers,
        db.customers.id.equalsExp(db.customerLedger.customerId),
      ),
    ])
      ..where(
        db.customerLedger.shiftId.equals(shiftId) &
            db.customerLedger.type.equals('payment'),
      )
      ..orderBy([OrderingTerm.asc(db.customerLedger.createdAt)]);

    final ledgerRows = await ledgerQuery.get();
    final debtPayments = <DebtPaymentItem>[];

    for (final row in ledgerRows) {
      final entry = row.readTable(db.customerLedger);
      final customer = row.readTableOrNull(db.customers);
      debtPayments.add(
        DebtPaymentItem(
          amount: Money(-entry.amount),
          customerName: customer?.name,
          createdAt: entry.createdAt,
        ),
      );
    }

    // 5. Top 5 products sold in this shift
    final itemsQuery = db.select(db.invoiceItems).join([
      innerJoin(
        db.invoices,
        db.invoices.id.equalsExp(db.invoiceItems.invoiceId),
      ),
    ])
      ..where(
        db.invoices.shiftId.equals(shiftId) &
            db.invoices.status.isNotValue('voided'),
      );

    final itemRows = await itemsQuery.get();
    final productAggregates = <int, _ProductAgg>{};

    for (final row in itemRows) {
      final item = row.readTable(db.invoiceItems);
      final inv = row.readTable(db.invoices);
      final isSale = inv.type == 'sale';
      final factor = isSale ? 1 : -1;

      final agg = productAggregates.putIfAbsent(
        item.productId,
        () => _ProductAgg(
          productId: item.productId,
          productName: item.productName,
          unitName: item.unitName,
        ),
      );

      agg.soldQtyMilli += item.qtyMilli * factor;
      agg.revenuePiasters += item.lineTotal * factor;
      final itemCost = ((item.baseQtyMilli * item.unitCost) + 500) ~/ 1000;
      agg.profitPiasters += (item.lineTotal - itemCost) * factor;
    }

    final topList = productAggregates.values.map((agg) {
      return TopProductMetric(
        productId: agg.productId,
        productName: agg.productName,
        unitName: agg.unitName,
        soldQtyMilli: agg.soldQtyMilli,
        revenue: Money(agg.revenuePiasters),
        profit: Money(agg.profitPiasters),
      );
    }).toList();

    topList.sort((a, b) => b.revenue.piasters.compareTo(a.revenue.piasters));
    final top5 = topList.take(5).toList();

    return ZReportData(
      shiftId: shift.id,
      deviceId: shift.deviceId,
      openerName: user.name,
      openedAt: shift.openedAt,
      closedAt: shift.closedAt,
      status: shift.status,
      note: shift.note,
      openingCash: Money(shift.openingCash),
      expectedCash: Money(shift.expectedCash ?? shift.openingCash),
      countedCash: shift.countedCash != null ? Money(shift.countedCash!) : null,
      difference: shift.difference != null ? Money(shift.difference!) : null,
      salesCount: salesCount,
      grossSales: Money(grossSales),
      cashCollectedOnSales: Money(cashCollectedOnSales),
      creditSold: Money(creditSold),
      partialSalesCount: partialSalesCount,
      returnsCount: returnsCount,
      returnTotal: Money(returnTotal),
      cashRefundedOnReturns: Money(cashRefundedOnReturns),
      voidsCount: voidsCount,
      voidsTotal: Money(voidsTotal),
      expenses: expenses,
      withdrawals: withdrawals,
      deposits: deposits,
      debtPayments: debtPayments,
      topProducts: top5,
    );
  }

  /// Returns aggregated data for the Day Report PDF over [period].
  Future<DayReportData> getDayReportData(BusinessPeriod period) async {
    final metrics = await computeDashboardMetrics(period);
    final shifts = await getShiftsInPeriod(period);
    final topProducts = await getTopProducts(period, limit: 10);

    final expenseRows = await (db.select(db.cashMovements)
          ..where(
            (tbl) =>
                tbl.type.equals('expense') &
                tbl.createdAt.isBiggerOrEqualValue(period.startEpoch) &
                tbl.createdAt.isSmallerThanValue(period.endEpoch),
          )
          ..orderBy([(tbl) => OrderingTerm.asc(tbl.createdAt)]))
        .get();

    final expenses = expenseRows.map((m) {
      return CashMovementItem(
        amount: Money(m.amount),
        reason: m.reason,
        createdAt: m.createdAt,
      );
    }).toList();

    return DayReportData(
      period: period,
      metrics: metrics,
      shifts: shifts,
      topProducts: topProducts,
      expenses: expenses,
    );
  }

  /// Retrieves aggregated sales, returns, and credit breakdown by customer for [period].
  Future<List<CustomerSalesReportItem>> getSalesByCustomer(BusinessPeriod period) async {
    final startEpoch = period.startEpoch;
    final endEpoch = period.endEpoch;

    // Select invoices with customers in the period (excluding voided)
    final invoiceRows = await (db.select(db.invoices)
          ..where((tbl) =>
              tbl.status.isNotValue('voided') &
              tbl.customerId.isNotNull() &
              tbl.createdAt.isBiggerOrEqualValue(startEpoch) &
              tbl.createdAt.isSmallerThanValue(endEpoch)))
        .get();

    if (invoiceRows.isEmpty) return const [];

    // Group by customerId
    final Map<int, _CustomerAgg> aggMap = {};
    for (final inv in invoiceRows) {
      final cId = inv.customerId!;
      final agg = aggMap.putIfAbsent(cId, () => _CustomerAgg(customerId: cId));
      if (inv.type == 'sale') {
        agg.invoicesCount++;
        agg.grossSalesPiasters += inv.total;
        agg.cashCollectedPiasters += inv.paidAmount;
        agg.creditSoldPiasters += inv.creditAmount;
      } else if (inv.type == 'return') {
        agg.returnTotalPiasters += inv.total;
        agg.cashCollectedPiasters -= inv.paidAmount;
        agg.creditSoldPiasters -= inv.creditAmount;
      }
    }

    final customerIds = aggMap.keys.toList();
    final customers = await (db.select(db.customers)..where((tbl) => tbl.id.isIn(customerIds))).get();
    final customerMap = {for (final c in customers) c.id: c};

    // Derived balances from customer_ledger
    final balances = await getDerivedCustomerBalances(customerIds);

    final results = <CustomerSalesReportItem>[];
    for (final agg in aggMap.values) {
      final customer = customerMap[agg.customerId];
      if (customer == null) continue;

      final netSales = agg.grossSalesPiasters - agg.returnTotalPiasters;
      results.add(
        CustomerSalesReportItem(
          customerId: agg.customerId,
          customerName: customer.name,
          phone: customer.phone,
          invoicesCount: agg.invoicesCount,
          grossSales: Money(agg.grossSalesPiasters),
          returnTotal: Money(agg.returnTotalPiasters),
          netSales: Money(netSales),
          cashCollected: Money(agg.cashCollectedPiasters),
          creditSold: Money(agg.creditSoldPiasters),
          currentBalance: Money(balances[agg.customerId] ?? 0),
        ),
      );
    }

    // Sort by netSales descending
    results.sort((a, b) => b.netSales.piasters.compareTo(a.netSales.piasters));
    return results;
  }

  /// Calculates derived live balances for a list of customers from customer_ledger.
  Future<Map<int, int>> getDerivedCustomerBalances(List<int> customerIds) async {
    if (customerIds.isEmpty) return {};
    final sumExp = db.customerLedger.amount.sum();
    final query = db.selectOnly(db.customerLedger)
      ..addColumns([db.customerLedger.customerId, sumExp])
      ..where(db.customerLedger.customerId.isIn(customerIds))
      ..groupBy([db.customerLedger.customerId]);

    final rows = await query.get();
    final map = <int, int>{};
    for (final row in rows) {
      final cId = row.read(db.customerLedger.customerId);
      final balance = row.read(sumExp) ?? 0;
      if (cId != null) {
        map[cId] = balance;
      }
    }
    return map;
  }

  /// Retrieves sales, COGS, gross profit, and margin per product for [period].
  Future<List<ProductSalesReportItem>> getSalesByProduct(BusinessPeriod period) async {
    final startEpoch = period.startEpoch;
    final endEpoch = period.endEpoch;

    // Join invoice_items with invoices
    final itemsQuery = db.select(db.invoiceItems).join([
      innerJoin(
        db.invoices,
        db.invoices.id.equalsExp(db.invoiceItems.invoiceId),
      ),
    ])
      ..where(
        db.invoices.status.isNotValue('voided') &
            db.invoices.createdAt.isBiggerOrEqualValue(startEpoch) &
            db.invoices.createdAt.isSmallerThanValue(endEpoch),
      );

    final rows = await itemsQuery.get();
    if (rows.isEmpty) return const [];

    final Map<int, _ProductSalesAgg> aggMap = {};
    for (final row in rows) {
      final item = row.readTable(db.invoiceItems);
      final inv = row.readTable(db.invoices);

      final agg = aggMap.putIfAbsent(
        item.productId,
        () => _ProductSalesAgg(
          productId: item.productId,
          productName: item.productName,
          unitName: item.unitName,
        ),
      );

      // (baseQtyMilli * unitCost + 500) ~/ 1000 half-up
      final itemCost = ((item.baseQtyMilli * item.unitCost) + 500) ~/ 1000;

      if (inv.type == 'sale') {
        agg.soldQtyMilli += item.qtyMilli;
        agg.revenuePiasters += item.lineTotal;
        agg.cogsPiasters += itemCost;
      } else if (inv.type == 'return') {
        agg.soldQtyMilli -= item.qtyMilli;
        agg.revenuePiasters -= item.lineTotal;
        agg.cogsPiasters -= itemCost;
      }
    }

    final productIds = aggMap.keys.toList();
    final productsWithCategories = await (db.select(db.products).join([
      leftOuterJoin(db.categories, db.categories.id.equalsExp(db.products.categoryId)),
    ])..where(db.products.id.isIn(productIds))).get();

    final categoryMap = <int, String>{};
    for (final row in productsWithCategories) {
      final p = row.readTable(db.products);
      final cat = row.readTableOrNull(db.categories);
      categoryMap[p.id] = cat?.name ?? 'عام';
    }

    final results = <ProductSalesReportItem>[];
    for (final agg in aggMap.values) {
      final grossProfit = agg.revenuePiasters - agg.cogsPiasters;
      final marginPct = agg.revenuePiasters > 0
          ? (grossProfit / agg.revenuePiasters) * 100
          : 0.0;

      results.add(
        ProductSalesReportItem(
          productId: agg.productId,
          productName: agg.productName,
          categoryName: categoryMap[agg.productId] ?? 'عام',
          unitName: agg.unitName,
          soldQty: Qty(agg.soldQtyMilli),
          netRevenue: Money(agg.revenuePiasters),
          cogs: Money(agg.cogsPiasters),
          grossProfit: Money(grossProfit),
          profitMarginPercent: marginPct,
        ),
      );
    }

    // Sort by net revenue descending
    results.sort((a, b) => b.netRevenue.piasters.compareTo(a.netRevenue.piasters));
    return results;
  }

  /// Retrieves goods receipts summary grouped by supplier for [period].
  Future<List<SupplierReceiptsReportItem>> getReceiptsSummaryBySupplier(BusinessPeriod period) async {
    final startEpoch = period.startEpoch;
    final endEpoch = period.endEpoch;

    final receiptsQuery = db.select(db.stockReceipts).join([
      innerJoin(db.suppliers, db.suppliers.id.equalsExp(db.stockReceipts.supplierId)),
    ])
      ..where(
        db.stockReceipts.createdAt.isBiggerOrEqualValue(startEpoch) &
            db.stockReceipts.createdAt.isSmallerThanValue(endEpoch),
      );

    final rows = await receiptsQuery.get();
    if (rows.isEmpty) return const [];

    final Map<int, _SupplierReceiptsAgg> aggMap = {};
    for (final row in rows) {
      final receipt = row.readTable(db.stockReceipts);
      final supplier = row.readTable(db.suppliers);

      final agg = aggMap.putIfAbsent(
        supplier.id,
        () => _SupplierReceiptsAgg(
          supplierId: supplier.id,
          supplierName: supplier.name,
          phone: supplier.phone,
        ),
      );

      agg.receiptsCount++;
      agg.totalCostPiasters += receipt.totalCost;
    }

    final results = aggMap.values.map((agg) {
      return SupplierReceiptsReportItem(
        supplierId: agg.supplierId,
        supplierName: agg.supplierName,
        phone: agg.phone,
        receiptsCount: agg.receiptsCount,
        totalCost: Money(agg.totalCostPiasters),
      );
    }).toList();

    results.sort((a, b) => b.totalCost.piasters.compareTo(a.totalCost.piasters));
    return results;
  }

  /// Combines all wholesale reports into a unified summary data object.
  Future<WholesaleReportsData> getWholesaleReportsData(BusinessPeriod period) async {
    final customerSales = await getSalesByCustomer(period);
    final productSales = await getSalesByProduct(period);
    final supplierReceipts = await getReceiptsSummaryBySupplier(period);

    final metrics = await computeDashboardMetrics(period);

    int totalNetSales = 0;
    int totalCogs = 0;
    for (final p in productSales) {
      totalNetSales += p.netRevenue.piasters;
      totalCogs += p.cogs.piasters;
    }

    return WholesaleReportsData(
      period: period,
      customerSales: customerSales,
      productSales: productSales,
      supplierReceipts: supplierReceipts,
      totalNetSales: Money(totalNetSales),
      totalCogs: Money(totalCogs),
      totalGrossProfit: Money(totalNetSales - totalCogs),
      totalStockValuation: metrics.stockValuationCost,
      totalReceivables: metrics.totalReceivables,
    );
  }

  /// Fetches the exceptions report: voided invoices, returns, discounted sales, and shifts with differences.
  Future<ExceptionsReportData> getExceptionsReport({
    DateTime? from,
    DateTime? to,
  }) async {
    final fromEpoch = from?.millisecondsSinceEpoch;
    final toEpoch = to?.millisecondsSinceEpoch;

    // Load users map for cashier & approver names
    final userRows = await db.select(db.users).get();
    final usersMap = {for (final u in userRows) u.id: u.name};

    // Load original invoice numbers map
    final invRows = await db.select(db.invoices).get();
    final invoiceNumbersMap = {for (final inv in invRows) inv.id: inv.number};

    // 1. Voided invoices
    final voidedQuery = db.select(db.invoices)
      ..where((tbl) {
        var expr = tbl.status.equals('voided');
        if (fromEpoch != null) {
          expr = expr & tbl.createdAt.isBiggerOrEqualValue(fromEpoch);
        }
        if (toEpoch != null) {
          expr = expr & tbl.createdAt.isSmallerThanValue(toEpoch);
        }
        return expr;
      })
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]);

    final voidedList = (await voidedQuery.get()).map((inv) {
      return VoidedInvoiceSummary(
        id: inv.id,
        number: inv.number,
        total: Money(inv.total),
        createdAt: inv.createdAt,
        voidedAt: inv.voidedAt ?? inv.createdAt,
        cashierName: usersMap[inv.userId] ?? 'مستخدم #${inv.userId}',
        voidedByName: inv.voidedBy != null
            ? (usersMap[inv.voidedBy!] ?? 'مستخدم #${inv.voidedBy!}')
            : 'مدير',
        voidReason: inv.voidReason,
      );
    }).toList();

    // 2. Returns
    final returnsQuery = db.select(db.invoices)
      ..where((tbl) {
        var expr = tbl.type.equals('return');
        if (fromEpoch != null) {
          expr = expr & tbl.createdAt.isBiggerOrEqualValue(fromEpoch);
        }
        if (toEpoch != null) {
          expr = expr & tbl.createdAt.isSmallerThanValue(toEpoch);
        }
        return expr;
      })
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]);

    final returnedList = (await returnsQuery.get()).map((inv) {
      return ReturnedInvoiceSummary(
        id: inv.id,
        number: inv.number,
        originalNumber: inv.originalInvoiceId != null
            ? invoiceNumbersMap[inv.originalInvoiceId!]
            : null,
        totalRefund: Money(inv.total),
        createdAt: inv.createdAt,
        cashierName: usersMap[inv.userId] ?? 'مستخدم #${inv.userId}',
        note: inv.note,
      );
    }).toList();

    // 3. Discounted invoices (excluding voided)
    final discountedQuery = db.select(db.invoices)
      ..where((tbl) {
        var expr = tbl.discountAmount.isBiggerThanValue(0) & tbl.status.isNotValue('voided');
        if (fromEpoch != null) {
          expr = expr & tbl.createdAt.isBiggerOrEqualValue(fromEpoch);
        }
        if (toEpoch != null) {
          expr = expr & tbl.createdAt.isSmallerThanValue(toEpoch);
        }
        return expr;
      })
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]);

    final discountedList = (await discountedQuery.get()).map((inv) {
      return DiscountedInvoiceSummary(
        id: inv.id,
        number: inv.number,
        subtotal: Money(inv.subtotal),
        discountAmount: Money(inv.discountAmount),
        total: Money(inv.total),
        createdAt: inv.createdAt,
        cashierName: usersMap[inv.userId] ?? 'مستخدم #${inv.userId}',
      );
    }).toList();

    // 4. Shifts with differences (difference != 0 and closed)
    final shiftsQuery = db.select(db.shifts)
      ..where((tbl) {
        var expr = tbl.status.equals('closed') &
            tbl.difference.isNotNull() &
            tbl.difference.isNotValue(0);
        if (fromEpoch != null) {
          expr = expr & tbl.openedAt.isBiggerOrEqualValue(fromEpoch);
        }
        if (toEpoch != null) {
          expr = expr & tbl.openedAt.isSmallerThanValue(toEpoch);
        }
        return expr;
      })
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.openedAt)]);

    final shiftsList = (await shiftsQuery.get()).map((sh) {
      return ShiftDifferenceSummary(
        id: sh.id,
        openedByName: usersMap[sh.openedBy] ?? 'مستخدم #${sh.openedBy}',
        closedByName: sh.closedBy != null ? usersMap[sh.closedBy!] : null,
        openedAt: sh.openedAt,
        closedAt: sh.closedAt,
        expectedCash: Money(sh.expectedCash ?? 0),
        countedCash: Money(sh.countedCash ?? 0),
        difference: Money(sh.difference ?? 0),
      );
    }).toList();

    return ExceptionsReportData(
      voidedInvoices: voidedList,
      returnedInvoices: returnedList,
      discountedInvoices: discountedList,
      shiftsWithDifference: shiftsList,
    );
  }
}

class _CustomerAgg {
  _CustomerAgg({required this.customerId});
  final int customerId;
  int invoicesCount = 0;
  int grossSalesPiasters = 0;
  int returnTotalPiasters = 0;
  int cashCollectedPiasters = 0;
  int creditSoldPiasters = 0;
}

class _ProductSalesAgg {
  _ProductSalesAgg({
    required this.productId,
    required this.productName,
    required this.unitName,
  });
  final int productId;
  final String productName;
  final String unitName;
  int soldQtyMilli = 0;
  int revenuePiasters = 0;
  int cogsPiasters = 0;
}

class _SupplierReceiptsAgg {
  _SupplierReceiptsAgg({
    required this.supplierId,
    required this.supplierName,
    this.phone,
  });
  final int supplierId;
  final String supplierName;
  final String? phone;
  int receiptsCount = 0;
  int totalCostPiasters = 0;
}

class _ProductAgg {
  _ProductAgg({
    required this.productId,
    required this.productName,
    required this.unitName,
  });

  final int productId;
  final String productName;
  final String unitName;
  int soldQtyMilli = 0;
  int revenuePiasters = 0;
  int profitPiasters = 0;
}
