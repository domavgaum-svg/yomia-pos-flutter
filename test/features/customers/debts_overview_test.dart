import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/customers/data/customer_repository.dart';
import 'package:kashir_pos/features/customers/data/ledger_repository.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_service.dart';
import 'package:kashir_pos/features/customers/domain/services/ledger_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late CustomerRepository customerRepo;
  late LedgerRepository ledgerRepo;
  late CustomerService customerService;
  late LedgerService ledgerService;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late FakeClock clock;
  late User managerUser;
  late int openShiftId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 1, 10, 0));
    auditService = AuditService(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.customersEnabled, true);

    customerRepo = CustomerRepository(db: db, clock: clock);
    ledgerRepo = LedgerRepository(db: db, clock: clock);

    customerService = CustomerService(
      customerRepository: customerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );

    ledgerService = LedgerService(
      ledgerRepository: ledgerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
      db: db,
      clock: clock,
    );

    final now = clock.now();
    final managerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'manager-debts-uuid',
            name: 'المدير المسؤول',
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

    openShiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-debts-1',
            deviceId: 'POS-01',
            openedBy: managerUser.id,
            openedAt: now,
            openingCash: 50000,
            status: 'open',
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('Step 7.6 — Debts Overview (نظرة عامة على المديونيات والأعمار) Tests', () {
    test('Empty database yields zero aggregate overview', () async {
      final overview = await ledgerService.getDebtsOverview();
      expect(overview.totalReceivables, const Money.zero());
      expect(overview.totalStoreCredits, const Money.zero());
      expect(overview.debtorCount, 0);
      expect(overview.overLimitCount, 0);
      expect(overview.debtors, isEmpty);
      expect(overview.bucket0to30, const Money.zero());
      expect(overview.bucket31to60, const Money.zero());
      expect(overview.bucket61to90, const Money.zero());
      expect(overview.bucket90Plus, const Money.zero());
    });

    test('Computes aggregate receivables, aging buckets, and over-limit items correctly', () async {
      // Customer 1: Recent debt 500 EGP (10 days old -> 0..30 bucket)
      // Credit limit: 1000 EGP (Not over limit)
      final c1 = await customerService.createCustomer(
        CustomerInput(
          name: 'عميل 1 - حديث',
          phone: '01011111111',
          creditLimit: Money.fromPounds(1000),
        ),
        operator: managerUser,
      );
      await ledgerRepo.insertEntry(
        customerId: c1.id,
        type: 'invoice',
        amount: 50000,
        userId: managerUser.id,
        note: 'فاتورة بيع آجل حديثة',
        createdAt: clock.now().subtract(const Duration(days: 10)),
      );

      // Customer 2: Medium debt 1200 EGP (45 days old -> 31..60 bucket)
      // Credit limit: 1000 EGP -> Over limit by 200 EGP!
      final c2 = await customerService.createCustomer(
        CustomerInput(
          name: 'عميل 2 - متجاوز الحد',
          phone: '01122222222',
          creditLimit: Money.fromPounds(1000),
        ),
        operator: managerUser,
      );
      await ledgerRepo.insertEntry(
        customerId: c2.id,
        type: 'invoice',
        amount: 120000,
        userId: managerUser.id,
        note: 'فاتورة بيع آجل تجاوزت الحد',
        createdAt: clock.now().subtract(const Duration(days: 45)),
      );

      // Customer 3: Old debt 3000 EGP (100 days old -> 90+ bucket)
      // No credit limit set
      final c3 = await customerService.createCustomer(
        const CustomerInput(
          name: 'عميل 3 - قديم جداً',
          phone: '01233333333',
        ),
        operator: managerUser,
      );
      await ledgerRepo.insertEntry(
        customerId: c3.id,
        type: 'invoice',
        amount: 300000,
        userId: managerUser.id,
        note: 'رصيد قديم متأخر جداً',
        createdAt: clock.now().subtract(const Duration(days: 100)),
      );

      // Customer 4: Paid up customer with zero balance
      final c4 = await customerService.createCustomer(
        const CustomerInput(
          name: 'عميل 4 - خالص',
          phone: '01544444444',
        ),
        operator: managerUser,
      );
      await ledgerRepo.insertEntry(
        customerId: c4.id,
        type: 'invoice',
        amount: 40000,
        userId: managerUser.id,
        note: 'فاتورة',
        createdAt: clock.now().subtract(const Duration(days: 20)),
      );
      await ledgerRepo.insertEntry(
        customerId: c4.id,
        type: 'payment',
        amount: -40000,
        shiftId: openShiftId,
        userId: managerUser.id,
        note: 'سداد كامل',
        createdAt: clock.now().subtract(const Duration(days: 5)),
      );

      // Customer 5: Credit balance customer (-150 EGP advance deposit)
      final c5 = await customerService.createCustomer(
        const CustomerInput(
          name: 'عميل 5 - دائن بمقدم',
          phone: '01055555555',
        ),
        operator: managerUser,
      );
      await ledgerRepo.insertEntry(
        customerId: c5.id,
        type: 'payment',
        amount: -15000,
        shiftId: openShiftId,
        userId: managerUser.id,
        note: 'دفعة مقدمة',
        createdAt: clock.now(),
      );

      // Run Debts Overview calculation
      final overview = await ledgerService.getDebtsOverview();

      // Only positive debtors are included: c1 (500), c2 (1200), c3 (3000)
      expect(overview.debtorCount, 3);
      // Total receivables = 500 + 1200 + 3000 = 4700 EGP
      expect(overview.totalReceivables, Money.fromPounds(4700));
      // Store credit = 150 EGP (c5)
      expect(overview.totalStoreCredits, Money.fromPounds(150));

      // Over limit debtors: only c2 (balance 1200 > limit 1000)
      expect(overview.overLimitCount, 1);

      // Aged 90+ debtors: only c3 has 90+ days debt
      expect(overview.aged90PlusDebtors.length, 1);

      // Aggregate Aging Breakdown:
      // 0..30: 500 EGP (c1)
      // 31..60: 1200 EGP (c2)
      // 61..90: 0 EGP
      // 90+: 3000 EGP (c3)
      expect(overview.bucket0to30, Money.fromPounds(500));
      expect(overview.bucket31to60, Money.fromPounds(1200));
      expect(overview.bucket61to90, const Money.zero());
      expect(overview.bucket90Plus, Money.fromPounds(3000));

      // Verify sorting: Highest balance first (c3: 3000, c2: 1200, c1: 500)
      expect(overview.debtors.length, 3);
      expect(overview.debtors[0].customer.id, c3.id);
      expect(overview.debtors[0].balance, Money.fromPounds(3000));
      expect(overview.debtors[0].isOverLimit, isFalse);

      expect(overview.debtors[1].customer.id, c2.id);
      expect(overview.debtors[1].balance, Money.fromPounds(1200));
      expect(overview.debtors[1].isOverLimit, isTrue);
      expect(overview.debtors[1].overLimitAmount, Money.fromPounds(200));

      expect(overview.debtors[2].customer.id, c1.id);
      expect(overview.debtors[2].balance, Money.fromPounds(500));
      expect(overview.debtors[2].isOverLimit, isFalse);
    });

    test('Complex partial payments allocate chronologically across aging buckets', () async {
      final customer = await customerService.createCustomer(
        const CustomerInput(name: 'عميل تجزئة أعمار', phone: '01012345678'),
        operator: managerUser,
      );

      await ledgerRepo.insertEntry(
        customerId: customer.id,
        type: 'invoice',
        amount: 100000,
        userId: managerUser.id,
        note: 'فاتورة قديمة',
        createdAt: clock.now().subtract(const Duration(days: 100)),
      );

      await ledgerRepo.insertEntry(
        customerId: customer.id,
        type: 'invoice',
        amount: 50000,
        userId: managerUser.id,
        note: 'فاتورة جديدة',
        createdAt: clock.now().subtract(const Duration(days: 20)),
      );

      await ledgerRepo.insertEntry(
        customerId: customer.id,
        type: 'payment',
        amount: -60000,
        shiftId: openShiftId,
        userId: managerUser.id,
        note: 'سداد جزئي',
        createdAt: clock.now().subtract(const Duration(days: 10)),
      );

      final overview = await ledgerService.getDebtsOverview();
      expect(overview.debtorCount, 1);
      expect(overview.totalReceivables, Money.fromPounds(900));

      final debtor = overview.debtors.first;
      expect(debtor.balance, Money.fromPounds(900));
      expect(debtor.aging.bucket90Plus, Money.fromPounds(400));
      expect(debtor.aging.bucket0to30, Money.fromPounds(500));
      expect(debtor.aging.bucket31to60, const Money.zero());
      expect(debtor.aging.bucket61to90, const Money.zero());
    });
  });
}
