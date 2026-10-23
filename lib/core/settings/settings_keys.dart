enum AppMode {
  retail,
  wholesale;

  static AppMode fromString(String? value) {
    if (value == 'wholesale') {
      return AppMode.wholesale;
    }
    return AppMode.retail;
  }
}

abstract final class SettingsKeys {
  // General & Business Metadata
  static const String mode = 'mode';
  static const String businessName = 'business_name';
  static const String businessPhone = 'business_phone';
  static const String businessAddress = 'business_address';
  static const String receiptFooter = 'receipt_footer';
  static const String receiptBrandFooter = 'receipt_brand_footer';
  static const String deviceCode = 'device_code';
  static const String invoicePrefix = 'invoice_prefix';
  static const String lastBackupAt = 'last_backup_at';
  static const String schemaFrozen = 'schema_frozen';
  static const String setupCompleted = 'setup_completed';
  static const String currency = 'currency';
  static const String language = 'language';
  static const String recoveryCodeHash = 'recovery_code_hash';
  static const String recoveryCodeSalt = 'recovery_code_salt';
  static const String lastInvoiceAt = 'last_invoice_at';

  // Operational Rules
  static const String maxCashierDiscountPct = 'max_cashier_discount_pct';
  static const String shiftDifferenceAlert = 'shift_difference_alert';
  static const String costMethod = 'cost_method';
  static const String scanSound = 'scan_sound';
  static const String allowCashierQuickAdd = 'allow_cashier_quick_add';

  // Feature Flags (docs/00 §5)
  static const String customersEnabled = 'customers_enabled';
  static const String creditSalesEnabled = 'credit_sales_enabled';
  static const String creditLimitPolicy = 'credit_limit_policy';
  static const String requireCustomerOnCredit = 'require_customer_on_credit';
  static const String wholesalePriceEnabled = 'wholesale_price_enabled';
  static const String defaultPriceTier = 'default_price_tier';
  static const String packagesEnabled = 'packages_enabled';
  static const String suppliersEnabled = 'suppliers_enabled';
  static const String stockReceiptsEnabled = 'stock_receipts_enabled';
  static const String priceEditAtSale = 'price_edit_at_sale';
  static const String discountsEnabled = 'discounts_enabled';
  static const String heldCartsEnabled = 'held_carts_enabled';
  static const String allowNegativeStock = 'allow_negative_stock';
  static const String lowStockAlerts = 'low_stock_alerts';
  static const String showCostToCashier = 'show_cost_to_cashier';
  static const String receiptFormat = 'receipt_format';
  static const String autoLocalBackup = 'auto_local_backup';
  static const String blindStockCount = 'blind_stock_count';
  static const String autoLockMinutes = 'auto_lock_minutes';
  static const String businessDayStartHour = 'business_day_start_hour';
}
