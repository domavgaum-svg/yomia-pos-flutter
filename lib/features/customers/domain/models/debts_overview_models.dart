import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import 'ledger_models.dart';

/// A customer with their outstanding debt and FIFO aging breakdown.
class CustomerDebtItem {
  const CustomerDebtItem({
    required this.customer,
    required this.balance,
    this.creditLimit,
    required this.aging,
  });

  final Customer customer;
  final Money balance;
  final Money? creditLimit;
  final CustomerAging aging;

  int get id => customer.id;
  String get name => customer.name;
  String? get phone => customer.phone;
  String? get address => customer.address;

  bool get isOverLimit {
    final limit = creditLimit;
    if (limit == null) return false;
    return balance > limit;
  }

  Money? get overLimitAmount {
    final limit = creditLimit;
    if (limit == null || balance <= limit) return null;
    return balance - limit;
  }
}

/// Comprehensive receivables & aging dashboard data per docs/03 §9 & docs/07 §7.6.
class DebtsOverviewData {
  const DebtsOverviewData({
    required this.totalReceivables,
    required this.totalStoreCredits,
    required this.debtorCount,
    required this.overLimitCount,
    required this.bucket0to30,
    required this.bucket31to60,
    required this.bucket61to90,
    required this.bucket90Plus,
    required this.debtors,
    required this.asOfDate,
  });

  /// Total amount owed by all customers with positive balance (مديونيات مستحقة).
  final Money totalReceivables;

  /// Total store credit owed to customers with negative balance (أرصدة دائنة للعملاء).
  final Money totalStoreCredits;

  /// Count of customers who owe money.
  final int debtorCount;

  /// Count of customers who exceeded their credit limit.
  final int overLimitCount;

  /// Debts aged 0 to 30 days.
  final Money bucket0to30;

  /// Debts aged 31 to 60 days.
  final Money bucket31to60;

  /// Debts aged 61 to 90 days.
  final Money bucket61to90;

  /// Debts aged 91+ days.
  final Money bucket90Plus;

  /// All debtors sorted by highest balance descending.
  final List<CustomerDebtItem> debtors;

  final DateTime asOfDate;

  List<CustomerDebtItem> get overLimitDebtors =>
      debtors.where((d) => d.isOverLimit).toList();

  List<CustomerDebtItem> get aged90PlusDebtors =>
      debtors.where((d) => d.aging.bucket90Plus.isPositive).toList();
}
