abstract final class AuditActions {
  static const String shiftOpen = 'shift.open';
  static const String shiftClose = 'shift.close';
  static const String invoiceCreate = 'invoice.create';
  static const String invoiceVoid = 'invoice.void';
  static const String invoiceReturn = 'invoice.return';
  static const String productCreate = 'product.create';
  static const String productUpdate = 'product.update';
  static const String productPriceChange = 'product.price_change';
  static const String userCreate = 'user.create';
  static const String userUpdate = 'user.update';
  static const String userDeactivate = 'user.deactivate';
  static const String userActivate = 'user.activate';
  static const String userPinChange = 'user.pin_change';
  static const String authLogin = 'auth.login';
  static const String authLogout = 'auth.logout';
  static const String authLockout = 'auth.lockout';
  static const String authRecoveryReset = 'auth.recovery_reset';
  static const String customerPayment = 'customer.payment';
  static const String customerAdjustment = 'customer.adjustment';
  static const String stockReceipt = 'stock.receipt';
  static const String stockCountConfirm = 'stock.count_confirm';
  static const String backupCreate = 'backup.create';
  static const String backupRestore = 'backup.restore';
  static const String settingsUpdate = 'settings.update';
}
