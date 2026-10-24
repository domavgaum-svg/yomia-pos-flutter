import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/core/widgets/app_button.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/catalog/presentation/products_list_screen.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/product_detail_sheet.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/product_form_sheet.dart';
import 'package:kashir_pos/features/sales/domain/models/invoice_with_details.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/invoice_detail_sheet.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/payment_sheet.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/quick_add_product_sheet.dart';
import 'package:kashir_pos/features/shifts/presentation/widgets/cash_movement_sheet.dart';
import 'package:kashir_pos/features/shifts/presentation/widgets/close_shift_sheet.dart';
import 'package:kashir_pos/features/shifts/presentation/widgets/z_report_sheet.dart';
import 'package:kashir_pos/features/stock/presentation/counts/stock_count_start_sheet.dart';
import 'package:kashir_pos/features/stock/presentation/widgets/stock_adjustment_sheet.dart';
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
  late SettingsRepository settingsRepo;
  late User testOwner;
  late Unit defaultUnit;
  late Category defaultCategory;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime(2026, 10, 24, 15, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setString(SettingsKeys.businessName, 'سوبرماركت النيل');

    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner-1',
            name: 'أحمد المالك',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    testOwner = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    final catId = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            uuid: 'cat-grocery-1',
            name: 'بقالة',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    defaultCategory =
        await (db.select(db.categories)..where((c) => c.id.equals(catId))).getSingle();

    final units = await db.select(db.units).get();
    defaultUnit = units.first;
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp({
    Widget child = const ProductsListScreen(),
    bool simulateCategoriesError = false,
    bool simulateUnitsError = false,
    double textScaleFactor = 1.0,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testOwner)),
        if (simulateCategoriesError)
          activeCategoriesStreamProvider.overrideWith((ref) => Stream.error('خطأ تجريبي في تحميل التصنيفات')),
        if (simulateUnitsError)
          allUnitsStreamProvider.overrideWith((ref) => Stream.error('خطأ تجريبي في تحميل الوحدات')),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, widgetChild) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScaleFactor),
            ),
            child: widgetChild!,
          );
        },
        home: child,
      ),
    );
  }

  group('A. URGENT BUG Regression: Products Screen Freeze & Sheet Handling', () {
    testWidgets('(i) tap FAB -> form sheet visible/dismissible -> fill name+price and save -> list updates', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final fab = find.byKey(const Key('fab_add_product'));
      expect(fab, findsOneWidget);

      // Open sheet
      await tester.tap(fab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProductFormSheet), findsOneWidget);

      // Dismiss with Cancel button
      final cancelBtn = find.widgetWithText(OutlinedButton, 'إلغاء');
      expect(cancelBtn, findsOneWidget);
      await tester.ensureVisible(cancelBtn);
      await tester.tap(cancelBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProductFormSheet), findsNothing);

      // Open sheet again
      await tester.tap(fab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProductFormSheet), findsOneWidget);

      // Fill name and sell price
      final textFields = find.byType(TextFormField);
      // First is product name
      await tester.enterText(textFields.at(0), 'سكر الأسرة 1 كجم');
      // Second is sell price (inside prices row)
      await tester.enterText(textFields.at(1), '35.50');
      await tester.pump();

      // Tap Save button
      final saveBtn = find.widgetWithText(AppButton, 'حفظ');
      expect(saveBtn, findsOneWidget);
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Sheet should be dismissed
      expect(find.byType(ProductFormSheet), findsNothing);

      // Product list now displays the newly created product
      expect(find.text('سكر الأسرة 1 كجم'), findsOneWidget);

      // Clean unmount
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('(ii) filter chips, product tile -> detail sheet, edit and save', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Seed a product into DB
      await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: 'prod-test-1',
              name: 'أرز الضحى 1 كجم',
              nameSearch: 'أرز الضحى 1 كجم',
              unitId: defaultUnit.id,
              categoryId: drift.Value(defaultCategory.id),
              sellPrice: 4200,
              costPrice: const drift.Value(3500),
              minStockMilli: const drift.Value(5000),
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );

      await tester.pumpWidget(buildTestApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Product is visible in list
      expect(find.text('أرز الضحى 1 كجم'), findsOneWidget);

      // Filter chips should be present
      final allChip = find.text('الكل').first;
      expect(allChip, findsOneWidget);
      await tester.tap(allChip);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Tap the product card/tile -> opens ProductDetailSheet
      await tester.tap(find.text('أرز الضحى 1 كجم'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProductDetailSheet), findsOneWidget);

      // Tap Edit button in detail sheet
      final editBtn = find.byIcon(Icons.edit);
      expect(editBtn, findsOneWidget);
      await tester.ensureVisible(editBtn);
      await tester.tap(editBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // ProductFormSheet is now open with existing product data
      expect(find.byType(ProductFormSheet), findsOneWidget);
      final textFields = find.byType(TextFormField);
      await tester.enterText(textFields.at(0), 'أرز الضحى فاخر 1 كجم');
      await tester.pump();

      // Save edited product
      final saveBtn = find.widgetWithText(AppButton, 'حفظ');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Sheet dismissed, list updated
      expect(find.byType(ProductFormSheet), findsNothing);
      expect(find.text('أرز الضحى فاخر 1 كجم'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('(iii.a) 0 products: renders empty state with CTA button', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Expect empty state text or add button
      expect(find.text('لا توجد منتجات مسجلة حتى الآن'), findsOneWidget);
      final emptyCta = find.widgetWithText(AppButton, 'إضافة منتج جديد');
      expect(emptyCta, findsOneWidget);

      // Tap CTA -> opens ProductFormSheet without freeze
      await tester.tap(emptyCta);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProductFormSheet), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('(iii.b) 1000 products: renders smoothly without lag or lockup', (tester) async {
      // Bulk insert 1000 products in one transaction
      await db.batch((batch) {
        for (int i = 1; i <= 1000; i++) {
          batch.insert(
            db.products,
            ProductsCompanion.insert(
              uuid: 'bulk-prod-$i',
              name: 'منتج تجريبي رقم $i',
              nameSearch: 'منتج تجريبي رقم $i',
              unitId: defaultUnit.id,
              sellPrice: 1000 + i * 10,
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );
        }
      });

      await tester.pumpWidget(buildTestApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // The screen should render without freeze
      expect(find.byType(ProductsListScreen), findsOneWidget);
      expect(find.text('منتج تجريبي رقم 1'), findsOneWidget);

      // Scroll down
      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Verify FAB is still responsive
      final fab = find.byKey(const Key('fab_add_product'));
      await tester.tap(fab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProductFormSheet), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('(iii.c) Categories and units error/loading states handled gracefully', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(buildTestApp(
        simulateCategoriesError: true,
        simulateUnitsError: true,
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final fab = find.byKey(const Key('fab_add_product'));
      await tester.tap(fab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // ProductFormSheet still renders safely without breaking or crashing
      expect(find.byType(ProductFormSheet), findsOneWidget);

      // Can be cancelled cleanly
      final cancelBtn = find.widgetWithText(OutlinedButton, 'إلغاء');
      await tester.ensureVisible(cancelBtn);
      await tester.tap(cancelBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProductFormSheet), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('(iii.d) Font scale 1.3 and RTL rendering: no overflows', (tester) async {
      await tester.pumpWidget(buildTestApp(textScaleFactor: 1.3));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final fab = find.byKey(const Key('fab_add_product'));
      await tester.tap(fab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ProductFormSheet), findsOneWidget);
      // No unhandled RenderFlex exception occurred
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Generic test: opens every sheet/dialog in the app once without exception', (tester) async {
      // Create seed product
      final prodId = await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: 'prod-sheet-1',
              name: 'لبن جهينة 1 لتر',
              nameSearch: 'لبن جهينة 1 لتر',
              unitId: defaultUnit.id,
              sellPrice: 3800,
              costPrice: const drift.Value(3200),
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );
      final product = await (db.select(db.products)..where((p) => p.id.equals(prodId))).getSingle();
      final productWithDetails = ProductWithDetails(
        product: product,
        unit: defaultUnit,
        category: defaultCategory,
        barcodes: const [],
        stockMilli: 10000,
      );

      // Create dummy shift
      final shiftId = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'shift-sheet-1',
              deviceId: 'device-test',
              openedBy: testOwner.id,
              openedAt: clock.now(),
              openingCash: 50000,
              status: 'open',
            ),
          );
      final shift = await (db.select(db.shifts)..where((s) => s.id.equals(shiftId))).getSingle();

      // Create dummy invoice
      final invId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: 'inv-test-1',
              number: 'INV-001',
              shiftId: shiftId,
              userId: testOwner.id,
              type: 'sale',
              paymentMethod: const drift.Value('cash'),
              subtotal: 3800,
              total: 3800,
              paidAmount: 3800,
              creditAmount: 0,
              createdAt: clock.now(),
            ),
          );
      final invoice = await (db.select(db.invoices)..where((i) => i.id.equals(invId))).getSingle();
      final invoiceDetails = InvoiceWithDetails(
        invoice: invoice,
        items: const [],
        cashier: testOwner,
      );

      // Harness widget with buttons to trigger each sheet
      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: Builder(
              builder: (ctx) {
                return ListView(
                  children: [
                    ElevatedButton(
                      key: const Key('btn_product_form'),
                      onPressed: () => ProductFormSheet.show(ctx),
                      child: const Text('ProductFormSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_product_detail'),
                      onPressed: () => ProductDetailSheet.show(ctx, productWithDetails: productWithDetails),
                      child: const Text('ProductDetailSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_stock_adjustment'),
                      onPressed: () => StockAdjustmentSheet.show(
                        ctx,
                        productId: prodId,
                        productName: 'لبن جهينة 1 لتر',
                        unitName: defaultUnit.name,
                        currentStockMilli: 10000,
                      ),
                      child: const Text('StockAdjustmentSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_stock_count_start'),
                      onPressed: () => StockCountStartSheet.show(ctx),
                      child: const Text('StockCountStartSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_cash_movement'),
                      onPressed: () => CashMovementSheet.show(ctx, shiftId),
                      child: const Text('CashMovementSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_close_shift'),
                      onPressed: () => CloseShiftSheet.show(ctx, shift),
                      child: const Text('CloseShiftSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_z_report'),
                      onPressed: () => ZReportSheet.show(ctx, shift),
                      child: const Text('ZReportSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_quick_add'),
                      onPressed: () => QuickAddProductSheet.show(ctx, barcode: '123456789'),
                      child: const Text('QuickAddProductSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_payment'),
                      onPressed: () => PaymentSheet.show(ctx),
                      child: const Text('PaymentSheet'),
                    ),
                    ElevatedButton(
                      key: const Key('btn_invoice_detail'),
                      onPressed: () => InvoiceDetailSheet.show(ctx, invoiceDetails),
                      child: const Text('InvoiceDetailSheet'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final sheetKeys = [
        'btn_product_form',
        'btn_product_detail',
        'btn_stock_adjustment',
        'btn_stock_count_start',
        'btn_cash_movement',
        'btn_close_shift',
        'btn_z_report',
        'btn_quick_add',
        'btn_payment',
        'btn_invoice_detail',
      ];

      for (final key in sheetKeys) {
        final btn = find.byKey(Key(key));
        await tester.ensureVisible(btn);
        await tester.tap(btn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Must have Material ancestor and no unhandled error
        expect(tester.takeException(), isNull, reason: 'Sheet opened by $key threw an exception');

        // Dismiss the sheet
        final modalBarrier = find.byType(ModalBarrier).last;
        await tester.tap(modalBarrier, warnIfMissed: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
