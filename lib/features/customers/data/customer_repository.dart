import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../catalog/domain/services/text_normalizer.dart';
import '../domain/models/customer_models.dart';

class CustomerRepository {
  CustomerRepository({
    required this.db,
    this.clock = const SystemClock(),
  });

  final AppDatabase db;
  final Clock clock;

  AppDatabase get _db => db;
  Clock get _clock => clock;

  /// Creates a new customer with optional opening balance in one atomic transaction.
  Future<int> createCustomer(
    CustomerInput input, {
    required int userId,
  }) async {
    return _db.transaction(() async {
      final now = _clock.now();
      final uuid = UuidGenerator.generate();

      final customerId = await _db.into(_db.customers).insert(
            CustomersCompanion.insert(
              uuid: uuid,
              name: input.name.trim(),
              phone: Value(input.phone?.trim()),
              address: Value(input.address?.trim()),
              creditLimit: Value(input.creditLimit?.piasters),
              notes: Value(input.notes?.trim()),
              isActive: Value(input.isActive),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Record opening balance in customer_ledger if non-zero
      if (input.openingBalance != null && !input.openingBalance!.isZero) {
        await _db.into(_db.customerLedger).insert(
              CustomerLedgerCompanion.insert(
                customerId: customerId,
                type: 'opening_balance',
                amount: input.openingBalance!.piasters,
                note: Value(
                  input.openingBalanceNote?.trim().isNotEmpty == true
                      ? input.openingBalanceNote!.trim()
                      : 'رصيد افتتاحي',
                ),
                userId: userId,
                createdAt: now,
              ),
            );
      }

      return customerId;
    });
  }

  /// Updates customer basic details.
  Future<void> updateCustomer(
    int customerId,
    CustomerInput input,
  ) async {
    final now = _clock.now();
    await (_db.update(_db.customers)..where((c) => c.id.equals(customerId))).write(
      CustomersCompanion(
        name: Value(input.name.trim()),
        phone: Value(input.phone?.trim()),
        address: Value(input.address?.trim()),
        creditLimit: Value(input.creditLimit?.piasters),
        notes: Value(input.notes?.trim()),
        isActive: Value(input.isActive),
        updatedAt: Value(now),
      ),
    );
  }

  /// Sets active flag of a customer.
  Future<void> setCustomerActive(int customerId, bool isActive) async {
    final now = _clock.now();
    await (_db.update(_db.customers)..where((c) => c.id.equals(customerId))).write(
      CustomersCompanion(
        isActive: Value(isActive),
        updatedAt: Value(now),
      ),
    );
  }

  /// Fetches a single customer with their derived balance.
  Future<CustomerWithBalance?> getCustomerWithBalance(int customerId) async {
    final query = '''
      SELECT c.*, COALESCE(l.balance, 0) AS balance
      FROM customers c
      LEFT JOIN (
        SELECT customer_id, SUM(amount) AS balance
        FROM customer_ledger
        WHERE customer_id = ?
        GROUP BY customer_id
      ) l ON c.id = l.customer_id
      WHERE c.id = ?
    ''';

    final result = await _db.customSelect(
      query,
      variables: [Variable.withInt(customerId), Variable.withInt(customerId)],
      readsFrom: {_db.customers, _db.customerLedger},
    ).getSingleOrNull();

    if (result == null) return null;
    return _mapRowToCustomerWithBalance(result);
  }

  /// Streams list of customers with their derived balances matching [filter].
  Stream<List<CustomerWithBalance>> watchCustomersWithBalance(CustomerFilter filter) {
    final baseSql = '''
      SELECT c.*, COALESCE(l.balance, 0) AS balance
      FROM customers c
      LEFT JOIN (
        SELECT customer_id, SUM(amount) AS balance
        FROM customer_ledger
        GROUP BY customer_id
      ) l ON c.id = l.customer_id
      ORDER BY c.name COLLATE NOCASE ASC
    ''';

    return _db.customSelect(
      baseSql,
      readsFrom: {_db.customers, _db.customerLedger},
    ).watch().map((rows) {
      final list = rows.map(_mapRowToCustomerWithBalance).toList();
      return _applyFilter(list, filter);
    });
  }

  /// One-time fetch of customers with balances matching [filter].
  Future<List<CustomerWithBalance>> getCustomersWithBalance(CustomerFilter filter) async {
    final baseSql = '''
      SELECT c.*, COALESCE(l.balance, 0) AS balance
      FROM customers c
      LEFT JOIN (
        SELECT customer_id, SUM(amount) AS balance
        FROM customer_ledger
        GROUP BY customer_id
      ) l ON c.id = l.customer_id
      ORDER BY c.name COLLATE NOCASE ASC
    ''';

    final rows = await _db.customSelect(
      baseSql,
      readsFrom: {_db.customers, _db.customerLedger},
    ).get();

    final list = rows.map(_mapRowToCustomerWithBalance).toList();
    return _applyFilter(list, filter);
  }

  /// Checks if customer has any history (ledger or invoices) to guard against hard deletes.
  Future<bool> hasHistory(int customerId) async {
    final ledgerCount = await (_db.selectOnly(_db.customerLedger)
          ..addColumns([_db.customerLedger.id.count()])
          ..where(_db.customerLedger.customerId.equals(customerId)))
        .map((row) => row.read(_db.customerLedger.id.count()) ?? 0)
        .getSingle();

    if (ledgerCount > 0) return true;

    final invoiceCount = await (_db.selectOnly(_db.invoices)
          ..addColumns([_db.invoices.id.count()])
          ..where(_db.invoices.customerId.equals(customerId)))
        .map((row) => row.read(_db.invoices.id.count()) ?? 0)
        .getSingle();

    return invoiceCount > 0;
  }

  CustomerWithBalance _mapRowToCustomerWithBalance(QueryRow row) {
    final customer = _db.customers.map(row.data);
    final balancePiasters = row.read<int>('balance');
    return CustomerWithBalance(
      customer: customer,
      balance: Money(balancePiasters),
    );
  }

  List<CustomerWithBalance> _applyFilter(
    List<CustomerWithBalance> customers,
    CustomerFilter filter,
  ) {
    final query = filter.query.trim();
    final normalizedQuery = TextNormalizer.normalize(query);
    final queryDigits = _extractDigits(query);

    return customers.where((item) {
      // 1. Active status check
      if (filter.onlyActive && !item.isActive) {
        return false;
      }

      // 2. Debt filter (balance > 0)
      if (filter.onlyWithDebt && !item.hasDebt) {
        return false;
      }

      // 3. Credit filter (balance < 0)
      if (filter.onlyWithCredit && !item.hasCredit) {
        return false;
      }

      // 4. Search query filter
      if (query.isNotEmpty) {
        final normName = TextNormalizer.normalize(item.name);
        final matchesName = normName.contains(normalizedQuery);

        final phone = item.phone ?? '';
        final phoneDigits = _extractDigits(phone);
        final matchesPhone = queryDigits.isNotEmpty && phoneDigits.contains(queryDigits);

        if (!matchesName && !matchesPhone) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  String _extractDigits(String input) {
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      // Western 0-9
      if (code >= 48 && code <= 57) {
        buffer.writeCharCode(code);
      }
      // Arabic-Indic ٠-٩ (0x0660 - 0x0669)
      else if (code >= 0x0660 && code <= 0x0669) {
        buffer.writeCharCode(48 + (code - 0x0660));
      }
    }
    return buffer.toString();
  }
}
