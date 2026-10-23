import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/permission.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/settings/feature_flags.dart';
import 'package:kashir_pos/core/settings/mode_presets.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';

void main() {
  const service = PermissionService();

  group('PermissionService - Full Matrix Verification (docs/03 §3)', () {
    test('Cashier permissions strictly match matrix', () {
      const role = UserRole.cashier;

      // Allowed for cashier
      expect(service.hasPermission(role: role, permission: Permission.shiftManage), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.saleCreate), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.viewOwnInvoices), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.applyDiscountCashier), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.viewCreateCustomers), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.recordCustomerPayment), isTrue);

      // Disallowed for cashier
      expect(service.hasPermission(role: role, permission: Permission.viewAllInvoices), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.applyDiscountUnlimited), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.editUnitPriceSale), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.voidInvoice), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.createReturn), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.manageCatalog), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.stockAdjustmentsDamage), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.startStockCount), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.confirmStockCount), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.editCustomerCreditLimit), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.viewDashboardReports), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.backupData), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.restoreData), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.manageUsersSettingsFlags), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.viewAuditLog), isFalse);
    });

    test('Cashier viewCostPricesProfit respects showCostToCashier feature flag', () {
      const role = UserRole.cashier;

      expect(
        service.hasPermission(
          role: role,
          permission: Permission.viewCostPricesProfit,
          flags: FeatureFlags.fromMap({
            ...ModePresets.retailPreset,
            SettingsKeys.showCostToCashier: '0',
          }),
        ),
        isFalse,
      );

      expect(
        service.hasPermission(
          role: role,
          permission: Permission.viewCostPricesProfit,
          flags: FeatureFlags.fromMap({
            ...ModePresets.retailPreset,
            SettingsKeys.showCostToCashier: '1',
          }),
        ),
        isTrue,
      );
    });

    test('Manager permissions match matrix (all operations except restore and users/settings/flags)', () {
      const role = UserRole.manager;

      // Allowed for manager
      expect(service.hasPermission(role: role, permission: Permission.shiftManage), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.saleCreate), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.viewOwnInvoices), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.viewAllInvoices), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.applyDiscountCashier), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.applyDiscountUnlimited), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.editUnitPriceSale), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.voidInvoice), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.createReturn), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.manageCatalog), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.viewCostPricesProfit), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.stockAdjustmentsDamage), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.startStockCount), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.confirmStockCount), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.viewCreateCustomers), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.editCustomerCreditLimit), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.recordCustomerPayment), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.viewDashboardReports), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.backupData), isTrue);
      expect(service.hasPermission(role: role, permission: Permission.viewAuditLog), isTrue);

      // Disallowed for manager (owner only)
      expect(service.hasPermission(role: role, permission: Permission.restoreData), isFalse);
      expect(service.hasPermission(role: role, permission: Permission.manageUsersSettingsFlags), isFalse);
    });

    test('Owner has every permission', () {
      const role = UserRole.owner;

      for (final perm in Permission.values) {
        expect(service.hasPermission(role: role, permission: perm), isTrue,
            reason: 'Owner should have permission: ${perm.name}');
      }
    });

    test('requirePermission throws PermissionDeniedException when not allowed', () {
      expect(
        () => service.requirePermission(
          role: UserRole.cashier,
          permission: Permission.voidInvoice,
        ),
        throwsA(isA<PermissionDeniedException>().having(
          (e) => e.permission,
          'permission',
          Permission.voidInvoice.name,
        )),
      );

      // Allowed does not throw
      expect(
        () => service.requirePermission(
          role: UserRole.manager,
          permission: Permission.voidInvoice,
        ),
        returnsNormally,
      );
    });
  });
}
