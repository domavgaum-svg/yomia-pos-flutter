import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/customers/data/customer_repository.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late SettingsRepository settingsRepo;
  late CustomerRepository customerRepo;
  late CustomerService service;

  late User managerUser;
  late User cashierUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    // Enable customers in settings
    await settingsRepo.setBool(SettingsKeys.customersEnabled, true);

    customerRepo = CustomerRepository(db: db, clock: clock);
    service = CustomerService(
      customerRepository: customerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );

    // Insert test users
    final now = clock.now();
    final managerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'manager-uuid',
            name: 'المدير سامي',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            role: 'manager',
            createdAt: now,
            updatedAt: now,
          ),
        );
    managerUser = await (db.select(db.users)..where((u) => u.id.equals(managerId)))
        .getSingle();

    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'cashier-uuid',
            name: 'الكاشير محمود',
            pinHash: Uint8List.fromList([9, 8, 7, 6]),
            pinSalt: Uint8List.fromList([5, 4, 3, 2]),
            pinIterations: 10,
            role: 'cashier',
            createdAt: now,
            updatedAt: now,
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(cashierId)))
        .getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  group('CustomerService & CustomerRepository Tests', () {
    test('createCustomer without opening balance succeeds with zero balance', () async {
      final input = CustomerInput(
        name: 'عميل التجربة 1',
        phone: '01012345678',
        address: 'القاهرة، المعادي',
        creditLimit: Money.fromPounds(2000),
        notes: 'عميل منتظم',
      );

      final created = await service.createCustomer(input, operator: cashierUser);

      expect(created.id, isPositive);
      expect(created.name, 'عميل التجربة 1');
      expect(created.phone, '01012345678');
      expect(created.address, 'القاهرة، المعادي');
      expect(created.creditLimit, Money.fromPounds(2000));
      expect(created.balance, const Money.zero());
      expect(created.isActive, isTrue);
      expect(created.hasDebt, isFalse);
      expect(created.hasZeroBalance, isTrue);

      // Verify audit log
      final logs = await db.select(db.auditLogs).get();
      expect(logs.any((l) => l.action == 'customer.create'), isTrue);
    });

    test('createCustomer with opening balance (debt) records ledger entry and balance', () async {
      final input = CustomerInput(
        name: 'عميل مدين',
        phone: '01122334455',
        creditLimit: Money.fromPounds(5000),
        openingBalance: Money.fromPounds(1000), // 1,000.00 EGP debt
        openingBalanceNote: 'رصيد دفتر قديم',
      );

      final created = await service.createCustomer(input, operator: managerUser);

      expect(created.balance, Money.fromPounds(1000));
      expect(created.hasDebt, isTrue);
      expect(created.isOverLimit, isFalse);

      // Verify customer_ledger row
      final ledgerRows = await (db.select(db.customerLedger)
            ..where((l) => l.customerId.equals(created.id)))
          .get();
      expect(ledgerRows.length, 1);
      expect(ledgerRows.first.type, 'opening_balance');
      expect(ledgerRows.first.amount, 100000); // 1,000 EGP in piasters
      expect(ledgerRows.first.note, 'رصيد دفتر قديم');
      expect(ledgerRows.first.userId, managerUser.id);
    });

    test('createCustomer with opening credit balance (negative amount) succeeds', () async {
      final input = CustomerInput(
        name: 'عميل دائن',
        phone: '01233445566',
        openingBalance: -Money.fromPounds(350), // 350 EGP credit in customer's favor
      );

      final created = await service.createCustomer(input, operator: managerUser);

      expect(created.balance, -Money.fromPounds(350));
      expect(created.hasCredit, isTrue);
      expect(created.hasDebt, isFalse);
    });

    test('cashier cannot record opening balance on customer creation', () async {
      final input = CustomerInput(
        name: 'عميل محظور',
        openingBalance: Money.fromPounds(500),
      );

      expect(
        () => service.createCustomer(input, operator: cashierUser),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('empty customer name throws ValidationException', () async {
      const input = CustomerInput(name: '   ');

      expect(
        () => service.createCustomer(input, operator: managerUser),
        throwsA(isA<ValidationException>()),
      );
    });

    test('negative credit limit throws ValidationException', () async {
      final input = CustomerInput(
        name: 'عميل سليم',
        creditLimit: -Money.fromPounds(100),
      );

      expect(
        () => service.createCustomer(input, operator: managerUser),
        throwsA(isA<ValidationException>()),
      );
    });

    test('disabled customers_enabled flag blocks service calls', () async {
      await settingsRepo.setBool(SettingsKeys.customersEnabled, false);

      final input = const CustomerInput(name: 'عميل');

      expect(
        () => service.createCustomer(input, operator: managerUser),
        throwsA(isA<BusinessRuleException>()),
      );

      expect(
        () => service.searchCustomers('query'),
        throwsA(isA<BusinessRuleException>()),
      );
    });

    test('searchCustomers matches normalized Arabic and phone digits', () async {
      await service.createCustomer(
        const CustomerInput(name: 'أحمد محمود', phone: '01012345678'),
        operator: managerUser,
      );
      await service.createCustomer(
        const CustomerInput(name: 'مياه معدنية الهدى', phone: '01299887766'),
        operator: managerUser,
      );
      await service.createCustomer(
        const CustomerInput(name: 'إبراهيم علي', phone: '01555443322'),
        operator: managerUser,
      );

      // Search normalized Alef
      final searchAlef = await service.searchCustomers('احمد');
      expect(searchAlef.length, 1);
      expect(searchAlef.first.name, 'أحمد محمود');

      // Search normalized Teh Marbuta
      final searchTeh = await service.searchCustomers('معدنيه');
      expect(searchTeh.length, 1);
      expect(searchTeh.first.name, 'مياه معدنية الهدى');

      // Search phone with Western digits
      final searchPhone = await service.searchCustomers('9988');
      expect(searchPhone.length, 1);
      expect(searchPhone.first.name, 'مياه معدنية الهدى');

      // Search phone with Arabic-Indic digits
      final searchIndicPhone = await service.searchCustomers('٠١٥٥٥');
      expect(searchIndicPhone.length, 1);
      expect(searchIndicPhone.first.name, 'إبراهيم علي');
    });

    test('filter by onlyWithDebt and onlyWithCredit works properly', () async {
      await service.createCustomer(
        CustomerInput(
          name: 'عميل عليه دين',
          openingBalance: Money.fromPounds(200),
        ),
        operator: managerUser,
      );
      await service.createCustomer(
        CustomerInput(
          name: 'عميل له رصيد',
          openingBalance: -Money.fromPounds(150),
        ),
        operator: managerUser,
      );
      await service.createCustomer(
        const CustomerInput(name: 'عميل حسابه خالص'),
        operator: managerUser,
      );

      final debtOnly = await customerRepo.getCustomersWithBalance(
        const CustomerFilter(onlyWithDebt: true),
      );
      expect(debtOnly.length, 1);
      expect(debtOnly.first.name, 'عميل عليه دين');

      final creditOnly = await customerRepo.getCustomersWithBalance(
        const CustomerFilter(onlyWithCredit: true),
      );
      expect(creditOnly.length, 1);
      expect(creditOnly.first.name, 'عميل له رصيد');

      final allActive = await customerRepo.getCustomersWithBalance(
        const CustomerFilter(onlyActive: true),
      );
      expect(allActive.length, 3);
    });

    test('updateCustomer updates details and audits changes', () async {
      final created = await service.createCustomer(
        const CustomerInput(name: 'محمد شريف', phone: '01000000000'),
        operator: managerUser,
      );

      final updated = await service.updateCustomer(
        created.id,
        CustomerInput(
          name: 'محمد شريف عبد الله',
          phone: '01099999999',
          creditLimit: Money.fromPounds(3000),
          notes: 'تحديث بيانات',
        ),
        operator: managerUser,
      );

      expect(updated.name, 'محمد شريف عبد الله');
      expect(updated.phone, '01099999999');
      expect(updated.creditLimit, Money.fromPounds(3000));
      expect(updated.notes, 'تحديث بيانات');

      // Cashier cannot change credit limit
      expect(
        () => service.updateCustomer(
          created.id,
          CustomerInput(
            name: 'محمد شريف عبد الله',
            creditLimit: Money.fromPounds(5000),
          ),
          operator: cashierUser,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('deactivate customer blocked when balance is non-zero (Golden Rule 9)', () async {
      final customerWithDebt = await service.createCustomer(
        CustomerInput(
          name: 'عميل عليه مديونية',
          openingBalance: Money.fromPounds(400),
        ),
        operator: managerUser,
      );

      // Attempting to deactivate via setCustomerActive
      expect(
        () => service.setCustomerActive(
          customerWithDebt.id,
          false,
          operator: managerUser,
        ),
        throwsA(isA<BusinessRuleException>()),
      );

      // Attempting to deactivate via updateCustomer
      expect(
        () => service.updateCustomer(
          customerWithDebt.id,
          const CustomerInput(name: 'عميل عليه مديونية', isActive: false),
          operator: managerUser,
        ),
        throwsA(isA<BusinessRuleException>()),
      );

      // Still active
      final fetched = await customerRepo.getCustomerWithBalance(customerWithDebt.id);
      expect(fetched!.isActive, isTrue);
    });

    test('deactivate and re-activate customer when balance is zero succeeds', () async {
      final zeroBalanceCustomer = await service.createCustomer(
        const CustomerInput(name: 'عميل خالص'),
        operator: managerUser,
      );

      // Deactivate
      await service.setCustomerActive(
        zeroBalanceCustomer.id,
        false,
        operator: managerUser,
      );

      var fetched =
          await customerRepo.getCustomerWithBalance(zeroBalanceCustomer.id);
      expect(fetched!.isActive, isFalse);

      // Re-activate
      await service.setCustomerActive(
        zeroBalanceCustomer.id,
        true,
        operator: managerUser,
      );

      fetched =
          await customerRepo.getCustomerWithBalance(zeroBalanceCustomer.id);
      expect(fetched!.isActive, isTrue);
    });

    test('quickCreate creates customer with minimal fields and returns CustomerWithBalance', () async {
      final quick = await service.quickCreate(
        name: 'عميل سريع كاشير',
        phone: '01111111111',
        creditLimit: Money.fromPounds(1500),
        operator: cashierUser,
      );

      expect(quick.id, isPositive);
      expect(quick.name, 'عميل سريع كاشير');
      expect(quick.phone, '01111111111');
      expect(quick.creditLimit, Money.fromPounds(1500));
      expect(quick.balance, const Money.zero());
    });
  });
}
