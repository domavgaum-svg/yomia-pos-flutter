// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Yomia';

  @override
  String get tagline => 'Every day in order';

  @override
  String get navSale => 'Sale';

  @override
  String get navProducts => 'Products';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navMore => 'More';

  @override
  String get noOpenShift => 'No open shift — Open a shift first';

  @override
  String get openShift => 'Open shift';

  @override
  String get shiftActive => 'Active shift';

  @override
  String get setupTitle => 'First-run setup';

  @override
  String get setupWelcome => 'Welcome to Yomia';

  @override
  String get lockTitle => 'Login / Lock screen';

  @override
  String get enterPin => 'Enter PIN';

  @override
  String get currencySymbol => 'EGP';

  @override
  String get confirm => 'Confirm';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get emptyStateDefaultTitle => 'No items yet';

  @override
  String get emptyStateDefaultAction => 'Add new';

  @override
  String get categoriesAndUnits => 'Categories & Units';

  @override
  String get categories => 'Categories';

  @override
  String get units => 'Units';

  @override
  String get addCategory => 'Add Category';

  @override
  String get editCategory => 'Edit Category';

  @override
  String get categoryName => 'Category Name';

  @override
  String get sortOrder => 'Sort Order';

  @override
  String get active => 'Active';

  @override
  String get inactive => 'Inactive';

  @override
  String get addUnit => 'Add Unit';

  @override
  String get editUnit => 'Edit Unit';

  @override
  String get unitName => 'Unit Name';

  @override
  String get allowFraction => 'Allow Decimals';

  @override
  String get allowFractionDesc =>
      'Allows selling fractional quantities like 1.5 kg or 0.75 L';

  @override
  String get fractionAllowed => 'Allows fractions';

  @override
  String get wholeUnitsOnly => 'Whole units';

  @override
  String get systemUnit => 'System unit';

  @override
  String get cannotDeleteSystemUnit => 'System unit cannot be deleted';

  @override
  String get deleteCategoryConfirm =>
      'Are you sure you want to delete this category?';

  @override
  String get deleteUnitConfirm => 'Are you sure you want to delete this unit?';

  @override
  String get noCategories => 'No categories registered';

  @override
  String get noUnits => 'No units registered';

  @override
  String get deactivate => 'Deactivate';

  @override
  String get activate => 'Activate';

  @override
  String get edit => 'Edit';

  @override
  String get products => 'Products';

  @override
  String get addProduct => 'Add Product';

  @override
  String get editProduct => 'Edit Product';

  @override
  String get productDetails => 'Product Details';

  @override
  String get productName => 'Product Name';

  @override
  String get productNameRequired => 'Product name is required (1-120 chars)';

  @override
  String get category => 'Category';

  @override
  String get noCategory => 'No category';

  @override
  String get unit => 'Unit';

  @override
  String get costPrice => 'Cost Price';

  @override
  String get sellPrice => 'Sell Price';

  @override
  String get sellPriceRequired => 'Sell price is required and must be >= 0';

  @override
  String get wholesalePrice => 'Wholesale Price';

  @override
  String get minStock => 'Min Stock';

  @override
  String get trackStock => 'Track Stock';

  @override
  String get trackStockDesc => 'Enable inventory tracking and stock movements';

  @override
  String get openingStock => 'Opening Stock';

  @override
  String get openingStockHint => 'Current quantity in store';

  @override
  String get barcodes => 'Barcodes';

  @override
  String get addBarcode => 'Add Barcode';

  @override
  String get barcodeHint => 'Type or scan barcode';

  @override
  String get generateInternalBarcode => 'Generate Internal Barcode';

  @override
  String get primaryBarcode => 'Primary';

  @override
  String get setAsPrimary => 'Set as Primary';

  @override
  String get removeBarcode => 'Remove Barcode';

  @override
  String get notes => 'Notes';

  @override
  String get priceChangeNotice => 'Price change will be logged in audit trail';

  @override
  String get filterAll => 'All';

  @override
  String get filterLowStock => 'Low Stock';

  @override
  String get filterNegativeStock => 'Negative Stock';

  @override
  String get filterInactive => 'Inactive';

  @override
  String get searchProductHint => 'Search by name or barcode...';

  @override
  String get stockNow => 'Current Stock';

  @override
  String get noProductsFound => 'No products match your search';

  @override
  String get noProductsYet => 'No products registered yet';

  @override
  String get addNewProductCta => 'Add your first product to start selling';

  @override
  String get movementHistory => 'Movement History';

  @override
  String get noMovementsYet =>
      'No stock movements recorded for this product yet';

  @override
  String get adjustStock => 'Adjust Stock';

  @override
  String get recordDamage => 'Record Damage';

  @override
  String get deactivateProductConfirm =>
      'Are you sure you want to deactivate this product?';

  @override
  String get activateProductConfirm =>
      'Do you want to re-activate this product?';

  @override
  String duplicateBarcodeError(String productName) {
    return 'Barcode already in use by: $productName';
  }

  @override
  String get dashboardPeriodToday => 'Today';

  @override
  String get dashboardPeriodYesterday => 'Yesterday';

  @override
  String get dashboardPeriodThisWeek => 'This Week';

  @override
  String get dashboardPeriodThisMonth => 'This Month';

  @override
  String get netSales => 'Net Sales';

  @override
  String get invoicesCount => 'Invoices Count';

  @override
  String get averageInvoice => 'Average Invoice';

  @override
  String get approximateProfit => 'Estimated Profit';

  @override
  String get cashSales => 'Cash Sales';

  @override
  String get creditSales => 'Credit Sales';

  @override
  String get debtCollected => 'Debt Collected';

  @override
  String get expenses => 'Expenses';

  @override
  String get salesTrend => 'Sales Trend';

  @override
  String get salesHourlySubtitle => 'Sales distribution by hour';

  @override
  String get salesDailySubtitle => 'Daily sales distribution over period';

  @override
  String get noSalesInPeriod => 'No sales recorded in this period';

  @override
  String get topSellingProducts => 'Top Selling Products';

  @override
  String soldUnitsCount(String count, String unit) {
    return 'Sold $count $unit';
  }

  @override
  String get noTopProducts => 'No product sales in this period';

  @override
  String get periodShifts => 'Shifts in this period';

  @override
  String shiftOpenedBy(String name) {
    return 'Cashier: $name';
  }

  @override
  String get shiftStatusOpen => 'Open';

  @override
  String get shiftStatusClosed => 'Closed';

  @override
  String get shiftDifferenceExact => 'Exact';

  @override
  String shiftDifferenceShortage(String amount) {
    return 'Shortage $amount';
  }

  @override
  String shiftDifferenceSurplus(String amount) {
    return 'Surplus $amount';
  }

  @override
  String get noShiftsInPeriod => 'No shifts recorded in this period';

  @override
  String get myShiftTitle => 'My Shift';

  @override
  String get myShiftSubtitle => 'Current shift summary & cash drawer';

  @override
  String get myShiftNoActive => 'No active shift open for you right now';

  @override
  String get myShiftOpenCta => 'Open New Shift';

  @override
  String get myShiftExpectedCash => 'Expected Cash in Drawer';

  @override
  String get myShiftSales => 'Shift Total Sales';

  @override
  String get myShiftInvoices => 'Shift Invoices';

  @override
  String get backupReminderBanner =>
      'Backup reminder: save your data and send it to yourself on WhatsApp';

  @override
  String get backupNowCta => 'Backup Now';

  @override
  String negativeStockAlert(int count) {
    return 'There are $count products with negative stock!';
  }

  @override
  String lowStockAlert(int count) {
    return 'There are $count products running low on stock';
  }

  @override
  String get viewProductsCta => 'View Products';

  @override
  String get packages => 'Packages & Cartons';

  @override
  String get addPackage => 'Add Package';

  @override
  String get editPackage => 'Edit Package';

  @override
  String get deletePackage => 'Delete Package';

  @override
  String get packageName => 'Package Name';

  @override
  String get packageNameHint => 'e.g. Carton 12, Dozen, Pack';

  @override
  String get packageFactor => 'Quantity in Base Units';

  @override
  String get packageFactorHint => 'e.g. 12';

  @override
  String get packageSellPrice => 'Package Sell Price (Optional)';

  @override
  String get packageWholesalePrice => 'Package Wholesale Price (Optional)';

  @override
  String get packageBarcode => 'Package Barcode (Optional)';

  @override
  String get autoDerivedPrice => 'Auto-derived from base unit';

  @override
  String get noPackages => 'No packages defined for this product';

  @override
  String get selectUnitOrPackage => 'Select Unit or Package';

  @override
  String get baseUnit => 'Base Unit';

  @override
  String get wholesaleInvoiceTitle => 'Wholesale Invoice';

  @override
  String get cashCustomer => 'Cash Customer';

  @override
  String get selectCustomer => 'Select Customer';

  @override
  String get customerBalanceLabel => 'Current Balance';

  @override
  String get previousBalanceLabel => 'Previous Balance';

  @override
  String get newBalanceLabel => 'New Balance';

  @override
  String get editLinePriceTitle => 'Edit Line Price & Discount';

  @override
  String get invoiceNotes => 'Invoice Notes';

  @override
  String get invoiceNotesHint => 'Delivery notes, driver, or customer notes...';

  @override
  String get saveAndPrintA4 => 'Save Invoice & View A4';

  @override
  String get saveInvoiceSuccess => 'Invoice saved successfully';

  @override
  String get shareA4Pdf => 'Share A4 Invoice';

  @override
  String get printA4Pdf => 'Print A4';

  @override
  String get newInvoice => 'New Invoice';

  @override
  String get clearInvoiceConfirm => 'Clear all items from the invoice?';

  @override
  String get noItemsInInvoice => 'No items in this invoice';

  @override
  String get addFirstItemHint => 'Search for a product or scan barcode to add';

  @override
  String get priceOverrideNotice => 'Price override (requires permission)';

  @override
  String get suppliersTitle => 'Suppliers';

  @override
  String get addSupplier => 'Add Supplier';

  @override
  String get editSupplier => 'Edit Supplier';

  @override
  String get supplierName => 'Supplier Name';

  @override
  String get supplierPhone => 'Phone Number';

  @override
  String get supplierAddress => 'Address';

  @override
  String get supplierNotes => 'Notes';

  @override
  String get noSuppliers => 'No Suppliers';

  @override
  String get noSuppliersDesc =>
      'Add suppliers to track goods receipts and purchases';

  @override
  String get goodsReceiptTitle => 'Goods Receipt';

  @override
  String get newGoodsReceipt => 'New Goods Receipt';

  @override
  String get receiptsListTitle => 'Goods Receipts Log';

  @override
  String get receiptNumber => 'Receipt Number';

  @override
  String get receiptDate => 'Receipt Date';

  @override
  String get selectSupplier => 'Select Supplier';

  @override
  String get directReceiptNoSupplier => 'Direct Receipt (No Supplier)';

  @override
  String get addReceiptItem => 'Add Receipt Item';

  @override
  String get unitCostLabel => 'Unit Cost';

  @override
  String get totalReceiptCost => 'Total Receipt Cost';

  @override
  String get saveGoodsReceipt => 'Save Goods Receipt';

  @override
  String get receiptSavedSuccess => 'Goods receipt saved successfully';

  @override
  String get purchaseReturnTitle => 'Purchase Return';

  @override
  String get returnToSupplier => 'Return to Supplier';

  @override
  String get totalPurchases => 'Total Purchases';

  @override
  String get receiptsCount => 'Receipts Count';
}
