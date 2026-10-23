import '../errors/app_exception.dart';
import '../settings/feature_flags.dart';
import 'permission.dart';
import 'role.dart';

class PermissionService {
  const PermissionService();

  /// Determines whether [role] has [permission], taking into account optional [flags].
  bool hasPermission({
    required UserRole role,
    required Permission permission,
    FeatureFlags? flags,
  }) {
    switch (permission) {
      // Common permissions accessible by all roles (Cashier, Manager, Owner)
      case Permission.shiftManage:
      case Permission.saleCreate:
      case Permission.viewOwnInvoices:
      case Permission.applyDiscountCashier:
      case Permission.viewCreateCustomers:
      case Permission.recordCustomerPayment:
        return true;

      // Special conditional permission for viewing cost & profit
      case Permission.viewCostPricesProfit:
        if (role == UserRole.owner || role == UserRole.manager) {
          return true;
        }
        return flags?.showCostToCashier ?? false;

      // Manager and Owner permissions
      case Permission.viewAllInvoices:
      case Permission.applyDiscountUnlimited:
      case Permission.editUnitPriceSale:
      case Permission.voidInvoice:
      case Permission.createReturn:
      case Permission.manageCatalog:
      case Permission.stockAdjustmentsDamage:
      case Permission.startStockCount:
      case Permission.confirmStockCount:
      case Permission.editCustomerCreditLimit:
      case Permission.viewDashboardReports:
      case Permission.backupData:
      case Permission.viewAuditLog:
        return role == UserRole.owner || role == UserRole.manager;

      // Owner-only permissions
      case Permission.restoreData:
      case Permission.manageUsersSettingsFlags:
        return role == UserRole.owner;
    }
  }

  /// Asserts that [role] has [permission]. Throws [PermissionDeniedException] otherwise.
  void requirePermission({
    required UserRole role,
    required Permission permission,
    FeatureFlags? flags,
    String? message,
  }) {
    if (!hasPermission(role: role, permission: permission, flags: flags)) {
      throw PermissionDeniedException(
        permission: permission.name,
        message: message ?? 'ليس لديك صلاحية لتنفيذ هذا الإجراء (${permission.name})',
        key: 'permission_denied',
      );
    }
  }
}
