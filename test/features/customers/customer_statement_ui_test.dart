import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/features/customers/data/customer_providers.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/customers/domain/models/ledger_models.dart';
import 'package:kashir_pos/features/customers/presentation/customer_statement_screen.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

class FakeCurrentUserNotifier extends CurrentUserNotifier {
  FakeCurrentUserNotifier(this._user);
  final User? _user;
  @override
  User? build() => _user;
}

void main() {
  final testCustomer = Customer(
    id: 1,
    uuid: 'cust-1',
    name: 'عميل بيان الحساب',
    phone: '01012345678',
    address: 'القاهرة',
    creditLimit: 50000,
    isActive: true,
    createdAt: DateTime(2026, 11, 4),
    updatedAt: DateTime(2026, 11, 4),
  );

  final testCustomerWithBalance = CustomerWithBalance(
    customer: testCustomer,
    balance: Money.fromPounds(600),
  );

  final testUser = User(
    id: 1,
    uuid: 'u-1',
    name: 'الكاشير محمود',
    role: 'cashier',
    pinHash: Uint8List(32),
    pinSalt: Uint8List(16),
    pinIterations: 10,
    failedAttempts: 0,
    isActive: true,
    createdAt: DateTime(2026, 11, 4),
    updatedAt: DateTime(2026, 11, 4),
  );

  final testStatement = CustomerStatement(
    customerId: 1,
    customerName: 'عميل بيان الحساب',
    phone: '01012345678',
    address: 'القاهرة',
    openingBalance: const Money.zero(),
    closingBalance: Money.fromPounds(600),
    totalDebits: Money.fromPounds(1000),
    totalCredits: Money.fromPounds(400),
    lines: [
      StatementLine(
        id: 101,
        type: 'invoice',
        invoiceNumber: 'INV-001001',
        amount: Money.fromPounds(1000),
        runningBalance: Money.fromPounds(1000),
        userName: 'كاشير المحل',
        createdAt: DateTime(2026, 11, 1, 10, 0),
      ),
      StatementLine(
        id: 102,
        type: 'payment',
        amount: Money.fromPounds(-400),
        runningBalance: Money.fromPounds(600),
        note: 'سداد نقدي في المحل',
        userName: 'كاشير المحل',
        createdAt: DateTime(2026, 11, 3, 14, 0),
      ),
    ],
  );

  Widget createWidget() {
    return ProviderScope(
      overrides: [
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testUser)),
        openShiftStreamProvider.overrideWith((ref) => Stream.value(null)),
        customerDetailProvider(1).overrideWith((ref) => testCustomerWithBalance),
        customerFilteredStatementProvider.overrideWith(
          (ref, query) => testStatement,
        ),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: CustomerStatementScreen(customerId: 1),
      ),
    );
  }

  group('CustomerStatementScreen UI Tests', () {
    testWidgets('renders screen header, filter chips, KPI summary, and statement lines', (tester) async {
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      expect(find.text('كشف حساب العميل'), findsOneWidget);
      expect(find.text('عميل بيان الحساب'), findsOneWidget);
      expect(find.text('01012345678'), findsOneWidget);
      expect(find.text('عليه 600.00 ج.م'), findsOneWidget);

      // Filter chips
      expect(find.text('كل الحركات'), findsOneWidget);
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('هذا الأسبوع'), findsOneWidget);
      expect(find.text('هذا الشهر'), findsOneWidget);

      // KPI summary
      expect(find.text('رصيد البداية'), findsOneWidget);
      expect(find.text('المسحوبات (+)'), findsOneWidget);
      expect(find.text('المدفوعات (-)'), findsOneWidget);
      expect(find.text('الرصيد الحالي'), findsOneWidget);

      // Statement lines
      expect(find.text('فاتورة مبيعات (INV-001001)'), findsOneWidget);
      expect(find.text('+1,000.00 ج.م'), findsOneWidget);
      expect(find.text('سداد نقدي'), findsOneWidget);
      expect(find.text('-400.00 ج.م'), findsOneWidget);

      // Action buttons in AppBar
      expect(find.byIcon(Icons.print_outlined), findsOneWidget);
      expect(find.byIcon(Icons.share_outlined), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
    });

    testWidgets('tapping filter chips selects new period filter', (tester) async {
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.text('اليوم'));
      await tester.pumpAndSettle();

      final todayChip = tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'اليوم'));
      expect(todayChip.selected, isTrue);
    });
  });
}
