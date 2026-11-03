import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/features/customers/data/customer_providers.dart';
import 'package:kashir_pos/features/customers/domain/models/debts_overview_models.dart';
import 'package:kashir_pos/features/customers/domain/models/ledger_models.dart';
import 'package:kashir_pos/features/customers/presentation/debts_overview_screen.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

void main() {
  final customer1 = Customer(
    id: 1,
    uuid: 'c1',
    name: 'عميل عادي',
    phone: '01011111111',
    address: 'مدينة نصر',
    creditLimit: 200000, // 2000 EGP
    isActive: true,
    createdAt: DateTime(2026, 11, 1),
    updatedAt: DateTime(2026, 11, 1),
  );

  final customer2 = Customer(
    id: 2,
    uuid: 'c2',
    name: 'عميل متجاوز الحد',
    phone: '01222222222',
    address: 'المعادي',
    creditLimit: 50000, // 500 EGP
    isActive: true,
    createdAt: DateTime(2026, 11, 1),
    updatedAt: DateTime(2026, 11, 1),
  );

  final customer3 = Customer(
    id: 3,
    uuid: 'c3',
    name: 'عميل قديم متأخر',
    phone: '01133333333',
    address: 'المهندسين',
    creditLimit: null,
    isActive: true,
    createdAt: DateTime(2026, 11, 1),
    updatedAt: DateTime(2026, 11, 1),
  );

  final debtor1 = CustomerDebtItem(
    customer: customer1,
    balance: Money.fromPounds(1200),
    creditLimit: Money.fromPounds(2000),
    aging: CustomerAging(
      customerId: 1,
      customerName: 'عميل عادي',
      currentBalance: Money.fromPounds(1200),
      bucket0to30: Money.fromPounds(1200),
      bucket31to60: const Money.zero(),
      bucket61to90: const Money.zero(),
      bucket90Plus: const Money.zero(),
      unallocatedCredit: const Money.zero(),
      asOfDate: DateTime(2026, 11, 1),
    ),
  );

  final debtor2 = CustomerDebtItem(
    customer: customer2,
    balance: Money.fromPounds(900),
    creditLimit: Money.fromPounds(500),
    aging: CustomerAging(
      customerId: 2,
      customerName: 'عميل متجاوز الحد',
      currentBalance: Money.fromPounds(900),
      bucket0to30: const Money.zero(),
      bucket31to60: Money.fromPounds(900),
      bucket61to90: const Money.zero(),
      bucket90Plus: const Money.zero(),
      unallocatedCredit: const Money.zero(),
      asOfDate: DateTime(2026, 11, 1),
    ),
  );

  final debtor3 = CustomerDebtItem(
    customer: customer3,
    balance: Money.fromPounds(3500),
    creditLimit: null,
    aging: CustomerAging(
      customerId: 3,
      customerName: 'عميل قديم متأخر',
      currentBalance: Money.fromPounds(3500),
      bucket0to30: const Money.zero(),
      bucket31to60: const Money.zero(),
      bucket61to90: const Money.zero(),
      bucket90Plus: Money.fromPounds(3500),
      unallocatedCredit: const Money.zero(),
      asOfDate: DateTime(2026, 11, 1),
    ),
  );

  final mockOverviewData = DebtsOverviewData(
    totalReceivables: Money.fromPounds(5600),
    totalStoreCredits: const Money.zero(),
    debtorCount: 3,
    overLimitCount: 1,
    bucket0to30: Money.fromPounds(1200),
    bucket31to60: Money.fromPounds(900),
    bucket61to90: const Money.zero(),
    bucket90Plus: Money.fromPounds(3500),
    debtors: [debtor3, debtor1, debtor2], // Sorted descending by balance
    asOfDate: DateTime(2026, 11, 1),
  );

  Widget createWidgetUnderTest({DebtsOverviewData? data}) {
    return ProviderScope(
      overrides: [
        debtsOverviewProvider.overrideWith(
          (ref) async => data ?? mockOverviewData,
        ),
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
        home: DebtsOverviewScreen(),
      ),
    );
  }

  group('Step 7.6 — DebtsOverviewScreen UI Widget Tests', () {
    testWidgets('Renders KPI cards, aggregate aging breakdown, and debtors list',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // Verify Screen Title
      expect(find.text('إدارة المديونيات والأعمار'), findsOneWidget);

      // Verify Total Receivables KPI Card (5,600.00 ج.م)
      expect(find.text('إجمالي المديونيات المستحقة'), findsOneWidget);
      expect(find.textContaining('5,600.00'), findsWidgets);

      // Verify Aging Buckets Cards
      expect(find.text('0 - 30 يوم'), findsWidgets);
      expect(find.text('31 - 60 يوم'), findsWidgets);
      expect(find.text('61 - 90 يوم'), findsWidgets);
      expect(find.text('90+ يوم'), findsWidgets);

      // Verify All 3 customers are present
      expect(find.text('عميل قديم متأخر'), findsOneWidget);
      expect(find.text('عميل عادي'), findsOneWidget);
      expect(find.text('عميل متجاوز الحد'), findsOneWidget);

      // Verify Over limit warning banner
      expect(find.textContaining('تجاوز الحد الائتماني'), findsOneWidget);
    });

    testWidgets('Filtering by "متجاوز الحد" tab shows only over-limit customer',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // Tap tab "تجاوز الحد (1)"
      final overLimitTab = find.widgetWithText(FilterChip, 'تجاوز الحد (1)');
      expect(overLimitTab, findsOneWidget);
      await tester.tap(overLimitTab);
      await tester.pumpAndSettle();

      // Only debtor2 should be shown
      expect(find.text('عميل متجاوز الحد'), findsOneWidget);
      expect(find.text('عميل عادي'), findsNothing);
      expect(find.text('عميل قديم متأخر'), findsNothing);
    });

    testWidgets('Filtering by "+90 يوم" tab shows only 90+ aged debtor',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // Tap tab "متأخرة 90+ يوم (1)"
      final aged90Tab = find.textContaining('متأخرة 90+');
      expect(aged90Tab, findsOneWidget);
      await tester.tap(aged90Tab);
      await tester.pumpAndSettle();

      // Only debtor3 should be shown
      expect(find.text('عميل قديم متأخر'), findsOneWidget);
      expect(find.text('عميل عادي'), findsNothing);
      expect(find.text('عميل متجاوز الحد'), findsNothing);
    });

    testWidgets('Searching by customer name filters the list',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      final searchField = find.byType(TextField);
      expect(searchField, findsOneWidget);

      await tester.enterText(searchField, 'عادي');
      await tester.pumpAndSettle();

      expect(find.text('عميل عادي'), findsOneWidget);
      expect(find.text('عميل متجاوز الحد'), findsNothing);
      expect(find.text('عميل قديم متأخر'), findsNothing);
    });

    testWidgets('Shows empty state when there are no debtors',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final emptyData = DebtsOverviewData(
        totalReceivables: const Money.zero(),
        totalStoreCredits: const Money.zero(),
        debtorCount: 0,
        overLimitCount: 0,
        bucket0to30: const Money.zero(),
        bucket31to60: const Money.zero(),
        bucket61to90: const Money.zero(),
        bucket90Plus: const Money.zero(),
        debtors: [],
        asOfDate: DateTime(2026, 11, 1),
      );

      await tester.pumpWidget(createWidgetUnderTest(data: emptyData));
      await tester.pumpAndSettle();

      expect(find.text('لا توجد مديونيات مسجلة على العملاء'), findsOneWidget);
    });
  });
}
