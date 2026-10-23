import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/presentation/products_list_screen.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/product_detail_sheet.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/product_form_sheet.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/product_tile.dart';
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

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));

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
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestWidget() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(ownerUser)),
      ],
      child: const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: [Locale('ar')],
        locale: Locale('ar'),
        home: ProductsListScreen(),
      ),
    );
  }

  testWidgets('ProductsListScreen displays empty state when catalog is empty', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('المنتجات'), findsOneWidget);
    expect(find.text('لا توجد منتجات مسجلة حتى الآن'), findsOneWidget);
    expect(find.text('إضافة منتج جديد'), findsWidgets);

    // Clean teardown
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('Create product flow and detail sheet view', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    // Tap on FAB to add product
    final fab = find.widgetWithText(FloatingActionButton, 'إضافة منتج جديد');
    expect(fab, findsOneWidget);
    await tester.tap(fab);
    await tester.pumpAndSettle();

    // Verify ProductFormSheet opened
    expect(find.byType(ProductFormSheet), findsOneWidget);
    expect(find.text('إضافة منتج جديد'), findsWidgets);

    // Enter product name
    final nameField = find.widgetWithText(TextFormField, 'اسم المنتج *');
    expect(nameField, findsOneWidget);
    await tester.enterText(nameField, 'جبنة بيضاء دومتي 500 جم');

    // Enter sell price
    final sellPriceField = find.widgetWithText(TextFormField, 'سعر البيع *');
    expect(sellPriceField, findsOneWidget);
    await tester.enterText(sellPriceField, '35.50');

    // Enter barcode
    final barcodeField = find.byType(TextField);
    await tester.enterText(barcodeField.last, '6221111222333');
    await tester.tap(find.text('إضافة باركود'));
    await tester.pumpAndSettle();

    // Enter opening stock
    final openingStockField = find.widgetWithText(TextFormField, 'الرصيد الافتتاحي');
    expect(openingStockField, findsOneWidget);
    await tester.enterText(openingStockField, '15');

    // Save
    final saveButton = find.widgetWithText(ElevatedButton, 'حفظ');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    // Form sheet should close and list should render the product tile
    expect(find.byType(ProductFormSheet), findsNothing);
    expect(find.text('جبنة بيضاء دومتي 500 جم'), findsOneWidget);
    expect(find.text('35.50 ج.م'), findsOneWidget);
    expect(find.text('المتاح: 15 قطعة'), findsOneWidget);

    // Tap on product tile to open detail sheet
    await tester.tap(find.byType(ProductTile));
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailSheet), findsOneWidget);
    expect(find.text('تفاصيل المنتج'), findsNothing); // Sheet has title inside header
    expect(find.text('جبنة بيضاء دومتي 500 جم'), findsWidgets);
    expect(find.text('رصيد افتتاحي'), findsOneWidget);

    // Clean teardown
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
