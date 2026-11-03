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
import 'package:kashir_pos/features/customers/domain/services/ledger_service.dart';
import 'package:kashir_pos/features/customers/presentation/widgets/customer_payment_sheet.dart';
import 'package:kashir_pos/features/customers/presentation/widgets/payment_success_dialog.dart';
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
    name: 'أحمد محمود',
    phone: '01012345678',
    address: 'القاهرة',
    creditLimit: 50000,
    isActive: true,
    createdAt: DateTime(2026, 11, 4),
    updatedAt: DateTime(2026, 11, 4),
  );

  final testCustomerWithBalance = CustomerWithBalance(
    customer: testCustomer,
    balance: Money.fromPounds(350), // owes 350.00 EGP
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

  final testShift = Shift(
    id: 10,
    uuid: 's-10',
    deviceId: 'POS-01',
    openedBy: 1,
    openedAt: DateTime(2026, 11, 4, 9, 0),
    openingCash: 50000,
    status: 'open',
  );

  Widget createWidget({
    required Widget child,
    bool hasShift = true,
    LedgerService? ledgerService,
  }) {
    return ProviderScope(
      overrides: [
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testUser)),
        openShiftStreamProvider.overrideWith(
          (ref) => Stream<Shift?>.value(hasShift ? testShift : null),
        ),
        if (ledgerService != null)
          ledgerServiceProvider.overrideWithValue(ledgerService),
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
        home: Scaffold(
          body: child,
        ),
      ),
    );
  }

  group('CustomerPaymentSheet Widget Tests', () {
    testWidgets('renders customer info, debt balance, and quick chips correctly', (tester) async {
      await tester.pumpWidget(
        createWidget(
          child: CustomerPaymentSheet(customer: testCustomerWithBalance),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('سداد حساب عميل'), findsOneWidget);
      expect(find.text('أحمد محمود'), findsOneWidget);
      expect(find.text('01012345678'), findsOneWidget);
      expect(find.text('عليه 350.00 ج.م'), findsOneWidget);
      expect(find.text('سداد كامل الحساب (350.00 ج.م)'), findsOneWidget);
      expect(find.text('+50 ج.م'), findsOneWidget);
      expect(find.text('+100 ج.م'), findsOneWidget);
      expect(find.text('+200 ج.م'), findsOneWidget);
    });

    testWidgets('tapping full balance chip populates amount and updates projected balance', (tester) async {
      await tester.pumpWidget(
        createWidget(
          child: CustomerPaymentSheet(customer: testCustomerWithBalance),
        ),
      );
      await tester.pumpAndSettle();

      // Tap full balance chip
      await tester.tap(find.text('سداد كامل الحساب (350.00 ج.م)'));
      await tester.pumpAndSettle();

      // Controller should have 350.00
      expect(find.text('350.00'), findsOneWidget);
      // Projected balance: 350 - 350 = 0.00 (مسوّى)
      expect(find.text('0.00 ج.م'), findsOneWidget);
      expect(find.textContaining('مسوّى'), findsOneWidget);
    });

    testWidgets('entering partial payment shows remaining debt projected', (tester) async {
      await tester.pumpWidget(
        createWidget(
          child: CustomerPaymentSheet(customer: testCustomerWithBalance),
        ),
      );
      await tester.pumpAndSettle();

      // Enter 150
      await tester.enterText(find.byType(TextFormField).first, '150');
      await tester.pumpAndSettle();

      // Remaining projected debt: 350 - 150 = 200.00
      expect(find.text('المتبقي على العميل بعد السداد:'), findsOneWidget);
      expect(find.text('عليه 200.00 ج.م'), findsOneWidget);
    });

    testWidgets('when no shift is open, warning is displayed and submit button is disabled', (tester) async {
      await tester.pumpWidget(
        createWidget(
          hasShift: false, // No open shift
          child: CustomerPaymentSheet(customer: testCustomerWithBalance),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('لا توجد وردية مفتوحة لتسجيل السداد النقدية في الدرج. يرجى فتح الوردية أولاً.'),
        findsOneWidget,
      );

      // Submit button should be disabled
      final buttonFinder = find.widgetWithText(ElevatedButton, 'تأكيد واستلام النقدية');
      final button = tester.widget<ElevatedButton>(buttonFinder);
      expect(button.onPressed, isNull);
    });
  });

  group('PaymentSuccessDialog Widget Tests', () {
    testWidgets('renders received amount, remaining balance, and print options', (tester) async {
      final paymentResult = CustomerPaymentResult(
        customerId: 1,
        customerName: 'أحمد محمود',
        balance: Money.fromPounds(200),
        ledgerId: 77,
        amount: Money.fromPounds(150),
        previousBalance: Money.fromPounds(350),
        shiftId: 10,
        operatorId: 1,
        operatorName: 'الكاشير محمود',
        createdAt: DateTime(2026, 11, 4, 10, 30),
      );

      await tester.pumpWidget(
        createWidget(
          child: PaymentSuccessDialog(payment: paymentResult),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تم تسجيل السداد بنجاح'), findsOneWidget);
      expect(find.text('سند رقم: #PAY-77'), findsOneWidget);
      expect(find.text('المبلغ المستلم نقداً'), findsOneWidget);
      expect(find.text('عليه 200.00 ج.م'), findsOneWidget);
      expect(find.text('طباعة إيصال (80 مم)'), findsOneWidget);
      expect(find.text('مشاركة سند قبض (A4)'), findsOneWidget);
      expect(find.text('إغلاق'), findsOneWidget);
    });
  });
}
