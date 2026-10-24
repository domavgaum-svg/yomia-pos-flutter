import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/reports/data/report_providers.dart';
import 'package:kashir_pos/features/reports/data/report_repository.dart';
import 'package:kashir_pos/features/reports/domain/models/end_of_day_models.dart';
import 'package:kashir_pos/features/reports/domain/models/report_models.dart';
import 'package:kashir_pos/features/reports/domain/services/report_service.dart';
import 'package:kashir_pos/features/reports/presentation/dashboard_screen.dart';
import 'package:kashir_pos/features/reports/presentation/end_of_day_screen.dart';
import 'package:kashir_pos/features/stock/data/stock_count_providers.dart';
import 'package:kashir_pos/features/stock/data/stock_count_repository.dart';
import 'package:kashir_pos/features/stock/domain/models/stock_count_models.dart';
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
  late ReportRepository reportRepo;
  late ReportService reportService;
  late AuditService auditService;
  late StockCountRepository stockCountRepo;

  late User testOwner;
  late int unitId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime(2026, 10, 24, 14, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    auditService = AuditService(db: db, clock: clock);
    reportRepo = ReportRepository(db: db);
    reportService = ReportService(
      reportRepo: reportRepo,
      settingsRepo: settingsRepo,
      clock: clock,
    );
    stockCountRepo = StockCountRepository(db: db, auditService: auditService, clock: clock);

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

    final units = await db.select(db.units).get();
    unitId = units.first.id;

    await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-1',
            name: 'شيبسي عائلي بالجبنة',
            nameSearch: 'شيبسي عائلي بالجبنة',
            unitId: unitId,
            sellPrice: 1000, // 10.00 EGP
            costPrice: const drift.Value(700),
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  Widget createWidgetUnderTest(Widget child) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        reportRepositoryProvider.overrideWithValue(reportRepo),
        reportServiceProvider.overrideWithValue(reportService),
        stockCountRepositoryProvider.overrideWithValue(stockCountRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testOwner)),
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
        home: child,
      ),
    );
  }

  group('EndOfDayChecklistData Model Logic', () {
    test('computes totalCashDifference across shifts and ready to close status', () {
      final dummyPeriod = BusinessPeriod(
        type: ReportPeriodType.today,
        start: DateTime(2026, 10, 24, 0, 0),
        end: DateTime(2026, 10, 24, 23, 59),
      );
      final dummyMetrics = DashboardMetrics(
        period: dummyPeriod,
        grossSales: const Money(25000),
        returnTotal: const Money(0),
        netSales: const Money(25000), // 250.00 EGP
        invoicesCount: 10,
        averageInvoice: const Money(2500),
        cashCollectedOnSales: const Money(25000),
        creditSold: const Money(0),
        debtCollected: const Money(0),
        expenses: const Money(3000),
        withdrawals: const Money(0),
        deposits: const Money(0),
        cogs: const Money(15000),
        grossProfit: const Money(10000),
        estimatedNetProfit: const Money(7000),
        lowStockCount: 0,
        negativeStockCount: 0,
        totalProductsCount: 1,
        stockValuationCost: const Money(70000),
        totalReceivables: const Money(0),
      );

      final dummyDayReport = DayReportData(
        period: dummyPeriod,
        metrics: dummyMetrics,
        shifts: [
          ShiftReportItem(
            shiftId: 1,
            openerName: 'محمد الكاشير',
            openedAt: DateTime(2026, 10, 24, 8, 0),
            closedAt: DateTime(2026, 10, 24, 16, 0),
            status: 'closed',
            salesTotal: const Money(15000),
            expectedCash: const Money(15000),
            countedCash: const Money(14500),
            difference: const Money(-500), // shortage 5.00 EGP
          ),
          ShiftReportItem(
            shiftId: 2,
            openerName: 'علي كاشير المساء',
            openedAt: DateTime(2026, 10, 24, 16, 0),
            closedAt: DateTime(2026, 10, 24, 23, 0),
            status: 'closed',
            salesTotal: const Money(10000),
            expectedCash: const Money(10000),
            countedCash: const Money(10200),
            difference: const Money(200), // overage 2.00 EGP
          ),
        ],
        topProducts: [],
        expenses: [],
      );

      final checklist = EndOfDayChecklistData(
        allShiftsClosed: true,
        openShiftsCount: 0,
        isStockCountDoneToday: true,
        lastStockCountDate: DateTime(2026, 10, 24, 12, 0),
        isBackupDoneToday: true,
        lastBackupDate: DateTime(2026, 10, 24, 13, 0),
        dayReport: dummyDayReport,
      );

      // -500 + 200 = -300 piasters (-3.00 EGP)
      expect(checklist.totalCashDifference.piasters, equals(-300));
      expect(checklist.isReadyToCloseDay, isTrue);

      final notReadyChecklist = EndOfDayChecklistData(
        allShiftsClosed: false,
        openShiftsCount: 1,
        isStockCountDoneToday: false,
        isBackupDoneToday: false,
        dayReport: dummyDayReport,
      );
      expect(notReadyChecklist.isReadyToCloseDay, isFalse);
    });
  });

  group('EndOfDayScreen Widget & Flow Tests', () {
    testWidgets('shows warning and actions when shift is open and no backup taken',
        (tester) async {
      // 1. Insert an open shift
      await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'shift-open-1',
              openedBy: testOwner.id,
              deviceId: 'dev-1',
              status: 'open',
              openedAt: clock.now().subtract(const Duration(hours: 4)),
              openingCash: 5000,
            ),
          );

      await tester.pumpWidget(createWidgetUnderTest(const EndOfDayScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('نهاية اليوم'), findsOneWidget);
      expect(find.text('مهام متبقية قبل الإغلاق'), findsOneWidget);
      expect(find.text('إغلاق جميع الورديات'), findsOneWidget);
      expect(find.textContaining('يوجد 1 وردية مفتوحة حالياً'), findsOneWidget);
      expect(find.text('إغلاق الوردية'), findsOneWidget);

      expect(find.text('جرد المخزن (اختياري)'), findsOneWidget);
      expect(find.text('بدء جرد'), findsOneWidget);

      expect(find.text('نسخة احتياطية للبيانات'), findsOneWidget);
      expect(find.text('نسخ الآن'), findsOneWidget);

      // Verify KPI summary cards
      expect(find.text('صافي المبيعات'), findsOneWidget);
      expect(find.text('عدد الفواتير'), findsOneWidget);
      expect(find.text('فارق الكاش بالورديات'), findsOneWidget);
      expect(find.text('إجمالي المصروفات'), findsOneWidget);

      // Action buttons
      expect(find.text('مشاركة تقرير اليوم (PDF)'), findsOneWidget);
      expect(find.text('طباعة التقرير'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('tapping "نسخ الآن" updates backup status and triggers success snackbar',
        (tester) async {
      await tester.pumpWidget(createWidgetUnderTest(const EndOfDayScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final backupBtn = find.text('نسخ الآن');
      expect(backupBtn, findsOneWidget);

      await tester.tap(backupBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('تم تسجيل النسخة الاحتياطية لليوم بنجاح'), findsOneWidget);
      expect(settingsRepo.getString(SettingsKeys.lastBackupAt), isNotEmpty);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('shows ready status when all shifts closed and backup taken', (tester) async {
      // 1. Insert a closed shift
      await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'shift-closed-1',
              openedBy: testOwner.id,
              deviceId: 'dev-1',
              status: 'closed',
              openedAt: clock.now().subtract(const Duration(hours: 8)),
              closedAt: drift.Value(clock.now().subtract(const Duration(hours: 1))),
              closedBy: drift.Value(testOwner.id),
              openingCash: 5000,
              countedCash: const drift.Value(15000),
              expectedCash: const drift.Value(15000),
              difference: const drift.Value(0),
            ),
          );

      // 2. Set backup taken today
      await settingsRepo.setString(SettingsKeys.lastBackupAt, clock.now().toIso8601String());

      // 3. Insert a confirmed stock count today
      await db.into(db.stockCounts).insert(
            StockCountsCompanion.insert(
              uuid: 'count-today',
              number: 'C-000001',
              userId: testOwner.id,
              scope: StockCountScope.full.value,
              status: StockCountStatus.confirmed.value,
              startedAt: clock.now().subtract(const Duration(hours: 2)),
              confirmedAt: drift.Value(clock.now().subtract(const Duration(hours: 1))),
              confirmedBy: drift.Value(testOwner.id),
            ),
          );

      await tester.pumpWidget(createWidgetUnderTest(const EndOfDayScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('جاهز لإغلاق اليوم بنجاح'), findsOneWidget);
      expect(find.text('جميع ورديات اليوم مقفولة'), findsOneWidget);
      expect(find.text('تم اعتماد جرد اليوم'), findsOneWidget);
      expect(find.text('تم حفظ نسخة احتياطية اليوم'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('DashboardScreen displays prompt when today shifts are all closed',
        (tester) async {
      // Insert a closed shift for today
      await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'shift-dash-1',
              openedBy: testOwner.id,
              deviceId: 'dev-1',
              status: 'closed',
              openedAt: clock.now().subtract(const Duration(hours: 6)),
              closedAt: drift.Value(clock.now().subtract(const Duration(hours: 1))),
              closedBy: drift.Value(testOwner.id),
              openingCash: 5000,
              countedCash: const drift.Value(5000),
              expectedCash: const drift.Value(5000),
              difference: const drift.Value(0),
            ),
          );

      await tester.pumpWidget(createWidgetUnderTest(const DashboardScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('تم إغلاق ورديات اليوم — هل تود مراجعة نهاية اليوم؟'),
          findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
