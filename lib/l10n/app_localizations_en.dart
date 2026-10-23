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
}
