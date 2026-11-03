import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/customers/data/customer_providers.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/sales/data/sales_providers.dart';
import 'package:kashir_pos/features/sales/domain/models/cart.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/checkout_customer_picker.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/payment_sheet.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/return_refund_split_dialog.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
  });

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 3, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.creditSalesEnabled, true);
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  Widget createTestWidget({
    required Widget child,
  }) {
    return ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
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

  group('Checkout Credit UI & Widgets', () {
    testWidgets('PaymentSheet renders cash, credit, split options and shows customer picker on credit', (tester) async {
      final cart = Cart(
        id: 'test-cart-1',
        createdAt: clock.now(),
        lines: const [
          CartLine(
            id: 'l1',
            productId: 1,
            productName: 'منتج تجريبي',
            unitName: 'علبة',
            unitPrice: Money(15000), // 150.00 EGP
            qty: Qty(1000),
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
          customersStreamProvider.overrideWith((ref) => Stream.value([])),
        ],
      );

      container.read(cartNotifierProvider.notifier).loadCart(cart);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            locale: Locale('ar'),
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: [Locale('ar'), Locale('en')],
            home: Scaffold(body: PaymentSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check payment options
      expect(find.text('نقدًا'), findsOneWidget);
      expect(find.text('آجل'), findsOneWidget);
      expect(find.text('جزئي'), findsOneWidget);

      // Select 'آجل' (credit)
      await tester.tap(find.text('آجل'));
      await tester.pumpAndSettle();

      // Customer picker prompt appears
      expect(find.text('اختر العميل (مطلوب للآجل والجزئي)'), findsOneWidget);

      // Click confirm without customer -> validation message shown
      await tester.tap(find.textContaining('تسجيل كفاتورة آجلة'));
      await tester.pumpAndSettle();

      expect(find.text('يجب اختيار عميل للبيع الآجل أو الجزئي'), findsOneWidget);

      container.dispose();
    });

    testWidgets('CheckoutCustomerPicker renders selected customer and debt breakdown', (tester) async {
      final sampleCustomer = Customer(
        id: 42,
        uuid: 'cust-42',
        name: 'محمد عبد الله',
        phone: '01012345678',
        creditLimit: 100000, // 1,000.00 EGP
        isActive: true,
        createdAt: clock.now(),
        updatedAt: clock.now(),
      );

      final customerWithBalance = CustomerWithBalance(
        customer: sampleCustomer,
        balance: Money.fromPounds(300), // currently owes 300.00 EGP
      );

      CustomerWithBalance? selected = customerWithBalance;

      await tester.pumpWidget(
        createTestWidget(
          child: StatefulBuilder(
            builder: (context, setState) {
              return CheckoutCustomerPicker(
                selectedCustomer: selected,
                onCustomerChanged: (c) => setState(() => selected = c),
                requestedCredit: Money.fromPounds(200), // requesting 200.00 EGP credit
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('محمد عبد الله'), findsOneWidget);
      expect(find.text('01012345678'), findsOneWidget);
      expect(find.text('الرصيد الحالي'), findsOneWidget);
      expect(find.text('عليه: 300.00 ج.م'), findsOneWidget);
      expect(find.text('الحد الائتماني'), findsOneWidget);
      expect(find.text('1,000.00 ج.م'), findsOneWidget);
      expect(find.text('الرصيد بعد الفاتورة'), findsOneWidget);
      expect(find.text('عليه: 500.00 ج.م'), findsOneWidget);
    });

    testWidgets('ReturnRefundSplitDialog allows choosing refund options', (tester) async {
      final customer = Customer(
        id: 10,
        uuid: 'cust-10',
        name: 'حسام الشريف',
        isActive: true,
        createdAt: clock.now(),
        updatedAt: clock.now(),
      );

      int? result;

      await tester.pumpWidget(
        createTestWidget(
          child: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () async {
                  result = await ReturnRefundSplitDialog.show(
                    context,
                    customer: customer,
                    currentDebt: Money.fromPounds(500),
                    totalRefund: Money.fromPounds(200),
                  );
                },
                child: const Text('Open Dialog'),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open dialog
      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('توزيع مستحقات المرتجع'), findsOneWidget);
      expect(find.text('حسام الشريف'), findsOneWidget);
      expect(find.text('500.00 ج.م'), findsOneWidget); // current debt
      expect(find.textContaining('200.00'), findsAtLeastNWidgets(1)); // return total

      expect(find.text('تخفيض المديونية أولاً (الموصى به)'), findsOneWidget);
      expect(find.text('استرداد نقدي كامل'), findsOneWidget);
      expect(find.text('تخصيص يدوي'), findsOneWidget);

      // Default is debt reduction first (cash = 0)
      await tester.tap(find.text('تأكيد المرتجع'));
      await tester.pumpAndSettle();

      expect(result, 0); // 0 piasters cash, full 200.00 EGP debt reduction
    });
  });
}
