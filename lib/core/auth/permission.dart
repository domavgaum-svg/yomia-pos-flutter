/// Permissions per docs/03_BUSINESS_RULES.md §3.
enum Permission {
  /// Open/close shift, record cash movements (cashier, manager, owner)
  shiftManage,

  /// Create sale invoice (cashier, manager, owner)
  saleCreate,

  /// View own invoices in current shift (cashier, manager, owner)
  viewOwnInvoices,

  /// View all invoices & history (manager, owner)
  viewAllInvoices,

  /// Apply discount up to max_cashier_discount_pct (cashier, manager, owner)
  applyDiscountCashier,

  /// Apply unlimited discount (manager, owner)
  applyDiscountUnlimited,

  /// Edit unit price at sale (manager, owner)
  editUnitPriceSale,

  /// Void invoice during open shift (manager, owner)
  voidInvoice,

  /// Create return invoice (manager, owner)
  createReturn,

  /// Manage products, categories, barcodes (manager, owner)
  manageCatalog,

  /// See cost prices and profit (manager, owner; cashier only if showCostToCashier flag is on)
  viewCostPricesProfit,

  /// Stock adjustments, damage movements (manager, owner)
  stockAdjustmentsDamage,

  /// Start stock count (manager, owner)
  startStockCount,

  /// Confirm stock count (manager, owner)
  confirmStockCount,

  /// View and create customers (cashier, manager, owner)
  viewCreateCustomers,

  /// Edit customer info & credit limit (manager, owner)
  editCustomerCreditLimit,

  /// Record customer payment (سداد) (cashier, manager, owner)
  recordCustomerPayment,

  /// Dashboard & business reports (manager, owner)
  viewDashboardReports,

  /// Create database backup (manager, owner)
  backupData,

  /// Restore database backup (owner only)
  restoreData,

  /// Manage users, business settings, feature flags (owner only)
  manageUsersSettingsFlags,

  /// View audit log (manager read, owner read)
  viewAuditLog,
}
