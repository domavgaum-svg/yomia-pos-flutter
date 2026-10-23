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
}
