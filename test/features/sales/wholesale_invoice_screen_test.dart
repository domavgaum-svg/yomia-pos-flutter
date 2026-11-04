import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_providers.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/customers/data/customer_providers.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/sales/data/sales_providers.dart';
import 'package:kashir_pos/features/sales/presentation/wholesale_invoice_screen.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/edit_line_price_dialog.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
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
  late AuditService auditService;
  late User testOwner;
  late Shift testShift;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db);
    auditService = AuditService(db: db, clock: clock);

    // Seed settings for wholesale
    await settingsRepo.setBool(SettingsKeys.customersEnabled, true);
    await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, true);
    await settingsRepo.setString(SettingsKeys.defaultPriceTier, 'wholesale');

    // Insert test owner
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'owner-uuid-1',
            name: 'الحاج إبراهيم',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3]),
            pinSalt: Uint8List.fromList([4, 5, 6]),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    testOwner = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    // Insert open shift
    final shiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-open-1',
            deviceId: 'POS-01',
            openedBy: testOwner.id,
            openedAt: clock.now(),
            openingCash: 50000,
            status: 'open',
          ),
        );
    testShift = await (db.select(db.shifts)..where((s) => s.id.equals(shiftId))).getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        auditServiceProvider.overrideWithValue(auditService),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testOwner)),
        openShiftStreamProvider.overrideWith((ref) => Stream.value(testShift)),
        heldCartsStreamProvider.overrideWith((ref) => Stream.value(<HeldCart>[])),
        customersStreamProvider.overrideWith(
          (ref) => Stream.value(<CustomerWithBalance>[]),
        ),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: [Locale('ar'), Locale('en')],
        home: WholesaleInvoiceScreen(),
      ),
    );
  }

  group('WholesaleInvoiceScreen UI Tests', () {
    testWidgets('Renders top bar, customer selector, search bar, and empty state', (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      expect(find.text('فاتورة مبيعات جملة'), findsOneWidget);
      expect(find.text('سعر الجملة'), findsOneWidget);
      expect(find.text('اختر العميل (مطلوب للآجل والجزئي)'), findsOneWidget);
      expect(find.text('ابحث بالاسم أو الباركود لإضافة صنف...'), findsOneWidget);
      expect(find.text('الفاتورة فارغة'), findsOneWidget);
      expect(find.text('حفظ الفاتورة وعرض A4'), findsOneWidget);
    });

    testWidgets('Adding product to cart displays line card with price, unit and total', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      // Retrieve container and add product to cart notifier
      final element = tester.element(find.byType(WholesaleInvoiceScreen));
      final container = ProviderScope.containerOf(element);

      final units = await db.select(db.units).get();
      final unit = units.first;

      final prod = ProductWithDetails(
        product: Product(
          id: 1,
          uuid: 'p-1',
          name: 'زيت ذرة كريستال 1 لتر',
          nameSearch: 'زيت درة كريستال 1 لتر',
          unitId: unit.id,
          sellPrice: 9000,
          wholesalePrice: 8500,
          costPrice: 7500,
          trackStock: true,
          minStockMilli: 5000,
          isActive: true,
          createdAt: clock.now(),
          updatedAt: clock.now(),
        ),
        unit: unit,
        stockMilli: 50000,
        barcodes: const [],
        packages: const [],
      );

      container.read(cartNotifierProvider.notifier).addProduct(prod);
      await tester.pumpAndSettle();

      // Verify line rendered
      expect(find.text('زيت ذرة كريستال 1 لتر'), findsOneWidget);
      expect(find.text('سعر الوحدة: '), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().contains('85.00'),
        ),
        findsWidgets,
      ); // Wholesale price
      expect(find.text('إجمالي الأصناف: '), findsOneWidget);
    });

    testWidgets('Tapping unit price opens EditLinePriceDialog', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(WholesaleInvoiceScreen));
      final container = ProviderScope.containerOf(element);
      final units = await db.select(db.units).get();

      final prod = ProductWithDetails(
        product: Product(
          id: 2,
          uuid: 'p-2',
          name: 'أرز أبيض فاخر 5 كجم',
          nameSearch: 'ارز ابيض فاخر 5 كجم',
          unitId: units.first.id,
          sellPrice: 15000,
          wholesalePrice: 14000,
          costPrice: 12000,
          trackStock: false,
          minStockMilli: 0,
          isActive: true,
          createdAt: clock.now(),
          updatedAt: clock.now(),
        ),
        unit: units.first,
        barcodes: const [],
        packages: const [],
      );

      container.read(cartNotifierProvider.notifier).addProduct(prod);
      await tester.pumpAndSettle();

      // Tap on unit price row
      await tester.tap(find.text('سعر الوحدة: '));
      await tester.pumpAndSettle();

      expect(find.byType(EditLinePriceDialog), findsOneWidget);
      expect(find.text('سعر بيع الوحدة (ج.م)'), findsOneWidget);
      expect(find.text('تطبيق'), findsOneWidget);

      // Dismiss dialog
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(find.byType(EditLinePriceDialog), findsNothing);
    });

    testWidgets('Switching payment mode to split shows partial cash input', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      expect(find.text('طريقة الدفع:'), findsOneWidget);

      // Tap 'جزئي' segment
      await tester.tap(find.text('جزئي'));
      await tester.pumpAndSettle();

      expect(find.text('المدفوع نقدًا (ج.م):'), findsOneWidget);
    });
  });
}
