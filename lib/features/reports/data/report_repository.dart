import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../domain/models/report_models.dart';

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
