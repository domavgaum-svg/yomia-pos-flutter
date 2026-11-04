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

  /// No description provided for @dashboardPeriodToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get dashboardPeriodToday;

  /// No description provided for @dashboardPeriodYesterday.
  ///
  /// In ar, this message translates to:
  /// **'أمس'**
  String get dashboardPeriodYesterday;

  /// No description provided for @dashboardPeriodThisWeek.
  ///
  /// In ar, this message translates to:
  /// **'هذا الأسبوع'**
  String get dashboardPeriodThisWeek;

  /// No description provided for @dashboardPeriodThisMonth.
  ///
  /// In ar, this message translates to:
  /// **'هذا الشهر'**
  String get dashboardPeriodThisMonth;

  /// No description provided for @netSales.
  ///
  /// In ar, this message translates to:
  /// **'صافي المبيعات'**
  String get netSales;

  /// No description provided for @invoicesCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد الفواتير'**
  String get invoicesCount;

  /// No description provided for @averageInvoice.
  ///
  /// In ar, this message translates to:
  /// **'متوسط الفاتورة'**
  String get averageInvoice;

  /// No description provided for @approximateProfit.
  ///
  /// In ar, this message translates to:
  /// **'الربح التقريبي'**
  String get approximateProfit;

  /// No description provided for @cashSales.
  ///
  /// In ar, this message translates to:
  /// **'المبيعات النقدية'**
  String get cashSales;

  /// No description provided for @creditSales.
  ///
  /// In ar, this message translates to:
  /// **'المبيعات الآجلة'**
  String get creditSales;

  /// No description provided for @debtCollected.
  ///
  /// In ar, this message translates to:
  /// **'تحصيل مديونيات'**
  String get debtCollected;

  /// No description provided for @expenses.
  ///
  /// In ar, this message translates to:
  /// **'المصروفات'**
  String get expenses;

  /// No description provided for @salesTrend.
  ///
  /// In ar, this message translates to:
  /// **'حركة المبيعات'**
  String get salesTrend;

  /// No description provided for @salesHourlySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'توزيع المبيعات على ساعات اليوم'**
  String get salesHourlySubtitle;

  /// No description provided for @salesDailySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'توزيع المبيعات اليومية خلال الفترة'**
  String get salesDailySubtitle;

  /// No description provided for @noSalesInPeriod.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مبيعات في هذه الفترة'**
  String get noSalesInPeriod;

  /// No description provided for @topSellingProducts.
  ///
  /// In ar, this message translates to:
  /// **'الأصناف الأكثر مبيعاً'**
  String get topSellingProducts;

  /// No description provided for @soldUnitsCount.
  ///
  /// In ar, this message translates to:
  /// **'تم بيع {count} {unit}'**
  String soldUnitsCount(String count, String unit);

  /// No description provided for @noTopProducts.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم تسجيل مبيعات أصناف في هذه الفترة'**
  String get noTopProducts;

  /// No description provided for @periodShifts.
  ///
  /// In ar, this message translates to:
  /// **'الورديات في هذه الفترة'**
  String get periodShifts;

  /// No description provided for @shiftOpenedBy.
  ///
  /// In ar, this message translates to:
  /// **'كاشير: {name}'**
  String shiftOpenedBy(String name);

  /// No description provided for @shiftStatusOpen.
  ///
  /// In ar, this message translates to:
  /// **'مفتوحة'**
  String get shiftStatusOpen;

  /// No description provided for @shiftStatusClosed.
  ///
  /// In ar, this message translates to:
  /// **'مغلقة'**
  String get shiftStatusClosed;

  /// No description provided for @shiftDifferenceExact.
  ///
  /// In ar, this message translates to:
  /// **'مطابق'**
  String get shiftDifferenceExact;

  /// No description provided for @shiftDifferenceShortage.
  ///
  /// In ar, this message translates to:
  /// **'عجز {amount}'**
  String shiftDifferenceShortage(String amount);

  /// No description provided for @shiftDifferenceSurplus.
  ///
  /// In ar, this message translates to:
  /// **'زيادة {amount}'**
  String shiftDifferenceSurplus(String amount);

  /// No description provided for @noShiftsInPeriod.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد ورديات مسجلة في هذه الفترة'**
  String get noShiftsInPeriod;

  /// No description provided for @myShiftTitle.
  ///
  /// In ar, this message translates to:
  /// **'ورديتي'**
  String get myShiftTitle;

  /// No description provided for @myShiftSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ملخص الوردية الحالية وحركة الصندوق'**
  String get myShiftSubtitle;

  /// No description provided for @myShiftNoActive.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد وردية مفتوحة لك حالياً'**
  String get myShiftNoActive;

  /// No description provided for @myShiftOpenCta.
  ///
  /// In ar, this message translates to:
  /// **'فتح وردية جديدة'**
  String get myShiftOpenCta;

  /// No description provided for @myShiftExpectedCash.
  ///
  /// In ar, this message translates to:
  /// **'النقدية المتوقعة بالدرج'**
  String get myShiftExpectedCash;

  /// No description provided for @myShiftSales.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي مبيعات الوردية'**
  String get myShiftSales;

  /// No description provided for @myShiftInvoices.
  ///
  /// In ar, this message translates to:
  /// **'فواتير الوردية'**
  String get myShiftInvoices;

  /// No description provided for @backupReminderBanner.
  ///
  /// In ar, this message translates to:
  /// **'تذكير بالنسخ الاحتياطي: احفظ بياناتك وابعتها لنفسك على واتساب'**
  String get backupReminderBanner;

  /// No description provided for @backupNowCta.
  ///
  /// In ar, this message translates to:
  /// **'نسخ احتياطي الآن'**
  String get backupNowCta;

  /// No description provided for @negativeStockAlert.
  ///
  /// In ar, this message translates to:
  /// **'يوجد {count} منتج برصيد سالب!'**
  String negativeStockAlert(int count);

  /// No description provided for @lowStockAlert.
  ///
  /// In ar, this message translates to:
  /// **'يوجد {count} منتج قارب على النفاد'**
  String lowStockAlert(int count);

  /// No description provided for @viewProductsCta.
  ///
  /// In ar, this message translates to:
  /// **'عرض الأصناف'**
  String get viewProductsCta;

  /// No description provided for @packages.
  ///
  /// In ar, this message translates to:
  /// **'العبوات والكرتونة'**
  String get packages;

  /// No description provided for @addPackage.
  ///
  /// In ar, this message translates to:
  /// **'إضافة عبوة'**
  String get addPackage;

  /// No description provided for @editPackage.
  ///
  /// In ar, this message translates to:
  /// **'تعديل العبوة'**
  String get editPackage;

  /// No description provided for @deletePackage.
  ///
  /// In ar, this message translates to:
  /// **'حذف العبوة'**
  String get deletePackage;

  /// No description provided for @packageName.
  ///
  /// In ar, this message translates to:
  /// **'اسم العبوة'**
  String get packageName;

  /// No description provided for @packageNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: كرتونة 12، دستة، علبة'**
  String get packageNameHint;

  /// No description provided for @packageFactor.
  ///
  /// In ar, this message translates to:
  /// **'العدد بالوحدة الأساسية'**
  String get packageFactor;

  /// No description provided for @packageFactorHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: 12'**
  String get packageFactorHint;

  /// No description provided for @packageSellPrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر بيع العبوة (اختياري)'**
  String get packageSellPrice;

  /// No description provided for @packageWholesalePrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر جملة العبوة (اختياري)'**
  String get packageWholesalePrice;

  /// No description provided for @packageBarcode.
  ///
  /// In ar, this message translates to:
  /// **'باركود العبوة (اختياري)'**
  String get packageBarcode;

  /// No description provided for @autoDerivedPrice.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي من الوحدة الأساسية'**
  String get autoDerivedPrice;

  /// No description provided for @noPackages.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عبوات مسجلة لهذا المنتج'**
  String get noPackages;

  /// No description provided for @selectUnitOrPackage.
  ///
  /// In ar, this message translates to:
  /// **'اختر الوحدة أو العبوة'**
  String get selectUnitOrPackage;

  /// No description provided for @baseUnit.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة الأساسية'**
  String get baseUnit;

  /// No description provided for @wholesaleInvoiceTitle.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة جملة'**
  String get wholesaleInvoiceTitle;

  /// No description provided for @cashCustomer.
  ///
  /// In ar, this message translates to:
  /// **'عميل نقدي'**
  String get cashCustomer;

  /// No description provided for @selectCustomer.
  ///
  /// In ar, this message translates to:
  /// **'اختيار عميل'**
  String get selectCustomer;

  /// No description provided for @customerBalanceLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد الحالي'**
  String get customerBalanceLabel;

  /// No description provided for @previousBalanceLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد السابق'**
  String get previousBalanceLabel;

  /// No description provided for @newBalanceLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد بعد الفاتورة'**
  String get newBalanceLabel;

  /// No description provided for @editLinePriceTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل سعر وخصم الصنف'**
  String get editLinePriceTitle;

  /// No description provided for @invoiceNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات الفاتورة'**
  String get invoiceNotes;

  /// No description provided for @invoiceNotesHint.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات التسليم أو السائق أو العميل...'**
  String get invoiceNotesHint;

  /// No description provided for @saveAndPrintA4.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الفاتورة وعرض A4'**
  String get saveAndPrintA4;

  /// No description provided for @saveInvoiceSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الفاتورة بنجاح'**
  String get saveInvoiceSuccess;

  /// No description provided for @shareA4Pdf.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الفاتورة A4'**
  String get shareA4Pdf;

  /// No description provided for @printA4Pdf.
  ///
  /// In ar, this message translates to:
  /// **'طباعة A4'**
  String get printA4Pdf;

  /// No description provided for @newInvoice.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة جديدة'**
  String get newInvoice;

  /// No description provided for @clearInvoiceConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد مسح جميع الأصناف من الفاتورة؟'**
  String get clearInvoiceConfirm;

  /// No description provided for @noItemsInInvoice.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أصناف بالفاتورة'**
  String get noItemsInInvoice;

  /// No description provided for @addFirstItemHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن صنف أو امسح الباركود لإضافته'**
  String get addFirstItemHint;

  /// No description provided for @priceOverrideNotice.
  ///
  /// In ar, this message translates to:
  /// **'تعديل سعر الوحدة (يتطلب صلاحية)'**
  String get priceOverrideNotice;

  /// No description provided for @suppliersTitle.
  ///
  /// In ar, this message translates to:
  /// **'الموردين'**
  String get suppliersTitle;

  /// No description provided for @addSupplier.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مورد'**
  String get addSupplier;

  /// No description provided for @editSupplier.
  ///
  /// In ar, this message translates to:
  /// **'تعديل مورد'**
  String get editSupplier;

  /// No description provided for @supplierName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المورد'**
  String get supplierName;

  /// No description provided for @supplierPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف'**
  String get supplierPhone;

  /// No description provided for @supplierAddress.
  ///
  /// In ar, this message translates to:
  /// **'العنوان'**
  String get supplierAddress;

  /// No description provided for @supplierNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات'**
  String get supplierNotes;

  /// No description provided for @noSuppliers.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد موردين'**
  String get noSuppliers;

  /// No description provided for @noSuppliersDesc.
  ///
  /// In ar, this message translates to:
  /// **'أضف الموردين لتسجيل أذونات الاستلام ومتابعة المشتريات'**
  String get noSuppliersDesc;

  /// No description provided for @goodsReceiptTitle.
  ///
  /// In ar, this message translates to:
  /// **'استلام بضاعة'**
  String get goodsReceiptTitle;

  /// No description provided for @newGoodsReceipt.
  ///
  /// In ar, this message translates to:
  /// **'إذن استلام جديد'**
  String get newGoodsReceipt;

  /// No description provided for @receiptsListTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل أذونات الاستلام'**
  String get receiptsListTitle;

  /// No description provided for @receiptNumber.
  ///
  /// In ar, this message translates to:
  /// **'رقم الإذن'**
  String get receiptNumber;

  /// No description provided for @receiptDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الاستلام'**
  String get receiptDate;

  /// No description provided for @selectSupplier.
  ///
  /// In ar, this message translates to:
  /// **'اختر المورد'**
  String get selectSupplier;

  /// No description provided for @directReceiptNoSupplier.
  ///
  /// In ar, this message translates to:
  /// **'استلام مباشر (بدون مورد)'**
  String get directReceiptNoSupplier;

  /// No description provided for @addReceiptItem.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صنف للإذن'**
  String get addReceiptItem;

  /// No description provided for @unitCostLabel.
  ///
  /// In ar, this message translates to:
  /// **'سعر التكلفة للوحدة'**
  String get unitCostLabel;

  /// No description provided for @totalReceiptCost.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي تكلفة الإذن'**
  String get totalReceiptCost;

  /// No description provided for @saveGoodsReceipt.
  ///
  /// In ar, this message translates to:
  /// **'حفظ إذن الاستلام'**
  String get saveGoodsReceipt;

  /// No description provided for @receiptSavedSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ إذن الاستلام بنجاح'**
  String get receiptSavedSuccess;

  /// No description provided for @purchaseReturnTitle.
  ///
  /// In ar, this message translates to:
  /// **'مرتجع للمورد'**
  String get purchaseReturnTitle;

  /// No description provided for @returnToSupplier.
  ///
  /// In ar, this message translates to:
  /// **'إرجاع للمورد'**
  String get returnToSupplier;

  /// No description provided for @totalPurchases.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المشتريات'**
  String get totalPurchases;

  /// No description provided for @receiptsCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد الأذونات'**
  String get receiptsCount;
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
