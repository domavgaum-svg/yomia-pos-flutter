import 'package:drift/drift.dart';

import '../../../../core/db/app_database.dart';
import '../domain/models/shift_models.dart';

/// Data access layer for the shifts and cash_movements tables.
///
/// All methods accept/return plain Drift-generated types. Business logic
/// lives in [ShiftService], not here.
class ShiftRepository {
  const ShiftRepository({required this.db});

  final AppDatabase db;

  // ── Shift queries ─────────────────────────────────────────────────────────

  /// Returns the currently open shift for [deviceId], or null if none.
  Future<Shift?> findOpenShift(String deviceId) {
    return (db.select(db.shifts)
          ..where((s) => s.deviceId.equals(deviceId) & s.status.equals('open')))
        .getSingleOrNull();
  }

  /// Watches the currently open shift for [deviceId] reactively.
  Stream<Shift?> watchOpenShift(String deviceId) {
    return (db.select(db.shifts)
          ..where((s) => s.deviceId.equals(deviceId) & s.status.equals('open')))
        .watchSingleOrNull();
  }

  /// Returns the most recently closed shift for [deviceId], or null.
  Future<Shift?> findLastClosedShift(String deviceId) {
    return (db.select(db.shifts)
          ..where((s) => s.deviceId.equals(deviceId) & s.status.equals('closed'))
          ..orderBy([(s) => OrderingTerm.desc(s.closedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Returns a shift by id.
  Future<Shift?> findById(int id) {
    return (db.select(db.shifts)..where((s) => s.id.equals(id))).getSingleOrNull();
  }

  /// Returns a paginated list of closed shifts, newest first.
  Future<List<Shift>> listClosed({
    required String deviceId,
    int limit = 50,
    int offset = 0,
  }) {
    return (db.select(db.shifts)
          ..where((s) => s.deviceId.equals(deviceId) & s.status.equals('closed'))
          ..orderBy([(s) => OrderingTerm.desc(s.closedAt)])
          ..limit(limit, offset: offset))
        .get();
  }

  /// Inserts a new shift row and returns its auto-incremented id.
  Future<int> insertShift(ShiftsCompanion companion) {
    return db.into(db.shifts).insert(companion);
  }

  /// Updates a shift row (used to freeze close values).
  Future<void> updateShift(ShiftsCompanion companion) {
    return (db.update(db.shifts)..where((s) => s.id.equals(companion.id.value)))
        .write(companion);
  }

  // ── Cash movement queries ─────────────────────────────────────────────────

  /// Inserts a cash movement and returns its id.
  Future<int> insertCashMovement(CashMovementsCompanion companion) {
    return db.into(db.cashMovements).insert(companion);
  }

  /// Returns all cash movements for a shift, ordered by creation time.
  Future<List<CashMovement>> listMovements(int shiftId) {
    return (db.select(db.cashMovements)
          ..where((m) => m.shiftId.equals(shiftId))
          ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
        .get();
  }

  /// Watches all cash movements for a shift, newest first.
  Stream<List<CashMovement>> watchMovements(int shiftId) {
    return (db.select(db.cashMovements)
          ..where((m) => m.shiftId.equals(shiftId))
          ..orderBy([(m) => OrderingTerm.desc(m.createdAt)]))
        .watch();
  }

  /// Watches a paginated list of closed shifts, newest first.
  Stream<List<Shift>> watchClosed({
    required String deviceId,
    int limit = 50,
  }) {
    return (db.select(db.shifts)
          ..where((s) => s.deviceId.equals(deviceId) & s.status.equals('closed'))
          ..orderBy([(s) => OrderingTerm.desc(s.closedAt)])
          ..limit(limit))
        .watch();
  }

  // ── Expected cash computation ─────────────────────────────────────────────

  /// Computes the expected cash for [shiftId] using the formula from docs/02 §3.
  ///
  /// Formula:
  ///   expected = opening_cash
  ///            + Σ invoices.paid_amount (sale, completed, cash)
  ///            − Σ invoices.paid_amount (return, completed, cash)
  ///            + Σ customer_ledger.amount (payment, cash)   [not yet in v1 — no customer_payments table yet]
  ///            + Σ cash_movements.amount (deposit)
  ///            − Σ cash_movements.amount (expense | withdrawal | supplier_payment)
  Future<ShiftCashSummary> computeExpectedCash(int shiftId) async {
    // --- opening cash ---
    final shift = await (db.select(db.shifts)..where((s) => s.id.equals(shiftId))).getSingle();
    final opening = shift.openingCash;

    // --- cash sales ---
    final cashSalesRow = await db.customSelect(
      '''
      SELECT COALESCE(SUM(paid_amount), 0) AS total
      FROM invoices
      WHERE shift_id = ? AND type = 'sale' AND status = 'completed' AND payment_method = 'cash'
      ''',
      variables: [Variable.withInt(shiftId)],
    ).getSingle();
    final cashSales = cashSalesRow.read<int>('total');

    // --- cash returns ---
    final cashReturnsRow = await db.customSelect(
      '''
      SELECT COALESCE(SUM(paid_amount), 0) AS total
      FROM invoices
      WHERE shift_id = ? AND type = 'return' AND status = 'completed' AND payment_method = 'cash'
      ''',
      variables: [Variable.withInt(shiftId)],
    ).getSingle();
    final cashReturns = cashReturnsRow.read<int>('total');

    // --- customer payments paid in cash (customer_ledger type='payment', payment_method='cash') ---
    final paymentsRow = await db.customSelect(
      '''
      SELECT COALESCE(SUM(-amount), 0) AS total
      FROM customer_ledger
      WHERE shift_id = ? AND type = 'payment' AND payment_method = 'cash'
      ''',
      variables: [Variable.withInt(shiftId)],
    ).getSingle();
    final cashPayments = paymentsRow.read<int>('total');

    // --- cash movements ---
    final movementsRow = await db.customSelect(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'deposit' THEN amount ELSE 0 END), 0) AS deposits,
        COALESCE(SUM(CASE WHEN type IN ('expense', 'withdrawal', 'supplier_payment') THEN amount ELSE 0 END), 0) AS outgoing
      FROM cash_movements
      WHERE shift_id = ?
      ''',
      variables: [Variable.withInt(shiftId)],
    ).getSingle();
    final deposits = movementsRow.read<int>('deposits');
    final outgoing = movementsRow.read<int>('outgoing');

    final expected = opening + cashSales - cashReturns + cashPayments + deposits - outgoing;

    return ShiftCashSummary(
      shiftId: shiftId,
      openingCash: opening,
      cashSalesTotal: cashSales,
      cashReturnsTotal: cashReturns,
      cashPaymentsTotal: cashPayments,
      depositsTotal: deposits,
      outgoingTotal: outgoing,
      expectedCash: expected,
    );
  }

  /// True if [shiftId] has been open for more than 24 hours.
  Future<bool> isOver24h(int shiftId, DateTime now) async {
    final shift = await findById(shiftId);
    if (shift == null || shift.status != 'open') return false;
    return now.difference(shift.openedAt).inHours >= 24;
  }
}
