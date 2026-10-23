import 'settings_keys.dart';

abstract final class ModePresets {
  static const Map<String, String> retailPreset = {
    SettingsKeys.mode: 'retail',
    SettingsKeys.customersEnabled: '0',
    SettingsKeys.creditSalesEnabled: '0',
    SettingsKeys.creditLimitPolicy: 'warn',
    SettingsKeys.requireCustomerOnCredit: '1',
    SettingsKeys.wholesalePriceEnabled: '0',
    SettingsKeys.defaultPriceTier: 'retail',
    SettingsKeys.packagesEnabled: '0',
    SettingsKeys.suppliersEnabled: '0',
    SettingsKeys.stockReceiptsEnabled: '0',
    SettingsKeys.priceEditAtSale: '0',
    SettingsKeys.discountsEnabled: '1',
    SettingsKeys.heldCartsEnabled: '1',
    SettingsKeys.allowNegativeStock: '1',
    SettingsKeys.lowStockAlerts: '1',
    SettingsKeys.showCostToCashier: '0',
    SettingsKeys.receiptFormat: 'thermal80',
    SettingsKeys.receiptBrandFooter: '1',
    SettingsKeys.autoLocalBackup: '1',
    SettingsKeys.blindStockCount: '1',
    SettingsKeys.autoLockMinutes: '5',
    SettingsKeys.businessDayStartHour: '0',
    SettingsKeys.allowCashierQuickAdd: '1',
    SettingsKeys.maxCashierDiscountPct: '5',
    SettingsKeys.shiftDifferenceAlert: '5000',
    SettingsKeys.costMethod: 'last',
    SettingsKeys.scanSound: '1',
    SettingsKeys.deviceCode: 'A',
    SettingsKeys.currency: 'EGP',
    SettingsKeys.language: 'ar',
  };

  static const Map<String, String> wholesalePreset = {
    SettingsKeys.mode: 'wholesale',
    SettingsKeys.customersEnabled: '1',
    SettingsKeys.creditSalesEnabled: '1',
    SettingsKeys.creditLimitPolicy: 'warn',
    SettingsKeys.requireCustomerOnCredit: '1',
    SettingsKeys.wholesalePriceEnabled: '1',
    SettingsKeys.defaultPriceTier: 'wholesale',
    SettingsKeys.packagesEnabled: '1',
    SettingsKeys.suppliersEnabled: '1',
    SettingsKeys.stockReceiptsEnabled: '1',
    SettingsKeys.priceEditAtSale: '1',
    SettingsKeys.discountsEnabled: '1',
    SettingsKeys.heldCartsEnabled: '1',
    SettingsKeys.allowNegativeStock: '0',
    SettingsKeys.lowStockAlerts: '1',
    SettingsKeys.showCostToCashier: '0',
    SettingsKeys.receiptFormat: 'a4',
    SettingsKeys.receiptBrandFooter: '1',
    SettingsKeys.autoLocalBackup: '1',
    SettingsKeys.blindStockCount: '1',
    SettingsKeys.autoLockMinutes: '5',
    SettingsKeys.businessDayStartHour: '0',
    SettingsKeys.allowCashierQuickAdd: '0',
    SettingsKeys.maxCashierDiscountPct: '5',
    SettingsKeys.shiftDifferenceAlert: '5000',
    SettingsKeys.costMethod: 'last',
    SettingsKeys.scanSound: '1',
    SettingsKeys.deviceCode: 'A',
    SettingsKeys.currency: 'EGP',
    SettingsKeys.language: 'ar',
  };

  static Map<String, String> getPreset(AppMode mode) {
    switch (mode) {
      case AppMode.retail:
        return retailPreset;
      case AppMode.wholesale:
        return wholesalePreset;
    }
  }
}
