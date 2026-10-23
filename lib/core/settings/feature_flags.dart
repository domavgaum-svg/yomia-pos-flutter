import '../errors/app_exception.dart';
import 'settings_keys.dart';

class FeatureFlags {
  const FeatureFlags({
    required this.mode,
    required this.customersEnabled,
    required this.creditSalesEnabled,
    required this.creditLimitPolicy,
    required this.requireCustomerOnCredit,
    required this.wholesalePriceEnabled,
    required this.defaultPriceTier,
    required this.packagesEnabled,
    required this.suppliersEnabled,
    required this.stockReceiptsEnabled,
    required this.priceEditAtSale,
    required this.discountsEnabled,
    required this.heldCartsEnabled,
    required this.allowNegativeStock,
    required this.lowStockAlerts,
    required this.showCostToCashier,
    required this.receiptFormat,
    required this.autoLocalBackup,
    required this.blindStockCount,
    required this.autoLockMinutes,
    required this.businessDayStartHour,
    required this.allowCashierQuickAdd,
    required this.maxCashierDiscountPct,
    required this.shiftDifferenceAlert,
    required this.costMethod,
    required this.scanSound,
  });

  final AppMode mode;
  final bool customersEnabled;
  final bool creditSalesEnabled;
  final String creditLimitPolicy; // 'off' | 'warn' | 'block'
  final bool requireCustomerOnCredit;
  final bool wholesalePriceEnabled;
  final String defaultPriceTier; // 'retail' | 'wholesale'
  final bool packagesEnabled;
  final bool suppliersEnabled;
  final bool stockReceiptsEnabled;
  final bool priceEditAtSale;
  final bool discountsEnabled;
  final bool heldCartsEnabled;
  final bool allowNegativeStock;
  final bool lowStockAlerts;
  final bool showCostToCashier;
  final String receiptFormat; // 'thermal80' | 'a4'
  final bool autoLocalBackup;
  final bool blindStockCount;
  final int autoLockMinutes;
  final int businessDayStartHour;
  final bool allowCashierQuickAdd;
  final int maxCashierDiscountPct;
  final int shiftDifferenceAlert;
  final String costMethod;
  final bool scanSound;

  bool get isRetail => mode == AppMode.retail;
  bool get isWholesale => mode == AppMode.wholesale;

  factory FeatureFlags.fromMap(Map<String, String> map) {
    bool parseBool(String key, bool fallback) {
      final val = map[key];
      if (val == null) return fallback;
      final clean = val.trim().toLowerCase();
      return clean == '1' || clean == 'true' || clean == 'on' || clean == 'yes';
    }

    int parseInt(String key, int fallback) {
      final val = map[key];
      if (val == null) return fallback;
      return int.tryParse(val.trim()) ?? fallback;
    }

    final modeVal = AppMode.fromString(map[SettingsKeys.mode]);

    return FeatureFlags(
      mode: modeVal,
      customersEnabled: parseBool(SettingsKeys.customersEnabled, false),
      creditSalesEnabled: parseBool(SettingsKeys.creditSalesEnabled, false),
      creditLimitPolicy: map[SettingsKeys.creditLimitPolicy] ?? 'warn',
      requireCustomerOnCredit:
          parseBool(SettingsKeys.requireCustomerOnCredit, true),
      wholesalePriceEnabled:
          parseBool(SettingsKeys.wholesalePriceEnabled, false),
      defaultPriceTier: map[SettingsKeys.defaultPriceTier] ?? 'retail',
      packagesEnabled: parseBool(SettingsKeys.packagesEnabled, false),
      suppliersEnabled: parseBool(SettingsKeys.suppliersEnabled, false),
      stockReceiptsEnabled: parseBool(SettingsKeys.stockReceiptsEnabled, false),
      priceEditAtSale: parseBool(SettingsKeys.priceEditAtSale, false),
      discountsEnabled: parseBool(SettingsKeys.discountsEnabled, true),
      heldCartsEnabled: parseBool(SettingsKeys.heldCartsEnabled, true),
      allowNegativeStock: parseBool(SettingsKeys.allowNegativeStock, true),
      lowStockAlerts: parseBool(SettingsKeys.lowStockAlerts, true),
      showCostToCashier: parseBool(SettingsKeys.showCostToCashier, false),
      receiptFormat: map[SettingsKeys.receiptFormat] ?? 'thermal80',
      autoLocalBackup: parseBool(SettingsKeys.autoLocalBackup, true),
      blindStockCount: parseBool(SettingsKeys.blindStockCount, true),
      autoLockMinutes: parseInt(SettingsKeys.autoLockMinutes, 5),
      businessDayStartHour: parseInt(SettingsKeys.businessDayStartHour, 0),
      allowCashierQuickAdd: parseBool(SettingsKeys.allowCashierQuickAdd, true),
      maxCashierDiscountPct: parseInt(SettingsKeys.maxCashierDiscountPct, 5),
      shiftDifferenceAlert: parseInt(SettingsKeys.shiftDifferenceAlert, 5000),
      costMethod: map[SettingsKeys.costMethod] ?? 'last',
      scanSound: parseBool(SettingsKeys.scanSound, true),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FeatureFlags &&
          runtimeType == other.runtimeType &&
          mode == other.mode &&
          customersEnabled == other.customersEnabled &&
          creditSalesEnabled == other.creditSalesEnabled &&
          creditLimitPolicy == other.creditLimitPolicy &&
          requireCustomerOnCredit == other.requireCustomerOnCredit &&
          wholesalePriceEnabled == other.wholesalePriceEnabled &&
          defaultPriceTier == other.defaultPriceTier &&
          packagesEnabled == other.packagesEnabled &&
          suppliersEnabled == other.suppliersEnabled &&
          stockReceiptsEnabled == other.stockReceiptsEnabled &&
          priceEditAtSale == other.priceEditAtSale &&
          discountsEnabled == other.discountsEnabled &&
          heldCartsEnabled == other.heldCartsEnabled &&
          allowNegativeStock == other.allowNegativeStock &&
          lowStockAlerts == other.lowStockAlerts &&
          showCostToCashier == other.showCostToCashier &&
          receiptFormat == other.receiptFormat &&
          autoLocalBackup == other.autoLocalBackup &&
          blindStockCount == other.blindStockCount &&
          autoLockMinutes == other.autoLockMinutes &&
          businessDayStartHour == other.businessDayStartHour &&
          allowCashierQuickAdd == other.allowCashierQuickAdd &&
          maxCashierDiscountPct == other.maxCashierDiscountPct &&
          shiftDifferenceAlert == other.shiftDifferenceAlert &&
          costMethod == other.costMethod &&
          scanSound == other.scanSound;

  @override
  int get hashCode => Object.hashAll([
        mode,
        customersEnabled,
        creditSalesEnabled,
        creditLimitPolicy,
        requireCustomerOnCredit,
        wholesalePriceEnabled,
        defaultPriceTier,
        packagesEnabled,
        suppliersEnabled,
        stockReceiptsEnabled,
        priceEditAtSale,
        discountsEnabled,
        heldCartsEnabled,
        allowNegativeStock,
        lowStockAlerts,
        showCostToCashier,
        receiptFormat,
        autoLocalBackup,
        blindStockCount,
        autoLockMinutes,
        businessDayStartHour,
        allowCashierQuickAdd,
        maxCashierDiscountPct,
        shiftDifferenceAlert,
        costMethod,
        scanSound,
      ]);
}

/// Helper that verifies a feature flag before performing an action.
///
/// If [flag] is false, throws a [BusinessRuleException] with key `feature_disabled`.
T requireFlag<T>(
  bool flag,
  String featureKey,
  T Function() action, {
  String? message,
}) {
  if (!flag) {
    throw BusinessRuleException(
      key: 'feature_disabled',
      message: message ?? 'الخاصية غير مفعلة ($featureKey)',
    );
  }
  return action();
}

/// Async helper that verifies a feature flag before performing an action.
Future<T> requireFlagAsync<T>(
  bool flag,
  String featureKey,
  Future<T> Function() action, {
  String? message,
}) async {
  if (!flag) {
    throw BusinessRuleException(
      key: 'feature_disabled',
      message: message ?? 'الخاصية غير مفعلة ($featureKey)',
    );
  }
  return await action();
}
