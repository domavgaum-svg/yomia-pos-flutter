import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/customers/data/customer_providers.dart';
import 'package:kashir_pos/features/customers/data/customer_repository.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_service.dart';
import 'package:kashir_pos/features/customers/presentation/customers_list_screen.dart';
import 'package:kashir_pos/features/customers/presentation/widgets/customer_detail_sheet.dart';
import 'package:kashir_pos/features/customers/presentation/widgets/customer_form_sheet.dart';
import 'package:kashir_pos/features/customers/presentation/widgets/customer_tile.dart';

import '../../helpers/test_db.dart';

class _FakeCurrentUserNotifier extends CurrentUserNotifier {
  _FakeCurrentUserNotifier(this._user);
  final User? _user;

  @override
  User? build() => _user;
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late CustomerRepository customerRepo;
  late CustomerService customerService;
  late User testOwnerUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    auditService = AuditService(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.customersEnabled, true);

    customerRepo = CustomerRepository(db: db, clock: clock);
    customerService = CustomerService(
      customerRepository: customerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );

    final now = clock.now();
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'owner-uuid',
            name: 'المالك سامح',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            role: 'owner',
            createdAt: now,
            updatedAt: now,
          ),
        );
    testOwnerUser = await (db.select(db.users)..where((u) => u.id.equals(ownerId)))
        .getSingle();
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  Widget createWidget(
    Widget child, {
    List<CustomerWithBalance>? customersOverride,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        customerRepositoryProvider.overrideWithValue(customerRepo),
        customerServiceProvider.overrideWithValue(customerService),
        currentUserProvider.overrideWith(() => _FakeCurrentUserNotifier(testOwnerUser)),
        if (customersOverride != null)
          customersStreamProvider.overrideWith(
            (ref) => Stream.value(customersOverride),
          ),
      ],
      child: MaterialApp(
        home: child,
      ),
    );
  }

  group('Customer Widgets & UI Tests', () {
    testWidgets('CustomersListScreen renders empty state when no customers exist',
        (tester) async {
      await tester.pumpWidget(
        createWidget(
          const CustomersListScreen(),
          customersOverride: <CustomerWithBalance>[],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('العملاء وحسابات الآجل'), findsOneWidget);
      expect(find.text('لا يوجد عملاء مسجلين بعد'), findsOneWidget);
      expect(find.text('عميل جديد'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('CustomerTile renders active customer with debt, credit and overlimit',
        (tester) async {
      // 1. Debt customer
      final debtCust = CustomerWithBalance(
        customer: Customer(
          id: 1,
          uuid: 'c1',
          name: 'عميل بالدين',
          phone: '01011112222',
          address: 'المعادي',
          creditLimit: 100000, // 1000 EGP
          notes: null,
          isActive: true,
          createdAt: DateTime.utc(2026, 10, 24),
          updatedAt: DateTime.utc(2026, 10, 24),
        ),
        balance: Money.fromPounds(1500), // Over limit!
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomerTile(
              customerWithBalance: debtCust,
              onTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('عميل بالدين'), findsOneWidget);
      expect(find.text('01011112222'), findsOneWidget);
      expect(find.text('عليه 1,500.00 ج.م'), findsOneWidget);
      expect(find.text('تجاوز الحد'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('CustomerFormSheet creates customer and saves to repository',
        (tester) async {
      await tester.pumpWidget(createWidget(const CustomerFormSheet()));
      await tester.pumpAndSettle();

      expect(find.text('إضافة عميل جديد'), findsOneWidget);
      expect(find.text('اسم العميل *'), findsOneWidget);

      // Enter customer name
      await tester.enterText(
        find.widgetWithText(TextFormField, 'اسم العميل *'),
        'عميل جديد من الشيت',
      );

      // Enter phone
      await tester.enterText(
        find.widgetWithText(TextFormField, 'رقم الهاتف (اختياري)'),
        '01234567890',
      );

      // Scroll and tap submit
      await tester.scrollUntilVisible(
        find.text('إضافة العميل'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('إضافة العميل'));
      await tester.pumpAndSettle();

      // Check DB
      final customers = await customerRepo.getCustomersWithBalance(
        const CustomerFilter(onlyActive: true),
      );
      expect(customers.any((c) => c.name == 'عميل جديد من الشيت'), isTrue);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('CustomerDetailSheet renders contact and balance cards correctly',
        (tester) async {
      final cust = CustomerWithBalance(
        customer: Customer(
          id: 5,
          uuid: 'c5',
          name: 'محل البركة',
          phone: '01098765432',
          address: 'شارع الهرم، الجيزة',
          creditLimit: 500000,
          notes: 'مواعيد السداد الخميس من كل أسبوع',
          isActive: true,
          createdAt: DateTime.utc(2026, 10, 24),
          updatedAt: DateTime.utc(2026, 10, 24),
        ),
        balance: Money.fromPounds(750),
      );

      await tester.pumpWidget(
        createWidget(CustomerDetailSheet(initialCustomer: cust)),
      );
      await tester.pumpAndSettle();

      expect(find.text('تفاصيل العميل'), findsOneWidget);
      expect(find.text('محل البركة'), findsOneWidget);
      expect(find.text('01098765432'), findsOneWidget);
      expect(find.text('شارع الهرم، الجيزة'), findsOneWidget);
      expect(find.text('مستحق على العميل (مديونية)'), findsOneWidget);
      expect(find.text('عليه 750.00 ج.م'), findsOneWidget);
      expect(find.text('تعديل البيانات'), findsOneWidget);
      expect(find.text('إيقاف الحساب'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });
}
