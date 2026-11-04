// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'يومية';

  @override
  String get tagline => 'كل يوم تمام';

  @override
  String get navSale => 'بيع';

  @override
  String get navProducts => 'المنتجات';

  @override
  String get navDashboard => 'لوحة المتابعة';

  @override
  String get navMore => 'المزيد';

  @override
  String get noOpenShift => 'مفيش وردية مفتوحة — افتح وردية الأول';

  @override
  String get openShift => 'فتح وردية';

  @override
  String get shiftActive => 'وردية مفتوحة';

  @override
  String get setupTitle => 'تهيئة النظام لأول مرة';

  @override
  String get setupWelcome => 'مرحباً بك في يومية';

  @override
  String get lockTitle => 'تسجيل الدخول / شاشة القفل';

  @override
  String get enterPin => 'أدخل الرقم السري';

  @override
  String get currencySymbol => 'ج.م';

  @override
  String get confirm => 'تأكيد';

  @override
  String get cancel => 'إلغاء';

  @override
  String get delete => 'حذف';

  @override
  String get save => 'حفظ';

  @override
  String get emptyStateDefaultTitle => 'لا توجد عناصر حالياً';

  @override
  String get emptyStateDefaultAction => 'إضافة جديد';

  @override
  String get categoriesAndUnits => 'الأقسام ووحدات القياس';

  @override
  String get categories => 'الأقسام';

  @override
  String get units => 'وحدات القياس';

  @override
  String get addCategory => 'إضافة قسم جديد';

  @override
  String get editCategory => 'تعديل القسم';

  @override
  String get categoryName => 'اسم القسم';

  @override
  String get sortOrder => 'ترتيب العرض';

  @override
  String get active => 'نشط';

  @override
  String get inactive => 'معطل';

  @override
  String get addUnit => 'إضافة وحدة جديدة';

  @override
  String get editUnit => 'تعديل وحدة القياس';

  @override
  String get unitName => 'اسم وحدة القياس';

  @override
  String get allowFraction => 'السماح بالكسور العشرية';

  @override
  String get allowFractionDesc =>
      'يتيح البيع بالجرام أو الكسر مثل 1.5 كجم أو 0.75 لتر';

  @override
  String get fractionAllowed => 'يقبل كسور';

  @override
  String get wholeUnitsOnly => 'أعداد صحيحة';

  @override
  String get systemUnit => 'وحدة أساسية';

  @override
  String get cannotDeleteSystemUnit =>
      'وحدة قياس أساسية في النظام لا يمكن حذفها';

  @override
  String get deleteCategoryConfirm => 'هل أنت متأكد من حذف هذا القسم؟';

  @override
  String get deleteUnitConfirm => 'هل أنت متأكد من حذف وحدة القياس هذه؟';

  @override
  String get noCategories => 'لا توجد أقسام مسجلة';

  @override
  String get noUnits => 'لا توجد وحدات مسجلة';

  @override
  String get deactivate => 'إلغاء التفعيل';

  @override
  String get activate => 'تفعيل';

  @override
  String get edit => 'تعديل';

  @override
  String get products => 'المنتجات';

  @override
  String get addProduct => 'إضافة منتج جديد';

  @override
  String get editProduct => 'تعديل المنتج';

  @override
  String get productDetails => 'تفاصيل المنتج';

  @override
  String get productName => 'اسم المنتج';

  @override
  String get productNameRequired => 'اسم المنتج مطلوب (1 - 120 حرف)';

  @override
  String get category => 'القسم';

  @override
  String get noCategory => 'بدون قسم';

  @override
  String get unit => 'وحدة القياس';

  @override
  String get costPrice => 'سعر التكلفة / الشراء';

  @override
  String get sellPrice => 'سعر البيع';

  @override
  String get sellPriceRequired => 'سعر البيع مطلوب ويجب أن يكون 0 أو أكبر';

  @override
  String get wholesalePrice => 'سعر الجملة';

  @override
  String get minStock => 'الحد الأدنى للمخزون (حد الطلب)';

  @override
  String get trackStock => 'تتبع كمية المخزون';

  @override
  String get trackStockDesc => 'تفعيل حساب الرصيد وحركات الدخول والخروج';

  @override
  String get openingStock => 'الرصيد الافتتاحي';

  @override
  String get openingStockHint => 'الكمية المتوفرة حالياً في المحل';

  @override
  String get barcodes => 'الباركودات';

  @override
  String get addBarcode => 'إضافة باركود';

  @override
  String get barcodeHint => 'اكتب أو امسح الباركود';

  @override
  String get generateInternalBarcode => 'توليد باركود داخلي';

  @override
  String get primaryBarcode => 'رئيسي';

  @override
  String get setAsPrimary => 'تعيين كرئيسي';

  @override
  String get removeBarcode => 'حذف الباركود';

  @override
  String get notes => 'ملاحظات';

  @override
  String get priceChangeNotice => 'سيتم تسجيل تغيير السعر في سجل العمليات';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterLowStock => 'نواقص';

  @override
  String get filterNegativeStock => 'بالسالب';

  @override
  String get filterInactive => 'معطل';

  @override
  String get searchProductHint => 'بحث بالاسم أو الباركود...';

  @override
  String get stockNow => 'الرصيد الحالي';

  @override
  String get noProductsFound => 'لا توجد منتجات مطابقة للبحث';

  @override
  String get noProductsYet => 'لا توجد منتجات مسجلة حتى الآن';

  @override
  String get addNewProductCta => 'أضف أول منتج للبدء في البيع وإدارة المخزون';

  @override
  String get movementHistory => 'سجل الحركات';

  @override
  String get noMovementsYet => 'لا توجد حركات مخزنية مسجلة لهذا المنتج بعد';

  @override
  String get adjustStock => 'تسوية رصيد';

  @override
  String get recordDamage => 'تسجيل تالف';

  @override
  String get deactivateProductConfirm =>
      'هل تريد بالتأكيد إلغاء تفعيل هذا المنتج؟';

  @override
  String get activateProductConfirm => 'هل تريد تفعيل هذا المنتج مجدداً؟';

  @override
  String duplicateBarcodeError(String productName) {
    return 'الباركود مستخدم بالفعل للمنتج: $productName';
  }

  @override
  String get dashboardPeriodToday => 'اليوم';

  @override
  String get dashboardPeriodYesterday => 'أمس';

  @override
  String get dashboardPeriodThisWeek => 'هذا الأسبوع';

  @override
  String get dashboardPeriodThisMonth => 'هذا الشهر';

  @override
  String get netSales => 'صافي المبيعات';

  @override
  String get invoicesCount => 'عدد الفواتير';

  @override
  String get averageInvoice => 'متوسط الفاتورة';

  @override
  String get approximateProfit => 'الربح التقريبي';

  @override
  String get cashSales => 'المبيعات النقدية';

  @override
  String get creditSales => 'المبيعات الآجلة';

  @override
  String get debtCollected => 'تحصيل مديونيات';

  @override
  String get expenses => 'المصروفات';

  @override
  String get salesTrend => 'حركة المبيعات';

  @override
  String get salesHourlySubtitle => 'توزيع المبيعات على ساعات اليوم';

  @override
  String get salesDailySubtitle => 'توزيع المبيعات اليومية خلال الفترة';

  @override
  String get noSalesInPeriod => 'لا توجد مبيعات في هذه الفترة';

  @override
  String get topSellingProducts => 'الأصناف الأكثر مبيعاً';

  @override
  String soldUnitsCount(String count, String unit) {
    return 'تم بيع $count $unit';
  }

  @override
  String get noTopProducts => 'لم يتم تسجيل مبيعات أصناف في هذه الفترة';

  @override
  String get periodShifts => 'الورديات في هذه الفترة';

  @override
  String shiftOpenedBy(String name) {
    return 'كاشير: $name';
  }

  @override
  String get shiftStatusOpen => 'مفتوحة';

  @override
  String get shiftStatusClosed => 'مغلقة';

  @override
  String get shiftDifferenceExact => 'مطابق';

  @override
  String shiftDifferenceShortage(String amount) {
    return 'عجز $amount';
  }

  @override
  String shiftDifferenceSurplus(String amount) {
    return 'زيادة $amount';
  }

  @override
  String get noShiftsInPeriod => 'لا توجد ورديات مسجلة في هذه الفترة';

  @override
  String get myShiftTitle => 'ورديتي';

  @override
  String get myShiftSubtitle => 'ملخص الوردية الحالية وحركة الصندوق';

  @override
  String get myShiftNoActive => 'لا توجد وردية مفتوحة لك حالياً';

  @override
  String get myShiftOpenCta => 'فتح وردية جديدة';

  @override
  String get myShiftExpectedCash => 'النقدية المتوقعة بالدرج';

  @override
  String get myShiftSales => 'إجمالي مبيعات الوردية';

  @override
  String get myShiftInvoices => 'فواتير الوردية';

  @override
  String get backupReminderBanner =>
      'تذكير بالنسخ الاحتياطي: احفظ بياناتك وابعتها لنفسك على واتساب';

  @override
  String get backupNowCta => 'نسخ احتياطي الآن';

  @override
  String negativeStockAlert(int count) {
    return 'يوجد $count منتج برصيد سالب!';
  }

  @override
  String lowStockAlert(int count) {
    return 'يوجد $count منتج قارب على النفاد';
  }

  @override
  String get viewProductsCta => 'عرض الأصناف';

  @override
  String get packages => 'العبوات والكرتونة';

  @override
  String get addPackage => 'إضافة عبوة';

  @override
  String get editPackage => 'تعديل العبوة';

  @override
  String get deletePackage => 'حذف العبوة';

  @override
  String get packageName => 'اسم العبوة';

  @override
  String get packageNameHint => 'مثال: كرتونة 12، دستة، علبة';

  @override
  String get packageFactor => 'العدد بالوحدة الأساسية';

  @override
  String get packageFactorHint => 'مثال: 12';

  @override
  String get packageSellPrice => 'سعر بيع العبوة (اختياري)';

  @override
  String get packageWholesalePrice => 'سعر جملة العبوة (اختياري)';

  @override
  String get packageBarcode => 'باركود العبوة (اختياري)';

  @override
  String get autoDerivedPrice => 'تلقائي من الوحدة الأساسية';

  @override
  String get noPackages => 'لا توجد عبوات مسجلة لهذا المنتج';

  @override
  String get selectUnitOrPackage => 'اختر الوحدة أو العبوة';

  @override
  String get baseUnit => 'الوحدة الأساسية';

  @override
  String get wholesaleInvoiceTitle => 'فاتورة جملة';

  @override
  String get cashCustomer => 'عميل نقدي';

  @override
  String get selectCustomer => 'اختيار عميل';

  @override
  String get customerBalanceLabel => 'الرصيد الحالي';

  @override
  String get previousBalanceLabel => 'الرصيد السابق';

  @override
  String get newBalanceLabel => 'الرصيد بعد الفاتورة';

  @override
  String get editLinePriceTitle => 'تعديل سعر وخصم الصنف';

  @override
  String get invoiceNotes => 'ملاحظات الفاتورة';

  @override
  String get invoiceNotesHint => 'ملاحظات التسليم أو السائق أو العميل...';

  @override
  String get saveAndPrintA4 => 'حفظ الفاتورة وعرض A4';

  @override
  String get saveInvoiceSuccess => 'تم حفظ الفاتورة بنجاح';

  @override
  String get shareA4Pdf => 'مشاركة الفاتورة A4';

  @override
  String get printA4Pdf => 'طباعة A4';

  @override
  String get newInvoice => 'فاتورة جديدة';

  @override
  String get clearInvoiceConfirm => 'هل تريد مسح جميع الأصناف من الفاتورة؟';

  @override
  String get noItemsInInvoice => 'لا توجد أصناف بالفاتورة';

  @override
  String get addFirstItemHint => 'ابحث عن صنف أو امسح الباركود لإضافته';

  @override
  String get priceOverrideNotice => 'تعديل سعر الوحدة (يتطلب صلاحية)';

  @override
  String get suppliersTitle => 'الموردين';

  @override
  String get addSupplier => 'إضافة مورد';

  @override
  String get editSupplier => 'تعديل مورد';

  @override
  String get supplierName => 'اسم المورد';

  @override
  String get supplierPhone => 'رقم الهاتف';

  @override
  String get supplierAddress => 'العنوان';

  @override
  String get supplierNotes => 'ملاحظات';

  @override
  String get noSuppliers => 'لا يوجد موردين';

  @override
  String get noSuppliersDesc =>
      'أضف الموردين لتسجيل أذونات الاستلام ومتابعة المشتريات';

  @override
  String get goodsReceiptTitle => 'استلام بضاعة';

  @override
  String get newGoodsReceipt => 'إذن استلام جديد';

  @override
  String get receiptsListTitle => 'سجل أذونات الاستلام';

  @override
  String get receiptNumber => 'رقم الإذن';

  @override
  String get receiptDate => 'تاريخ الاستلام';

  @override
  String get selectSupplier => 'اختر المورد';

  @override
  String get directReceiptNoSupplier => 'استلام مباشر (بدون مورد)';

  @override
  String get addReceiptItem => 'إضافة صنف للإذن';

  @override
  String get unitCostLabel => 'سعر التكلفة للوحدة';

  @override
  String get totalReceiptCost => 'إجمالي تكلفة الإذن';

  @override
  String get saveGoodsReceipt => 'حفظ إذن الاستلام';

  @override
  String get receiptSavedSuccess => 'تم حفظ إذن الاستلام بنجاح';

  @override
  String get purchaseReturnTitle => 'مرتجع للمورد';

  @override
  String get returnToSupplier => 'إرجاع للمورد';

  @override
  String get totalPurchases => 'إجمالي المشتريات';

  @override
  String get receiptsCount => 'عدد الأذونات';
}
