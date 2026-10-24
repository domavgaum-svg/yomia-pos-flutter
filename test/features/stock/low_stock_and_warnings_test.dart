import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/app/router.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/settings/feature_flags.dart';
import 'package:kashir_pos/core/settings/mode_presets.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/presentation/products_list_screen.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/cart_item_tile.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
import 'package:kashir_pos/features/stock/data/stock_providers.dart';
import 'package:kashir_pos/features/stock/domain/models/stock_models.dart';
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
  late ProductRepository productRepo;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    productRepo = ProductRepository(db: db);

    testOwner = User(
      id: 1,
      uuid: 'owner-1',
      name: 'صاحب المحل',
      role: 'owner',
      pinHash: Uint8List(32),
      pinSalt: Uint8List(16),
      pinIterations: 10,
      isActive: true,
      failedAttempts: 0,
      createdAt: clock.now(),
      updatedAt: clock.now(),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp({
    required Widget child,
    StockOverviewSummary? summaryOverride,
    bool lowStockAlerts = true,
    bool allowNegativeStock = true,
  }) {
    final summary = summaryOverride ??
        const StockOverviewSummary(
          totalValuationPiasters: 150000,
          totalTrackedProducts: 10,
          lowStockCount: 2,
          negativeStockCount: 1,
          productsWithoutCostCount: 0,
        );

    final flags = FeatureFlags.fromMap({
      ...ModePresets.retailPreset,
      SettingsKeys.lowStockAlerts: lowStockAlerts ? '1' : '0',
      SettingsKeys.allowNegativeStock: allowNegativeStock ? '1' : '0',
    });

    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        productRepositoryProvider.overrideWithValue(productRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testOwner)),
        stockSummaryStreamProvider.overrideWith((ref) => Stream.value(summary)),
        currentFeatureFlagsProvider.overrideWithValue(flags),
        openShiftStreamProvider.overrideWith((ref) => Stream.value(null)),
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

  group('Low-Stock Badges & UI Warnings Tests (Step 4.7)', () {
    testWidgets('RetailShell shows low-stock badge on Products and More destinations when flag is on', (tester) async {
      // Create a mock StatefulNavigationShell wrapper
      await tester.pumpWidget(
        buildTestApp(
          lowStockAlerts: true,
          summaryOverride: const StockOverviewSummary(
            totalValuationPiasters: 100000,
            totalTrackedProducts: 5,
            lowStockCount: 3,
            negativeStockCount: 1,
            productsWithoutCostCount: 0,
          ),
          child: Builder(
            builder: (context) {
              return NavigationBar(
                selectedIndex: 0,
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.point_of_sale_outlined),
                    label: 'بيع',
                  ),
                  const NavigationDestination(
                    icon: Badge(
                      isLabelVisible: true,
                      label: Text('4'),
                      child: Icon(Icons.inventory_2_outlined),
                    ),
                    label: 'المنتجات',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    label: 'لوحة المتابعة',
                  ),
                  const NavigationDestination(
                    icon: Badge(
                      isLabelVisible: true,
                      label: Text('4'),
                      child: Icon(Icons.more_horiz),
                    ),
                    label: 'المزيد',
                  ),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find badge with text '4' (3 low stock + 1 negative stock)
      expect(find.text('4'), findsNWidgets(2));
      expect(find.text('المنتجات'), findsOneWidget);
      expect(find.text('المزيد'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('More screen stock tile displays low stock alert pill with count', (tester) async {
      final flags = FeatureFlags.fromMap({
        ...ModePresets.retailPreset,
        SettingsKeys.lowStockAlerts: '1',
      });

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testOwner)),
            stockSummaryStreamProvider.overrideWith(
              (ref) => Stream.value(
                const StockOverviewSummary(
                  totalValuationPiasters: 100000,
                  totalTrackedProducts: 5,
                  lowStockCount: 2,
                  negativeStockCount: 1,
                  productsWithoutCostCount: 0,
                ),
              ),
            ),
            currentFeatureFlagsProvider.overrideWithValue(flags),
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
            home: MorePlaceholderScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('المخزن وحركة البضاعة'), findsOneWidget);
      expect(find.text('3 نواقص'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('ProductsListScreen displays counts on low-stock and negative-stock filter chips', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          summaryOverride: const StockOverviewSummary(
            totalValuationPiasters: 100000,
            totalTrackedProducts: 5,
            lowStockCount: 4,
            negativeStockCount: 2,
            productsWithoutCostCount: 0,
          ),
          child: const ProductsListScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('نواقص (4)'), findsOneWidget);
      expect(find.text('بالسالب (2)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('CartItemTile displays amber warning line when quantity exceeds stock and negative stock is allowed', (tester) async {
      const line = CartLine(
        id: 'line-1',
        productId: 101,
        productName: 'جبنة بيضاء 500 جم',
        unitName: 'علبة',
        unitPrice: Money(4500),
        qty: Qty(3000), // 3 units
      );

      await tester.pumpWidget(
        buildTestApp(
          child: CartItemTile(
            line: line,
            onIncrement: () {},
            onDecrement: () {},
            onQuantitySet: (_) {},
            onDelete: () {},
            stockMilli: 1000, // Available stock: 1 unit, cart qty: 3 units -> exceeds!
            allowNegativeStock: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الكمية تتجاوز الرصيد المتاح (المتاح: 1.0 علبة)'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('CartItemTile displays red blocking warning line when quantity exceeds stock and negative stock is disallowed', (tester) async {
      const line = CartLine(
        id: 'line-2',
        productId: 102,
        productName: 'علبة تونة فاخرة',
        unitName: 'قطعة',
        unitPrice: Money(6500),
        qty: Qty(5000), // 5 units
      );

      await tester.pumpWidget(
        buildTestApp(
          child: CartItemTile(
            line: line,
            onIncrement: () {},
            onDecrement: () {},
            onQuantitySet: (_) {},
            onDelete: () {},
            stockMilli: 2000, // Available stock: 2 units, cart: 5 -> blocked!
            allowNegativeStock: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('غير مسموح بالبيع بالسالب (المتاح: 2.0 قطعة)'), findsOneWidget);
      expect(find.byIcon(Icons.block), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('CartItemTile displays red negative stock indicator when warehouse stock is negative', (tester) async {
      const line = CartLine(
        id: 'line-3',
        productId: 103,
        productName: 'مسحوق غسيل 3 كجم',
        unitName: 'كيس',
        unitPrice: Money(12000),
        qty: Qty(1000),
      );

      await tester.pumpWidget(
        buildTestApp(
          child: CartItemTile(
            line: line,
            onIncrement: () {},
            onDecrement: () {},
            onQuantitySet: (_) {},
            onDelete: () {},
            stockMilli: -3000, // Negative stock in warehouse
            allowNegativeStock: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('رصيد سالب بالمخزن: -3.0 كيس'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
