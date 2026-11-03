import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';

/// Input object for creating or updating a customer.
class CustomerInput {
  const CustomerInput({
    required this.name,
    this.phone,
    this.address,
    this.creditLimit,
    this.notes,
    this.isActive = true,
    this.openingBalance,
    this.openingBalanceNote,
  });

  final String name;
  final String? phone;
  final String? address;
  final Money? creditLimit;
  final String? notes;
  final bool isActive;

  /// Optional opening balance recorded in customer_ledger on create (Manager+ only).
  /// Positive = customer owes us ('عليه'). Negative = store credit ('له').
  final Money? openingBalance;
  final String? openingBalanceNote;

  CustomerInput copyWith({
    String? name,
    String? phone,
    String? address,
    Money? creditLimit,
    String? notes,
    bool? isActive,
    Money? openingBalance,
    String? openingBalanceNote,
  }) {
    return CustomerInput(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      creditLimit: creditLimit ?? this.creditLimit,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      openingBalance: openingBalance ?? this.openingBalance,
      openingBalanceNote: openingBalanceNote ?? this.openingBalanceNote,
    );
  }
}

/// Rich domain model wrapping a [Customer] record with its derived [balance].
class CustomerWithBalance {
  const CustomerWithBalance({
    required this.customer,
    required this.balance,
  });

  final Customer customer;

  /// Derived balance from customer_ledger: positive = owes us (عليه), negative = has credit (له).
  final Money balance;

  int get id => customer.id;
  String get uuid => customer.uuid;
  String get name => customer.name;
  String? get phone => customer.phone;
  String? get address => customer.address;
  Money? get creditLimit =>
      customer.creditLimit != null ? Money(customer.creditLimit!) : null;
  String? get notes => customer.notes;
  bool get isActive => customer.isActive;
  DateTime get createdAt => customer.createdAt;
  DateTime get updatedAt => customer.updatedAt;

  bool get hasDebt => balance.isPositive;
  bool get hasCredit => balance.isNegative;
  bool get hasZeroBalance => balance.isZero;

  /// Whether customer's balance exceeds their credit limit.
  bool get isOverLimit {
    final limit = creditLimit;
    if (limit == null) return false;
    return balance > limit;
  }

  CustomerWithBalance copyWith({
    Customer? customer,
    Money? balance,
  }) {
    return CustomerWithBalance(
      customer: customer ?? this.customer,
      balance: balance ?? this.balance,
    );
  }
}

/// Filter criteria for querying customers.
class CustomerFilter {
  const CustomerFilter({
    this.query = '',
    this.onlyActive = true,
    this.onlyWithDebt = false,
    this.onlyWithCredit = false,
  });

  final String query;
  final bool onlyActive;
  final bool onlyWithDebt;
  final bool onlyWithCredit;

  CustomerFilter copyWith({
    String? query,
    bool? onlyActive,
    bool? onlyWithDebt,
    bool? onlyWithCredit,
  }) {
    return CustomerFilter(
      query: query ?? this.query,
      onlyActive: onlyActive ?? this.onlyActive,
      onlyWithDebt: onlyWithDebt ?? this.onlyWithDebt,
      onlyWithCredit: onlyWithCredit ?? this.onlyWithCredit,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomerFilter &&
          runtimeType == other.runtimeType &&
          query == other.query &&
          onlyActive == other.onlyActive &&
          onlyWithDebt == other.onlyWithDebt &&
          onlyWithCredit == other.onlyWithCredit;

  @override
  int get hashCode => Object.hash(
        query,
        onlyActive,
        onlyWithDebt,
        onlyWithCredit,
      );
}
