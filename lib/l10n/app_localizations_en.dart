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
}
