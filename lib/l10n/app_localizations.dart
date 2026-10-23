import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// The name of the app
  ///
  /// In ar, this message translates to:
  /// **'يومية'**
  String get appName;

  /// Brand tagline
  ///
  /// In ar, this message translates to:
  /// **'كل يوم تمام'**
  String get tagline;

  /// No description provided for @navSale.
  ///
  /// In ar, this message translates to:
  /// **'بيع'**
  String get navSale;

  /// No description provided for @navProducts.
  ///
  /// In ar, this message translates to:
  /// **'المنتجات'**
  String get navProducts;

  /// No description provided for @navDashboard.
  ///
  /// In ar, this message translates to:
  /// **'لوحة المتابعة'**
  String get navDashboard;

  /// No description provided for @navMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get navMore;

  /// No description provided for @noOpenShift.
  ///
  /// In ar, this message translates to:
  /// **'مفيش وردية مفتوحة — افتح وردية الأول'**
  String get noOpenShift;

  /// No description provided for @openShift.
  ///
  /// In ar, this message translates to:
  /// **'فتح وردية'**
  String get openShift;

  /// No description provided for @shiftActive.
  ///
  /// In ar, this message translates to:
  /// **'وردية مفتوحة'**
  String get shiftActive;

  /// No description provided for @setupTitle.
  ///
  /// In ar, this message translates to:
  /// **'تهيئة النظام لأول مرة'**
  String get setupTitle;

  /// No description provided for @setupWelcome.
  ///
  /// In ar, this message translates to:
  /// **'مرحباً بك في يومية'**
  String get setupWelcome;

  /// No description provided for @lockTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول / شاشة القفل'**
  String get lockTitle;

  /// No description provided for @enterPin.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الرقم السري'**
  String get enterPin;

  /// No description provided for @currencySymbol.
  ///
  /// In ar, this message translates to:
  /// **'ج.م'**
  String get currencySymbol;

  /// No description provided for @confirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get confirm;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @emptyStateDefaultTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عناصر حالياً'**
  String get emptyStateDefaultTitle;

  /// No description provided for @emptyStateDefaultAction.
  ///
  /// In ar, this message translates to:
  /// **'إضافة جديد'**
  String get emptyStateDefaultAction;

  /// No description provided for @categoriesAndUnits.
  ///
  /// In ar, this message translates to:
  /// **'الأقسام ووحدات القياس'**
  String get categoriesAndUnits;

  /// No description provided for @categories.
  ///
  /// In ar, this message translates to:
  /// **'الأقسام'**
  String get categories;

  /// No description provided for @units.
  ///
  /// In ar, this message translates to:
  /// **'وحدات القياس'**
  String get units;

  /// No description provided for @addCategory.
  ///
  /// In ar, this message translates to:
  /// **'إضافة قسم جديد'**
  String get addCategory;

  /// No description provided for @editCategory.
  ///
  /// In ar, this message translates to:
  /// **'تعديل القسم'**
  String get editCategory;

  /// No description provided for @categoryName.
  ///
  /// In ar, this message translates to:
  /// **'اسم القسم'**
  String get categoryName;

  /// No description provided for @sortOrder.
  ///
  /// In ar, this message translates to:
  /// **'ترتيب العرض'**
  String get sortOrder;

  /// No description provided for @active.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get active;

  /// No description provided for @inactive.
  ///
  /// In ar, this message translates to:
  /// **'معطل'**
  String get inactive;

  /// No description provided for @addUnit.
  ///
  /// In ar, this message translates to:
  /// **'إضافة وحدة جديدة'**
  String get addUnit;

  /// No description provided for @editUnit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل وحدة القياس'**
  String get editUnit;

  /// No description provided for @unitName.
  ///
  /// In ar, this message translates to:
  /// **'اسم وحدة القياس'**
  String get unitName;

  /// No description provided for @allowFraction.
  ///
  /// In ar, this message translates to:
  /// **'السماح بالكسور العشرية'**
  String get allowFraction;

  /// No description provided for @allowFractionDesc.
  ///
  /// In ar, this message translates to:
  /// **'يتيح البيع بالجرام أو الكسر مثل 1.5 كجم أو 0.75 لتر'**
  String get allowFractionDesc;

  /// No description provided for @fractionAllowed.
  ///
  /// In ar, this message translates to:
  /// **'يقبل كسور'**
  String get fractionAllowed;

  /// No description provided for @wholeUnitsOnly.
  ///
  /// In ar, this message translates to:
  /// **'أعداد صحيحة'**
  String get wholeUnitsOnly;

  /// No description provided for @systemUnit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة أساسية'**
  String get systemUnit;

  /// No description provided for @cannotDeleteSystemUnit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة قياس أساسية في النظام لا يمكن حذفها'**
  String get cannotDeleteSystemUnit;

  /// No description provided for @deleteCategoryConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل أنت متأكد من حذف هذا القسم؟'**
  String get deleteCategoryConfirm;

  /// No description provided for @deleteUnitConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل أنت متأكد من حذف وحدة القياس هذه؟'**
  String get deleteUnitConfirm;

  /// No description provided for @noCategories.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أقسام مسجلة'**
  String get noCategories;

  /// No description provided for @noUnits.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد وحدات مسجلة'**
  String get noUnits;

  /// No description provided for @deactivate.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التفعيل'**
  String get deactivate;

  /// No description provided for @activate.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get activate;

  /// No description provided for @edit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get edit;

  /// No description provided for @products.
  ///
  /// In ar, this message translates to:
  /// **'المنتجات'**
  String get products;

  /// No description provided for @addProduct.
  ///
  /// In ar, this message translates to:
  /// **'إضافة منتج جديد'**
  String get addProduct;

  /// No description provided for @editProduct.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المنتج'**
  String get editProduct;

  /// No description provided for @productDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المنتج'**
  String get productDetails;

  /// No description provided for @productName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المنتج'**
  String get productName;

  /// No description provided for @productNameRequired.
  ///
  /// In ar, this message translates to:
  /// **'اسم المنتج مطلوب (1 - 120 حرف)'**
  String get productNameRequired;

  /// No description provided for @category.
  ///
  /// In ar, this message translates to:
  /// **'القسم'**
  String get category;

  /// No description provided for @noCategory.
  ///
  /// In ar, this message translates to:
  /// **'بدون قسم'**
  String get noCategory;

  /// No description provided for @unit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة القياس'**
  String get unit;

  /// No description provided for @costPrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر التكلفة / الشراء'**
  String get costPrice;

  /// No description provided for @sellPrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر البيع'**
  String get sellPrice;

  /// No description provided for @sellPriceRequired.
  ///
  /// In ar, this message translates to:
  /// **'سعر البيع مطلوب ويجب أن يكون 0 أو أكبر'**
  String get sellPriceRequired;

  /// No description provided for @wholesalePrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر الجملة'**
  String get wholesalePrice;

  /// No description provided for @minStock.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأدنى للمخزون (حد الطلب)'**
  String get minStock;

  /// No description provided for @trackStock.
  ///
  /// In ar, this message translates to:
  /// **'تتبع كمية المخزون'**
  String get trackStock;

  /// No description provided for @trackStockDesc.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل حساب الرصيد وحركات الدخول والخروج'**
  String get trackStockDesc;

  /// No description provided for @openingStock.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد الافتتاحي'**
  String get openingStock;

  /// No description provided for @openingStockHint.
  ///
  /// In ar, this message translates to:
  /// **'الكمية المتوفرة حالياً في المحل'**
  String get openingStockHint;

  /// No description provided for @barcodes.
  ///
  /// In ar, this message translates to:
  /// **'الباركودات'**
  String get barcodes;

  /// No description provided for @addBarcode.
  ///
  /// In ar, this message translates to:
  /// **'إضافة باركود'**
  String get addBarcode;

  /// No description provided for @barcodeHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب أو امسح الباركود'**
  String get barcodeHint;

  /// No description provided for @generateInternalBarcode.
  ///
  /// In ar, this message translates to:
  /// **'توليد باركود داخلي'**
  String get generateInternalBarcode;

  /// No description provided for @primaryBarcode.
  ///
  /// In ar, this message translates to:
  /// **'رئيسي'**
  String get primaryBarcode;

  /// No description provided for @setAsPrimary.
  ///
  /// In ar, this message translates to:
  /// **'تعيين كرئيسي'**
  String get setAsPrimary;

  /// No description provided for @removeBarcode.
  ///
  /// In ar, this message translates to:
  /// **'حذف الباركود'**
  String get removeBarcode;

  /// No description provided for @notes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات'**
  String get notes;

  /// No description provided for @priceChangeNotice.
  ///
  /// In ar, this message translates to:
  /// **'سيتم تسجيل تغيير السعر في سجل العمليات'**
  String get priceChangeNotice;

  /// No description provided for @filterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get filterAll;

  /// No description provided for @filterLowStock.
  ///
  /// In ar, this message translates to:
  /// **'نواقص'**
  String get filterLowStock;

  /// No description provided for @filterNegativeStock.
  ///
  /// In ar, this message translates to:
  /// **'بالسالب'**
  String get filterNegativeStock;

  /// No description provided for @filterInactive.
  ///
  /// In ar, this message translates to:
  /// **'معطل'**
  String get filterInactive;

  /// No description provided for @searchProductHint.
  ///
  /// In ar, this message translates to:
  /// **'بحث بالاسم أو الباركود...'**
  String get searchProductHint;

  /// No description provided for @stockNow.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد الحالي'**
  String get stockNow;

  /// No description provided for @noProductsFound.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد منتجات مطابقة للبحث'**
  String get noProductsFound;

  /// No description provided for @noProductsYet.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد منتجات مسجلة حتى الآن'**
  String get noProductsYet;

  /// No description provided for @addNewProductCta.
  ///
  /// In ar, this message translates to:
  /// **'أضف أول منتج للبدء في البيع وإدارة المخزون'**
  String get addNewProductCta;

  /// No description provided for @movementHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل الحركات'**
  String get movementHistory;

  /// No description provided for @noMovementsYet.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد حركات مخزنية مسجلة لهذا المنتج بعد'**
  String get noMovementsYet;

  /// No description provided for @adjustStock.
  ///
  /// In ar, this message translates to:
  /// **'تسوية رصيد'**
  String get adjustStock;

  /// No description provided for @recordDamage.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل تالف'**
  String get recordDamage;

  /// No description provided for @deactivateProductConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد بالتأكيد إلغاء تفعيل هذا المنتج؟'**
  String get deactivateProductConfirm;

  /// No description provided for @activateProductConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد تفعيل هذا المنتج مجدداً؟'**
  String get activateProductConfirm;

  /// No description provided for @duplicateBarcodeError.
  ///
  /// In ar, this message translates to:
  /// **'الباركود مستخدم بالفعل للمنتج: {productName}'**
  String duplicateBarcodeError(String productName);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
