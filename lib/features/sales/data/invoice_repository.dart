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
}
