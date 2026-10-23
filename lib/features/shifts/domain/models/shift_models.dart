/// Domain models / value objects for the shifts feature.
library;

/// Type of cash movement (direction).
enum CashMovementType {
  expense('expense'),
  withdrawal('withdrawal'),
  deposit('deposit'),
  supplierPayment('supplier_payment');

  const CashMovementType(this.value);
  final String value;

  static CashMovementType fromValue(String v) =>
      CashMovementType.values.firstWhere((e) => e.value == v);

  /// Whether this type reduces cash (OUT).
  bool get isOut => this != CashMovementType.deposit;
}

/// Computed snapshot of a shift's expected cash.
class ShiftCashSummary {
  const ShiftCashSummary({
    required this.shiftId,
    required this.openingCash,
    required this.cashSalesTotal,
    required this.cashReturnsTotal,
    required this.cashPaymentsTotal,
    required this.depositsTotal,
    required this.outgoingTotal,
    required this.expectedCash,
  });

  final int shiftId;
  final int openingCash;
  final int cashSalesTotal;
  final int cashReturnsTotal;
  final int cashPaymentsTotal;
  final int depositsTotal;
  final int outgoingTotal;

  /// expected_cash = opening + sales_cash + payments_cash + deposits − returns_cash − outgoing
  final int expectedCash;
}
