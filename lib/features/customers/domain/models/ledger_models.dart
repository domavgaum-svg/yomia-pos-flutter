import '../../../../core/money/money.dart';

/// Information about a customer's balance and credit limits.
class CustomerBalanceInfo {
  const CustomerBalanceInfo({
    required this.customerId,
    required this.customerName,
    required this.balance,
    this.creditLimit,
  });

  final int customerId;
  final String customerName;

  /// Derived balance from customer_ledger: positive = owes us (عليه), negative = has credit (له).
  final Money balance;

  /// Maximum allowed credit balance.
  final Money? creditLimit;

  bool get hasDebt => balance.isPositive;
  bool get hasCredit => balance.isNegative;
  bool get hasZeroBalance => balance.isZero;

  bool get isOverLimit {
    final limit = creditLimit;
    if (limit == null) return false;
    return balance > limit;
  }

  /// Remaining credit before hitting the limit.
  Money? get remainingCredit {
    final limit = creditLimit;
    if (limit == null) return null;
    if (balance <= const Money.zero()) return limit;
    final remaining = limit - balance;
    return remaining.isNegative ? const Money.zero() : remaining;
  }
}

/// Result of a recorded customer payment (سداد نقدية)
class CustomerPaymentResult extends CustomerBalanceInfo {
  const CustomerPaymentResult({
    required super.customerId,
    required super.customerName,
    required super.balance,
    super.creditLimit,
    required this.ledgerId,
    required this.amount,
    required this.previousBalance,
    required this.shiftId,
    required this.operatorId,
    required this.operatorName,
    required this.createdAt,
    this.customerPhone,
    this.note,
  });

  /// The customer_ledger entry id.
  final int ledgerId;

  /// The payment amount paid in cash (positive).
  final Money amount;

  /// Balance before this payment was recorded.
  final Money previousBalance;

  /// Associated open shift id.
  final int shiftId;

  /// Operator user id.
  final int operatorId;

  /// Operator name.
  final String operatorName;

  /// Timestamp when recorded.
  final DateTime createdAt;

  /// Customer phone number (if available).
  final String? customerPhone;

  /// Optional note / description.
  final String? note;
}

/// A single entry in a customer statement with its running balance.
class StatementLine {
  const StatementLine({
    required this.id,
    required this.type,
    required this.amount,
    required this.runningBalance,
    this.invoiceId,
    this.invoiceNumber,
    this.shiftId,
    this.paymentMethod,
    this.note,
    this.userId,
    this.userName,
    required this.createdAt,
  });

  final int id;

  /// 'opening_balance' | 'invoice' | 'return' | 'payment' | 'adjustment' | 'void'
  final String type;

  /// Signed amount: positive = debt added (مديونية), negative = payment/reduction (سداد/خصم).
  final Money amount;

  /// Balance after this entry was applied.
  final Money runningBalance;

  final int? invoiceId;
  final String? invoiceNumber;
  final int? shiftId;
  final String? paymentMethod;
  final String? note;
  final int? userId;
  final String? userName;
  final DateTime createdAt;

  String get typeLabel {
    switch (type) {
      case 'opening_balance':
        return 'رصيد افتتاحي';
      case 'invoice':
        return 'فاتورة آجل';
      case 'return':
        return 'مرتجع مبيعات';
      case 'payment':
        return 'سداد نقدي';
      case 'adjustment':
        return 'تسوية حساب';
      case 'void':
        return 'إلغاء فاتورة';
      default:
        return type;
    }
  }
}

/// Full customer statement (كشف حساب) over an optional date range.
class CustomerStatement {
  const CustomerStatement({
    required this.customerId,
    required this.customerName,
    this.phone,
    this.address,
    this.fromDate,
    this.toDate,
    required this.openingBalance,
    required this.closingBalance,
    required this.totalDebits,
    required this.totalCredits,
    required this.lines,
  });

  final int customerId;
  final String customerName;
  final String? phone;
  final String? address;
  final DateTime? fromDate;
  final DateTime? toDate;

  /// Balance at the start of the date range (or 0 if start of history).
  final Money openingBalance;

  /// Balance at the end of the date range.
  final Money closingBalance;

  /// Sum of all positive amounts (debts added) in the period.
  final Money totalDebits;

  /// Sum of all negative amounts (payments & debt reductions) in the period.
  final Money totalCredits;

  /// Chronological entries with running balances.
  final List<StatementLine> lines;
}

/// FIFO aging breakdown of unpaid debts (display-only per docs/03 §9 & docs/07 §7.2).
class CustomerAging {
  const CustomerAging({
    required this.customerId,
    required this.customerName,
    required this.currentBalance,
    required this.bucket0to30,
    required this.bucket31to60,
    required this.bucket61to90,
    required this.bucket90Plus,
    required this.unallocatedCredit,
    required this.asOfDate,
  });

  final int customerId;
  final String customerName;
  final Money currentBalance;

  /// Debts aged 0 to 30 days.
  final Money bucket0to30;

  /// Debts aged 31 to 60 days.
  final Money bucket31to60;

  /// Debts aged 61 to 90 days.
  final Money bucket61to90;

  /// Debts aged 91+ days.
  final Money bucket90Plus;

  /// Any overpayment or excess credit remaining after paying all debits.
  final Money unallocatedCredit;

  final DateTime asOfDate;

  /// Sum of all aged debt buckets.
  Money get totalAged =>
      bucket0to30 + bucket31to60 + bucket61to90 + bucket90Plus;
}
