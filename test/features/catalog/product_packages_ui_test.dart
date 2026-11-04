import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/feature_flags.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/product_detail_sheet.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/product_form_sheet.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

class FakeCurrentUserNotifier extends CurrentUserNotifier {
  FakeCurrentUserNotifier(this._user);
  final User? _user;

  @override
  User? build() => _user;
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late User ownerUser;
  late Unit testUnit;
  late Category testCategory;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 10, 0, 0));

    final userId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'owner-uuid',
            name: 'أحمد صاحب المحل',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3]),
            pinSalt: Uint8List.fromList([4, 5, 6]),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(userId))).getSingle();
    testUnit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();
    testCategory = await (db.select(db.categories)..where((c) => c.name.equals('عام'))).getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp({
    required Widget child,
    required bool packagesEnabled,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(ownerUser)),
        currentFeatureFlagsProvider.overrideWithValue(
          FeatureFlags.fromMap({
            SettingsKeys.mode: packagesEnabled ? 'wholesale' : 'retail',
            SettingsKeys.packagesEnabled: packagesEnabled ? '1' : '0',
          }),
        ),
        activeCategoriesStreamProvider.overrideWith(
          (ref) => Stream.value([testCategory]),
        ),
        allUnitsStreamProvider.overrideWith(
          (ref) => Stream.value([testUnit]),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ar'), Locale('en')],
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('ProductFormSheet shows packages section when packagesEnabled is true', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      buildTestApp(
        packagesEnabled: true,
        child: const ProductFormSheet(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify packages section title is shown
    expect(find.text('العبوات والكرتونة'), findsOneWidget);
    expect(find.text('إضافة عبوة'), findsOneWidget);
    expect(find.text('لا توجد عبوات مسجلة لهذا المنتج'), findsOneWidget);

    // Tap 'إضافة عبوة' button
    await tester.tap(find.text('إضافة عبوة'));
    await tester.pumpAndSettle();

    // Verify dialog appears
    expect(find.byType(AlertDialog), findsOneWidget);

    // Enter package name and factor
    final textFields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(textFields.at(0), 'كرتونة 12');
    await tester.enterText(textFields.at(1), '12');
    await tester.enterText(textFields.at(2), '90.00');

    // Tap save in dialog
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();

    // Dialog closed and new package tile rendered
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('كرتونة 12'), findsOneWidget);
    expect(find.textContaining('التحويل: 12 قطعة'), findsOneWidget);

    // Clean teardown
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('ProductFormSheet hides packages section when packagesEnabled is false', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      buildTestApp(
        packagesEnabled: false,
        child: const ProductFormSheet(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('العبوات والكرتونة'), findsNothing);
    expect(find.text('إضافة عبوة'), findsNothing);

    // Clean teardown
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('ProductDetailSheet displays packages list when product has packages', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final product = Product(
      id: 99,
      uuid: 'p-99',
      name: 'شاي ممتاز',
      nameSearch: 'شاي ممتاز',
      unitId: testUnit.id,
      costPrice: 500,
      sellPrice: 800,
      minStockMilli: 0,
      trackStock: true,
      isActive: true,
      createdAt: clock.now(),
      updatedAt: clock.now(),
    );

    const package = ProductPackage(
      id: 201,
      productId: 99,
      name: 'كرتونة 24 علبة',
      factorMilli: 24000,
      sellPrice: 19000,
      wholesalePrice: 18000,
      isActive: true,
    );

    final productWithDetails = ProductWithDetails(
      product: product,
      unit: testUnit,
      packages: const [package],
      stockMilli: 100000,
    );

    await tester.pumpWidget(
      buildTestApp(
        packagesEnabled: true,
        child: ProductDetailSheet(productWithDetails: productWithDetails),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('العبوات والكرتونة'), findsOneWidget);
    expect(find.text('كرتونة 24 علبة'), findsOneWidget);
    expect(find.textContaining('التحويل: 24 قطعة'), findsOneWidget);

    // Clean teardown
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
