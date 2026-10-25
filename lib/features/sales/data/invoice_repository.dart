import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/utils/clock.dart';
import '../domain/models/invoice_with_details.dart';

class InvoiceRepository {
  const InvoiceRepository({
    required this.db,
    this.clock = const SystemClock(),
  });

  final AppDatabase db;
  final Clock clock;

  DatabaseConnectionUser _getExecutor(DatabaseConnectionUser? executor) =>
      executor ?? db;

  Future<Invoice?> getInvoiceById(int id, [DatabaseConnectionUser? executor]) {
    final exec = _getExecutor(executor);
    return (exec.select(db.invoices)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<Invoice?> getInvoiceByUuid(String uuid,
      [DatabaseConnectionUser? executor]) {
    final exec = _getExecutor(executor);
    return (exec.select(db.invoices)..where((t) => t.uuid.equals(uuid)))
        .getSingleOrNull();
  }

  Future<Invoice?> getInvoiceByNumber(String number,
      [DatabaseConnectionUser? executor]) {
    final exec = _getExecutor(executor);
    return (exec.select(db.invoices)..where((t) => t.number.equals(number)))
        .getSingleOrNull();
  }

  Future<List<InvoiceItem>> getInvoiceItems(int invoiceId,
      [DatabaseConnectionUser? executor]) {
    final exec = _getExecutor(executor);
    return (exec.select(db.invoiceItems)
          ..where((t) => t.invoiceId.equals(invoiceId)))
        .get();
  }

  Future<InvoiceWithDetails?> getInvoiceWithDetails(int invoiceId,
      [DatabaseConnectionUser? executor]) async {
    final exec = _getExecutor(executor);
    final invoice = await (exec.select(db.invoices)
          ..where((t) => t.id.equals(invoiceId)))
        .getSingleOrNull();
    if (invoice == null) return null;

    final items = await (exec.select(db.invoiceItems)
          ..where((t) => t.invoiceId.equals(invoiceId)))
        .get();

    Customer? customer;
    if (invoice.customerId != null) {
      customer = await (exec.select(db.customers)
            ..where((t) => t.id.equals(invoice.customerId!)))
          .getSingleOrNull();
    }

    final cashier = await (exec.select(db.users)
          ..where((t) => t.id.equals(invoice.userId)))
        .getSingleOrNull();

    return InvoiceWithDetails(
      invoice: invoice,
      items: items,
      customer: customer,
      cashier: cashier,
    );
  }

  /// Calculates derived customer balance from `customer_ledger` per Golden Rule 4.
  Future<int> getCustomerBalance(int customerId,
      [DatabaseConnectionUser? executor]) async {
    final exec = _getExecutor(executor);
    final row = await exec.customSelect(
      'SELECT COALESCE(SUM(amount), 0) AS balance FROM customer_ledger WHERE customer_id = ?',
      variables: [Variable.withInt(customerId)],
      readsFrom: {db.customerLedger},
    ).getSingle();

    return row.read<int>('balance');
  }

  Future<Customer?> getCustomerById(int customerId,
      [DatabaseConnectionUser? executor]) {
    final exec = _getExecutor(executor);
    return (exec.select(db.customers)..where((t) => t.id.equals(customerId)))
        .getSingleOrNull();
  }

  Stream<List<Invoice>> watchInvoices({
    int? shiftId,
    int? userId,
    String? type,
    int limit = 50,
    int offset = 0,
  }) {
    final query = db.select(db.invoices);
    if (shiftId != null) {
      query.where((t) => t.shiftId.equals(shiftId));
    }
    if (userId != null) {
      query.where((t) => t.userId.equals(userId));
    }
    if (type != null) {
      query.where((t) => t.type.equals(type));
    }

    query
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
      ..limit(limit, offset: offset);

    return query.watch();
  }

  Stream<List<Customer>> watchActiveCustomers() {
    return (db.select(db.customers)
          ..where((t) => t.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  /// Watches invoices joined with user and customer details reactively with multi-criteria filtering.
  Stream<List<InvoiceWithDetails>> watchInvoicesWithDetails({
    int? shiftId,
    int? userId,
    String? type,
    String? status,
    String? paymentMethod,
    DateTime? fromDate,
    DateTime? toDate,
    String? searchQuery,
    int limit = 100,
    int offset = 0,
  }) {
    final query = db.select(db.invoices).join([
      leftOuterJoin(db.users, db.users.id.equalsExp(db.invoices.userId)),
      leftOuterJoin(db.customers, db.customers.id.equalsExp(db.invoices.customerId)),
    ]);

    if (shiftId != null) {
      query.where(db.invoices.shiftId.equals(shiftId));
    }
    if (userId != null) {
      query.where(db.invoices.userId.equals(userId));
    }
    if (type != null && type.isNotEmpty) {
      query.where(db.invoices.type.equals(type));
    }
    if (status != null && status.isNotEmpty) {
      query.where(db.invoices.status.equals(status));
    }
    if (paymentMethod != null && paymentMethod.isNotEmpty) {
      if (paymentMethod == 'credit') {
        query.where(db.invoices.creditAmount.isBiggerThanValue(0));
      } else if (paymentMethod == 'cash') {
        query.where(db.invoices.paymentMethod.equals('cash') & db.invoices.creditAmount.equals(0));
      }
    }
    if (fromDate != null) {
      query.where(db.invoices.createdAt.isBiggerOrEqualValue(fromDate.toUtc().millisecondsSinceEpoch));
    }
    if (toDate != null) {
      query.where(db.invoices.createdAt.isSmallerOrEqualValue(toDate.toUtc().millisecondsSinceEpoch));
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final term = '%${searchQuery.trim()}%';
      query.where(db.invoices.number.like(term) | db.customers.name.like(term));
    }

    query
      ..orderBy([OrderingTerm.desc(db.invoices.createdAt)])
      ..limit(limit, offset: offset);

    return query.watch().asyncMap((rows) async {
      final results = <InvoiceWithDetails>[];
      for (final row in rows) {
        final invoice = row.readTable(db.invoices);
        final user = row.readTableOrNull(db.users);
        final customer = row.readTableOrNull(db.customers);
        final items = await getInvoiceItems(invoice.id);

        results.add(
          InvoiceWithDetails(
            invoice: invoice,
            items: items,
            customer: customer,
            cashier: user,
          ),
        );
      }
      return results;
    });
  }

  /// Returns a reactive stream of return invoices with customer and cashier details.
  Stream<List<InvoiceWithDetails>> watchReturns({
    int? shiftId,
    String? searchQuery,
    int limit = 100,
  }) {
    return watchInvoicesWithDetails(
      type: 'return',
      shiftId: shiftId,
      searchQuery: searchQuery,
      limit: limit,
    );
  }

  /// Returns recent sales for quick selection in the return screen.
  Stream<List<InvoiceWithDetails>> watchRecentSales({int limit = 10}) {
    return watchInvoicesWithDetails(
      type: 'sale',
      status: 'completed',
      limit: limit,
    );
  }

  /// Returns all completed return invoices for an original invoice.
  Future<List<Invoice>> getReturnsForInvoice(int originalInvoiceId,
      [DatabaseConnectionUser? executor]) {
    final exec = _getExecutor(executor);
    return (exec.select(db.invoices)
          ..where((t) =>
              t.originalInvoiceId.equals(originalInvoiceId) &
              t.type.equals('return') &
              t.status.equals('completed')))
        .get();
  }

  /// Checks if any completed returns exist for the given invoice.
  Future<bool> hasReturns(int originalInvoiceId,
      [DatabaseConnectionUser? executor]) async {
    final exec = _getExecutor(executor);
    final list = await (exec.select(db.invoices)
          ..where((t) =>
              t.originalInvoiceId.equals(originalInvoiceId) &
              t.type.equals('return') &
              t.status.equals('completed')))
        .get();
    return list.isNotEmpty;
  }

  /// Gets returnable lines for an invoice with remaining quantities.
  Future<List<ReturnableLine>> getReturnableLines(int originalInvoiceId,
      [DatabaseConnectionUser? executor]) async {
    final exec = _getExecutor(executor);
    final originalItems = await getInvoiceItems(originalInvoiceId, exec);
    final returnInvoices = await getReturnsForInvoice(originalInvoiceId, exec);

    final returnedQtys = <int, int>{}; // productId -> total returned milli
    for (final retInv in returnInvoices) {
      final retItems = await getInvoiceItems(retInv.id, exec);
      for (final rItem in retItems) {
        returnedQtys[rItem.productId] =
            (returnedQtys[rItem.productId] ?? 0) + rItem.qtyMilli;
      }
    }

    final result = <ReturnableLine>[];
    for (final item in originalItems) {
      final alreadyReturned = returnedQtys[item.productId] ?? 0;
      final remaining =
          (item.qtyMilli - alreadyReturned).clamp(0, item.qtyMilli);
      result.add(
        ReturnableLine(
          originalItem: item,
          soldQtyMilli: item.qtyMilli,
          alreadyReturnedQtyMilli: alreadyReturned,
          remainingQtyMilli: remaining,
        ),
      );
    }
    return result;
  }
}

class ReturnableLine {
  const ReturnableLine({
    required this.originalItem,
    required this.soldQtyMilli,
    required this.alreadyReturnedQtyMilli,
    required this.remainingQtyMilli,
  });

  final InvoiceItem originalItem;
  final int soldQtyMilli;
  final int alreadyReturnedQtyMilli;
  final int remainingQtyMilli;
}
