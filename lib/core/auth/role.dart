enum UserRole {
  owner('owner'),
  manager('manager'),
  cashier('cashier');

  final String value;
  const UserRole(this.value);

  static UserRole fromValue(String value) {
    switch (value) {
      case 'owner':
        return UserRole.owner;
      case 'manager':
        return UserRole.manager;
      case 'cashier':
        return UserRole.cashier;
      default:
        throw ArgumentError('Invalid user role: $value');
    }
  }

  bool get isOwner => this == UserRole.owner;
  bool get isManager => this == UserRole.manager || isOwner;
  bool get isCashier => true;

  String get displayNameAr {
    switch (this) {
      case UserRole.owner:
        return 'مالك';
      case UserRole.manager:
        return 'مدير';
      case UserRole.cashier:
        return 'كاشير';
    }
  }

  String get displayNameEn {
    switch (this) {
      case UserRole.owner:
        return 'Owner';
      case UserRole.manager:
        return 'Manager';
      case UserRole.cashier:
        return 'Cashier';
    }
  }
}
