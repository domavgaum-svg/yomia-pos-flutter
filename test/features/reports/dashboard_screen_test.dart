import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/pin_hasher.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/auth/user_repository.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/reports/data/report_providers.dart';
import 'package:kashir_pos/features/reports/domain/models/report_models.dart';
import 'package:kashir_pos/features/reports/presentation/dashboard_screen.dart';
import 'package:kashir_pos/features/reports/presentation/widgets/backup_reminder_banner.dart';
import 'package:kashir_pos/features/reports/presentation/widgets/cashier_shift_view.dart';
import 'package:kashir_pos/features/reports/presentation/widgets/kpi_card.dart';
import 'package:kashir_pos/features/reports/presentation/widgets/period_selector_chips.dart';
import 'package:kashir_pos/features/reports/presentation/widgets/sales_chart_card.dart';
import 'package:kashir_pos/features/reports/presentation/widgets/shifts_summary_card.dart';
import 'package:kashir_pos/features/reports/presentation/widgets/top_products_card.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
import 'package:kashir_pos/features/shifts/domain/models/shift_models.dart';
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
  late PinHasher pinHasher;
  late UserRepository userRepo;
  late User testOwner;
  late User testCashier;

  final fixedNow = DateTime.utc(2026, 10, 24, 14, 0, 0);

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(fixedNow);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    auditService = AuditService(db: db, clock: clock);
    pinHasher = PinHasher(iterations: 10);
    userRepo = UserRepository(
      db: db,
      auditService: auditService,
      clock: clock,
      pinHasher: pinHasher,
    );

    await settingsRepo.init();
    await settingsRepo.setInt(SettingsKeys.businessDayStartHour, 0);
    // Mark backup as due (last backup 5 days ago)
    await settingsRepo.setString(
      SettingsKeys.lastBackupAt,
      fixedNow.subtract(const Duration(days: 5)).toIso8601String(),
    );

    final ownerId = await userRepo.createUser(
      name: 'المالك أحمد',
      role: UserRole.owner,
      pin: '8524',
    );
    testOwner = (await userRepo.getUserById(ownerId))!;

    final cashierId = await userRepo.createUser(
      name: 'الكاشير محمود',
      role: UserRole.cashier,
      pin: '9632',
    );
    testCashier = (await userRepo.getUserById(cashierId))!;
  });

  tearDown(() async {
    await db.close();
  });

  Widget createWidgetUnderTest({
    User? user,
    DashboardMetrics? customMetrics,
    Shift? openShift,
    ShiftCashSummary? shiftSummary,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(user ?? testOwner)),
        openShiftStreamProvider.overrideWith((ref) => Stream.value(openShift)),
        activeShiftSummaryProvider.overrideWith((ref) => Future.value(shiftSummary)),
        if (customMetrics != null)
          dashboardMetricsProvider.overrideWith((ref) => Future.value(customMetrics)),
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
        home: DashboardScreen(),
      ),
    );
  }

  testWidgets('Renders Manager/Owner Dashboard with all components', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final testPeriod = BusinessPeriod(
      start: fixedNow,
      end: fixedNow.add(const Duration(days: 1)),
      type: ReportPeriodType.today,
    );

    final mockMetrics = DashboardMetrics(
      period: testPeriod,
      grossSales: const Money(150000), // 1500.00 EGP
      returnTotal: const Money(10000),  // 100.00 EGP
      netSales: const Money(140000),    // 1400.00 EGP
      invoicesCount: 14,
      averageInvoice: const Money(10714),
      cashCollectedOnSales: const Money(120000),
      creditSold: const Money(20000),
      debtCollected: const Money(5000),
      expenses: const Money(3000),
      withdrawals: const Money(0),
      deposits: const Money(0),
      cogs: const Money(80000),
      grossProfit: const Money(60000),
      estimatedNetProfit: const Money(57000), // 570.00 EGP
      lowStockCount: 2,
      negativeStockCount: 1,
      totalProductsCount: 25,
      stockValuationCost: const Money(500000),
      totalReceivables: const Money(45000),
    );

    await tester.pumpWidget(createWidgetUnderTest(
      user: testOwner,
      customMetrics: mockMetrics,
    ));
    await tester.pumpAndSettle();

    // Verify Title
    expect(find.text('لوحة المتابعة'), findsOneWidget);

    // Verify Period Selector Chips
    expect(find.byType(PeriodSelectorChips), findsOneWidget);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('أمس'), findsOneWidget);
    expect(find.text('هذا الأسبوع'), findsOneWidget);
    expect(find.text('هذا الشهر'), findsOneWidget);

    // Verify Backup Banner (due since 5 days)
    expect(find.byType(BackupReminderBanner), findsOneWidget);

    // Verify KPI Cards in Grid
    expect(find.byType(KpiCard), findsWidgets);
    expect(find.text('صافي المبيعات'), findsOneWidget);
    expect(find.text('عدد الفواتير'), findsOneWidget);
    expect(find.text('متوسط الفاتورة'), findsOneWidget);
    expect(find.text('الربح التقريبي'), findsOneWidget);
    expect(find.text('المبيعات النقدية'), findsOneWidget);
    expect(find.text('المبيعات الآجلة'), findsOneWidget);
    expect(find.text('تحصيل مديونيات'), findsOneWidget);
    expect(find.text('المصروفات'), findsOneWidget);

    // Verify Chart Card
    expect(find.byType(SalesChartCard), findsOneWidget);
    expect(find.text('حركة المبيعات'), findsOneWidget);

    // Verify Top Products Card
    expect(find.byType(TopProductsCard), findsOneWidget);

    // Verify Shifts Summary Card
    expect(find.byType(ShiftsSummaryCard), findsOneWidget);
  });

  testWidgets('Cashier view renders "ورديتي" and empty state when no shift is open', (tester) async {
    await tester.pumpWidget(createWidgetUnderTest(user: testCashier));
    await tester.pumpAndSettle();

    // Cashier view header
    expect(find.text('ورديتي'), findsOneWidget);
    expect(find.byType(CashierShiftView), findsOneWidget);

    // Since no shift is open in DB, EmptyState is displayed
    expect(find.text('لا توجد وردية مفتوحة لك حالياً'), findsOneWidget);
    expect(find.text('فتح وردية جديدة'), findsOneWidget);

    // Manager items (Charts, period chips, profits) must NOT be displayed
    expect(find.byType(PeriodSelectorChips), findsNothing);
    expect(find.byType(SalesChartCard), findsNothing);
    expect(find.text('الربح التقريبي'), findsNothing);
  });

  testWidgets('Cashier view renders active shift details when shift is open', (tester) async {
    final activeShift = Shift(
      id: 5,
      uuid: 'shift-uuid-5',
      deviceId: 'A',
      openedBy: testCashier.id,
      openedAt: fixedNow.subtract(const Duration(hours: 3)),
      openingCash: 50000, // 500.00 EGP
      status: 'open',
    );

    const shiftSummary = ShiftCashSummary(
      shiftId: 5,
      openingCash: 50000,
      cashSalesTotal: 120000, // 1200.00 EGP
      cashReturnsTotal: 5000,
      cashPaymentsTotal: 0,
      depositsTotal: 0,
      outgoingTotal: 10000,
      expectedCash: 155000, // 1550.00 EGP
    );

    await tester.pumpWidget(createWidgetUnderTest(
      user: testCashier,
      openShift: activeShift,
      shiftSummary: shiftSummary,
    ));
    await tester.pumpAndSettle();

    expect(find.text('ورديتي'), findsOneWidget);
    expect(find.text('وردية #5 نشطة'), findsOneWidget);
    expect(find.text('النقدية المتوقعة بالدرج'), findsOneWidget);
    expect(find.text('إجمالي مبيعات الوردية'), findsOneWidget);
    expect(find.text('العهدة الافتتاحية'), findsOneWidget);
    expect(find.text('الحركات الخارجة'), findsOneWidget);
  });
}
