import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/db/converters/utc_epoch_converter.dart';
import '../../../../core/money/money.dart';
import '../../../../core/utils/clock.dart';
import '../domain/models/debts_overview_models.dart';
import '../domain/models/ledger_models.dart';

class LedgerRepository {
  LedgerRepository({
    required this.db,
    this.clock = const SystemClock(),
  });

  final AppDatabase db;
  final Clock clock;

  AppDatabase get _db => db;
  Clock get _clock => clock;

  /// Retrieves derived customer balance (positive = owes us, negative = has credit).
  Future<Money> getBalance(int customerId, {DatabaseConnectionUser? executor}) async {
    final client = executor ?? _db;
    final query = client.customSelect(
      'SELECT COALESCE(SUM(amount), 0) AS balance FROM customer_ledger WHERE customer_id = ?',
      variables: [Variable.withInt(customerId)],
      readsFrom: {_db.customerLedger},
    );

    final row = await query.getSingle();
    final piasters = row.read<int>('balance');
    return Money(piasters);
  }

  /// Retrieves all customer balances as a map of customerId -> Money.
  Future<Map<int, Money>> getAllBalances() async {
    final rows = await _db.customSelect(
      'SELECT customer_id, SUM(amount) AS balance FROM customer_ledger GROUP BY customer_id',
      readsFrom: {_db.customerLedger},
    ).get();

    final result = <int, Money>{};
    for (final row in rows) {
      final customerId = row.read<int>('customer_id');
      final piasters = row.read<int>('balance');
      result[customerId] = Money(piasters);
    }
    return result;
  }

  /// Inserts a customer ledger entry. Supports running inside an external transaction via [executor].
  Future<int> insertEntry({
    required int customerId,
    required String type,
    required int amount,
    int? invoiceId,
    int? shiftId,
    String? paymentMethod,
    String? note,
    required int userId,
    DateTime? createdAt,
    DatabaseConnectionUser? executor,
  }) async {
    final client = executor ?? _db;
    final timestamp = createdAt ?? _clock.now();

    return client.into(_db.customerLedger).insert(
          CustomerLedgerCompanion.insert(
            customerId: customerId,
            type: type,
            amount: amount,
            invoiceId: Value(invoiceId),
            shiftId: Value(shiftId),
            paymentMethod: Value(paymentMethod),
            note: Value(note?.trim()),
            userId: userId,
            createdAt: timestamp,
          ),
        );
  }

  /// Builds a full chronological statement with running balance over an optional date range.
  Future<CustomerStatement> getStatement({
    required int customerId,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final customer = await (_db.select(_db.customers)
          ..where((c) => c.id.equals(customerId)))
        .getSingleOrNull();

    final customerName = customer?.name ?? 'عميل #$customerId';

    // 1. Calculate opening balance for date range
    var openingBalancePiasters = 0;
    if (fromDate != null) {
      final row = await _db.customSelect(
        'SELECT COALESCE(SUM(amount), 0) AS opening_balance FROM customer_ledger WHERE customer_id = ? AND created_at < ?',
        variables: [
          Variable.withInt(customerId),
          Variable.withInt(const UtcEpochConverter().toSql(fromDate)),
        ],
        readsFrom: {_db.customerLedger},
      ).getSingle();
      openingBalancePiasters = row.read<int>('opening_balance');
    }

    // 2. Fetch ledger entries in range
    final whereClauses = <String>['l.customer_id = ?'];
    final variables = <Variable>[Variable.withInt(customerId)];
    if (fromDate != null) {
      whereClauses.add('l.created_at >= ?');
      variables.add(Variable.withInt(const UtcEpochConverter().toSql(fromDate)));
    }
    if (toDate != null) {
      whereClauses.add('l.created_at <= ?');
      variables.add(Variable.withInt(const UtcEpochConverter().toSql(toDate)));
    }

    final query = '''
      SELECT l.*, i.number AS invoice_number, u.name AS user_name
      FROM customer_ledger l
      LEFT JOIN invoices i ON l.invoice_id = i.id
      LEFT JOIN users u ON l.user_id = u.id
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY l.created_at ASC, l.id ASC
    ''';

    final rows = await _db.customSelect(
      query,
      variables: variables,
      readsFrom: {_db.customerLedger, _db.invoices, _db.users},
    ).get();

    // 3. Compute running balance and totals
    var currentRunningPiasters = openingBalancePiasters;
    var totalDebitsPiasters = 0;
    var totalCreditsPiasters = 0;
    final lines = <StatementLine>[];

    for (final row in rows) {
      final id = row.read<int>('id');
      final type = row.read<String>('type');
      final amountPiasters = row.read<int>('amount');
      final invoiceId = row.readNullable<int>('invoice_id');
      final invoiceNumber = row.readNullable<String>('invoice_number');
      final shiftId = row.readNullable<int>('shift_id');
      final paymentMethod = row.readNullable<String>('payment_method');
      final note = row.readNullable<String>('note');
      final userId = row.readNullable<int>('user_id');
      final userName = row.readNullable<String>('user_name');
      final createdAtRaw = row.read<int>('created_at');
      final createdAt = const UtcEpochConverter().fromSql(createdAtRaw);

      currentRunningPiasters += amountPiasters;

      if (amountPiasters > 0) {
        totalDebitsPiasters += amountPiasters;
      } else {
        totalCreditsPiasters += (-amountPiasters);
      }

      lines.add(
        StatementLine(
          id: id,
          type: type,
          amount: Money(amountPiasters),
          runningBalance: Money(currentRunningPiasters),
          invoiceId: invoiceId,
          invoiceNumber: invoiceNumber,
          shiftId: shiftId,
          paymentMethod: paymentMethod,
          note: note,
          userId: userId,
          userName: userName,
          createdAt: createdAt,
        ),
      );
    }

    return CustomerStatement(
      customerId: customerId,
      customerName: customerName,
      phone: customer?.phone,
      address: customer?.address,
      fromDate: fromDate,
      toDate: toDate,
      openingBalance: Money(openingBalancePiasters),
      closingBalance: Money(currentRunningPiasters),
      totalDebits: Money(totalDebitsPiasters),
      totalCredits: Money(totalCreditsPiasters),
      lines: lines,
    );
  }

  /// Calculates display-only FIFO aging of customer debts per docs/03 §9 & docs/07 §7.2.
  Future<CustomerAging> getAging(int customerId, {DateTime? asOfDate}) async {
    final asOf = asOfDate ?? _clock.now();

    final customer = await (_db.select(_db.customers)
          ..where((c) => c.id.equals(customerId)))
        .getSingleOrNull();

    final customerName = customer?.name ?? 'عميل #$customerId';

    // Fetch all ledger rows chronologically
    final rows = await (_db.select(_db.customerLedger)
          ..where((l) => l.customerId.equals(customerId))
          ..orderBy([
            (l) => OrderingTerm(expression: l.createdAt, mode: OrderingMode.asc),
            (l) => OrderingTerm(expression: l.id, mode: OrderingMode.asc),
          ]))
        .get();

    // 1. Separate positive debits and negative credits
    final debits = <_DebitItem>[];
    var totalCreditPiasters = 0;
    var totalBalancePiasters = 0;

    for (final row in rows) {
      totalBalancePiasters += row.amount;
      if (row.amount > 0) {
        debits.add(_DebitItem(date: row.createdAt, amount: row.amount));
      } else {
        totalCreditPiasters += (-row.amount);
      }
    }

    // 2. FIFO Allocation: Apply credits to oldest debits first
    var remainingCredit = totalCreditPiasters;
    for (final debit in debits) {
      if (remainingCredit <= 0) break;

      if (remainingCredit >= debit.remainingAmount) {
        remainingCredit -= debit.remainingAmount;
        debit.remainingAmount = 0;
      } else {
        debit.remainingAmount -= remainingCredit;
        remainingCredit = 0;
      }
    }

    // 3. Bucket the remaining unpaid amounts by age in days
    var bucket0to30 = 0;
    var bucket31to60 = 0;
    var bucket61to90 = 0;
    var bucket90Plus = 0;

    for (final debit in debits) {
      if (debit.remainingAmount <= 0) continue;

      final ageDays = asOf.difference(debit.date).inDays;
      if (ageDays <= 30) {
        bucket0to30 += debit.remainingAmount;
      } else if (ageDays <= 60) {
        bucket31to60 += debit.remainingAmount;
      } else if (ageDays <= 90) {
        bucket61to90 += debit.remainingAmount;
      } else {
        bucket90Plus += debit.remainingAmount;
      }
    }

    return CustomerAging(
      customerId: customerId,
      customerName: customerName,
      currentBalance: Money(totalBalancePiasters),
      bucket0to30: Money(bucket0to30),
      bucket31to60: Money(bucket31to60),
      bucket61to90: Money(bucket61to90),
      bucket90Plus: Money(bucket90Plus),
      unallocatedCredit: Money(remainingCredit),
      asOfDate: asOf,
    );
  }

  /// Computes the complete receivables & aging overview across all customers per docs/03 §9 & docs/07 §7.6.
  Future<DebtsOverviewData> getDebtsOverview({DateTime? asOfDate}) async {
    final asOf = asOfDate ?? _clock.now();

    final query = '''
      SELECT
        c.*,
        COALESCE(SUM(l.amount), 0) AS balance
      FROM customers c
      LEFT JOIN customer_ledger l ON c.id = l.customer_id
      WHERE c.is_active = 1
      GROUP BY c.id
    ''';

    final rows = await _db.customSelect(
      query,
      readsFrom: {_db.customers, _db.customerLedger},
    ).get();

    var totalReceivablesPiasters = 0;
    var totalStoreCreditsPiasters = 0;
    var debtorCount = 0;
    var overLimitCount = 0;

    var aggregateBucket0to30 = 0;
    var aggregateBucket31to60 = 0;
    var aggregateBucket61to90 = 0;
    var aggregateBucket90Plus = 0;

    final debtors = <CustomerDebtItem>[];

    for (final row in rows) {
      final customer = _db.customers.map(row.data);
      final balancePiasters = row.read<int>('balance');
      final balance = Money(balancePiasters);

      if (balance.isNegative) {
        totalStoreCreditsPiasters += (-balancePiasters);
      } else if (balance.isPositive) {
        totalReceivablesPiasters += balancePiasters;
        debtorCount++;

        final limit = customer.creditLimit != null ? Money(customer.creditLimit!) : null;
        if (limit != null && balance > limit) {
          overLimitCount++;
        }

        final aging = await getAging(customer.id, asOfDate: asOf);

        aggregateBucket0to30 += aging.bucket0to30.piasters;
        aggregateBucket31to60 += aging.bucket31to60.piasters;
        aggregateBucket61to90 += aging.bucket61to90.piasters;
        aggregateBucket90Plus += aging.bucket90Plus.piasters;

        debtors.add(
          CustomerDebtItem(
            customer: customer,
            balance: balance,
            creditLimit: limit,
            aging: aging,
          ),
        );
      }
    }

    // Sort debtors: highest debt first
    debtors.sort((a, b) => b.balance.compareTo(a.balance));

    return DebtsOverviewData(
      totalReceivables: Money(totalReceivablesPiasters),
      totalStoreCredits: Money(totalStoreCreditsPiasters),
      debtorCount: debtorCount,
      overLimitCount: overLimitCount,
      bucket0to30: Money(aggregateBucket0to30),
      bucket31to60: Money(aggregateBucket31to60),
      bucket61to90: Money(aggregateBucket61to90),
      bucket90Plus: Money(aggregateBucket90Plus),
      debtors: debtors,
      asOfDate: asOf,
    );
  }
}

class _DebitItem {
  _DebitItem({
    required this.date,
    required this.amount,
  }) : remainingAmount = amount;

  final DateTime date;
  final int amount;
  int remainingAmount;
}
