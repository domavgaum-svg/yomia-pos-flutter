import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kashir_pos/app/shell/retail_shell.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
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
  late User testUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 10, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    testUser = User(
      id: 1,
      uuid: 'u-1',
      name: 'محمود المدير',
      role: 'owner',
      pinHash: Uint8List(0),
      pinSalt: Uint8List(0),
      pinIterations: 10,
      failedAttempts: 0,
      isActive: true,
      createdAt: clock.now(),
      updatedAt: clock.now(),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildAppWithShell() {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return RetailShell(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (context, state) => const Scaffold(body: Text('Screen: Sale/Invoice')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/products',
                  builder: (context, state) => const Scaffold(body: Text('Screen: Products')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/dashboard',
                  builder: (context, state) => const Scaffold(body: Text('Screen: Dashboard')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/more',
                  builder: (context, state) => const Scaffold(body: Text('Screen: More')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/shell-customers',
                  builder: (context, state) => const Scaffold(body: Text('Screen: Customers')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/shell-stock',
                  builder: (context, state) => const Scaffold(body: Text('Screen: Warehouse')),
                ),
              ],
            ),
          ],
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testUser)),
        openShiftStreamProvider.overrideWith((ref) => Stream.value(null)),
        stockSummaryStreamProvider.overrideWith((ref) => Stream.value(
              const StockOverviewSummary(
                totalValuationPiasters: 0,
                totalTrackedProducts: 0,
                lowStockCount: 0,
                negativeStockCount: 0,
                productsWithoutCostCount: 0,
              ),
            )),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ar')],
        locale: const Locale('ar'),
      ),
    );
  }

  group('Step 8.1 — Adaptive Shell Navigation Tests (Retail vs Wholesale)', () {
    testWidgets('Retail mode renders 4 tabs per docs/04 §3 (بيع، المنتجات، لوحة المتابعة، المزيد)',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Ensure mode is retail
      await settingsRepo.setString(SettingsKeys.mode, 'retail');
      await settingsRepo.setBool(SettingsKeys.customersEnabled, false);

      await tester.pumpWidget(buildAppWithShell());
      await tester.pumpAndSettle();

      // Verify Retail Navigation Bar Tabs
      expect(find.text('بيع'), findsOneWidget);
      expect(find.text('المنتجات'), findsOneWidget);
      expect(find.text('لوحة المتابعة'), findsOneWidget);
      expect(find.text('المزيد'), findsOneWidget);

      // Wholesale tabs must NOT exist in bottom bar
      expect(find.text('فاتورة'), findsNothing);
      expect(find.text('العملاء'), findsNothing);
      expect(find.text('المخزن'), findsNothing);
    });

    testWidgets('Wholesale mode renders 5 tabs per docs/04 §3 (فاتورة، العملاء، المخزن، لوحة المتابعة، المزيد)',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Set mode to wholesale
      await settingsRepo.applyPreset(AppMode.wholesale);

      await tester.pumpWidget(buildAppWithShell());
      await tester.pumpAndSettle();

      // Verify Wholesale Navigation Bar Tabs
      expect(find.text('فاتورة'), findsOneWidget);
      expect(find.text('العملاء'), findsOneWidget);
      expect(find.text('المخزن'), findsOneWidget);
      expect(find.text('لوحة المتابعة'), findsOneWidget);
      expect(find.text('المزيد'), findsOneWidget);

      // Retail-only tabs must NOT exist in bottom bar
      expect(find.text('بيع'), findsNothing);
      expect(find.text('المنتجات'), findsNothing);
    });

    testWidgets('Tapping wholesale tabs navigates to correct branch destinations',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await settingsRepo.applyPreset(AppMode.wholesale);

      await tester.pumpWidget(buildAppWithShell());
      await tester.pumpAndSettle();

      // Initial tab is 'فاتورة' (branch 0)
      expect(find.text('Screen: Sale/Invoice'), findsOneWidget);

      // Tap 'العملاء' tab (branch 4)
      await tester.tap(find.text('العملاء'));
      await tester.pumpAndSettle();
      expect(find.text('Screen: Customers'), findsOneWidget);

      // Tap 'المخزن' tab (branch 5)
      await tester.tap(find.text('المخزن'));
      await tester.pumpAndSettle();
      expect(find.text('Screen: Warehouse'), findsOneWidget);

      // Tap 'لوحة المتابعة' tab (branch 2)
      await tester.tap(find.text('لوحة المتابعة'));
      await tester.pumpAndSettle();
      expect(find.text('Screen: Dashboard'), findsOneWidget);

      // Tap 'المزيد' tab (branch 3)
      await tester.tap(find.text('المزيد'));
      await tester.pumpAndSettle();
      expect(find.text('Screen: More'), findsOneWidget);
    });
  });
}
