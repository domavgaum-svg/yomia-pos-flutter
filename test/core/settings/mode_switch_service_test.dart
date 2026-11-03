import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/settings/mode_switch_service.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/customers/data/customer_repository.dart';
import 'package:kashir_pos/features/customers/data/ledger_repository.dart';
import 'package:kashir_pos/features/customers/domain/models/customer_models.dart';
import 'package:kashir_pos/features/customers/domain/services/customer_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late SettingsRepository settingsRepo;
  late CustomerRepository customerRepo;
  late LedgerRepository ledgerRepo;
  late CustomerService customerService;
  late ModeSwitchService modeSwitchService;
  late User ownerUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 10, 0));
    auditService = AuditService(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    customerRepo = CustomerRepository(db: db, clock: clock);
    ledgerRepo = LedgerRepository(db: db, clock: clock);

    customerService = CustomerService(
      customerRepository: customerRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );

    modeSwitchService = ModeSwitchService(
      settingsRepo: settingsRepo,
      ledgerRepo: ledgerRepo,
      auditService: auditService,
    );

    final now = clock.now();
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'owner-uuid',
            name: 'صاحب العمل',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            role: 'owner',
            createdAt: now,
            updatedAt: now,
          ),
        );
    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(ownerId)))
        .getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  group('Step 8.1 — ModeSwitchService & Wholesale Infrastructure Tests', () {
    test('Default mode starts as retail with retail flags preset', () {
      final flags = settingsRepo.getFeatureFlags();
      expect(flags.mode, AppMode.retail);
      expect(flags.isRetail, isTrue);
      expect(flags.isWholesale, isFalse);
      expect(flags.customersEnabled, isFalse);
      expect(flags.creditSalesEnabled, isFalse);
      expect(flags.wholesalePriceEnabled, isFalse);
      expect(flags.packagesEnabled, isFalse);
      expect(flags.defaultPriceTier, 'retail');
      expect(flags.receiptFormat, 'thermal80');
    });

    test('Switching to wholesale applies wholesale preset flags and audits action', () async {
      await modeSwitchService.switchMode(AppMode.wholesale, operator: ownerUser);

      final flags = settingsRepo.getFeatureFlags();
      expect(flags.mode, AppMode.wholesale);
      expect(flags.isWholesale, isTrue);
      expect(flags.isRetail, isFalse);
      expect(flags.customersEnabled, isTrue);
      expect(flags.creditSalesEnabled, isTrue);
      expect(flags.wholesalePriceEnabled, isTrue);
      expect(flags.packagesEnabled, isTrue);
      expect(flags.suppliersEnabled, isTrue);
      expect(flags.stockReceiptsEnabled, isTrue);
      expect(flags.priceEditAtSale, isTrue);
      expect(flags.allowNegativeStock, isFalse);
      expect(flags.defaultPriceTier, 'wholesale');
      expect(flags.receiptFormat, 'a4');

      // Verify audit log
      final auditEntries = await db.select(db.auditLogs).get();
      final modeSwitchEntry = auditEntries.firstWhere(
        (e) => e.action == 'settings.mode_switched',
      );
      expect(modeSwitchEntry.userId, ownerUser.id);
      expect(modeSwitchEntry.entity, 'settings');
      expect(modeSwitchEntry.details, contains('wholesale'));
    });

    test('Switching from wholesale to retail is REFUSED if customer has active debt', () async {
      // 1. Activate wholesale mode
      await modeSwitchService.switchMode(AppMode.wholesale, operator: ownerUser);

      // 2. Create customer with credit sale debt
      final customer = await customerService.createCustomer(
        const CustomerInput(
          name: 'عميل تاجر تجزئة مدين',
          phone: '01012345678',
        ),
        operator: ownerUser,
      );

      await ledgerRepo.insertEntry(
        customerId: customer.id,
        type: 'invoice',
        amount: 75000, // 750.00 EGP debt
        userId: ownerUser.id,
        note: 'فاتورة بيع آجل في وضع الجملة',
        createdAt: clock.now(),
      );

      // Verify balance is positive (owes money)
      final balance = await ledgerRepo.getBalance(customer.id);
      expect(balance, Money.fromPounds(750));

      // 3. Attempting to switch to retail must throw BusinessRuleException
      expect(
        () => modeSwitchService.switchMode(AppMode.retail, operator: ownerUser),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.key,
            'key',
            'active_customer_balances_exist',
          ),
        ),
      );

      // Flags must remain wholesale!
      expect(settingsRepo.getFeatureFlags().mode, AppMode.wholesale);
    });

    test('Disabling customers or creditSales directly is REFUSED if active balances exist', () async {
      await modeSwitchService.switchMode(AppMode.wholesale, operator: ownerUser);

      final customer = await customerService.createCustomer(
        const CustomerInput(name: 'عميل آجل', phone: '01122334455'),
        operator: ownerUser,
      );

      await ledgerRepo.insertEntry(
        customerId: customer.id,
        type: 'invoice',
        amount: 20000,
        userId: ownerUser.id,
        createdAt: clock.now(),
      );

      // Attempt to disable credit_sales_enabled
      expect(
        () => modeSwitchService.setSetting(
          SettingsKeys.creditSalesEnabled,
          '0',
          operator: ownerUser,
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.key,
            'key',
            'active_customer_balances_exist',
          ),
        ),
      );

      // Attempt to disable customers_enabled
      expect(
        () => modeSwitchService.setSetting(
          SettingsKeys.customersEnabled,
          '0',
          operator: ownerUser,
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.key,
            'key',
            'active_customer_balances_exist',
          ),
        ),
      );
    });

    test('Switching to retail SUCCEEDS after debt is fully settled', () async {
      await modeSwitchService.switchMode(AppMode.wholesale, operator: ownerUser);

      final customer = await customerService.createCustomer(
        const CustomerInput(name: 'عميل مسدد', phone: '01233445566'),
        operator: ownerUser,
      );

      final shiftId = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: 'shift-wh-1',
              deviceId: 'POS-01',
              openedBy: ownerUser.id,
              openedAt: clock.now(),
              openingCash: 50000,
              status: 'open',
            ),
          );

      // Debt 300 EGP
      await ledgerRepo.insertEntry(
        customerId: customer.id,
        type: 'invoice',
        amount: 30000,
        userId: ownerUser.id,
        createdAt: clock.now(),
      );

      // Full payment 300 EGP
      await ledgerRepo.insertEntry(
        customerId: customer.id,
        type: 'payment',
        amount: -30000,
        shiftId: shiftId,
        userId: ownerUser.id,
        createdAt: clock.now(),
      );

      final balance = await ledgerRepo.getBalance(customer.id);
      expect(balance, const Money.zero());

      // Now switching to retail succeeds!
      await modeSwitchService.switchMode(AppMode.retail, operator: ownerUser);
      expect(settingsRepo.getFeatureFlags().mode, AppMode.retail);
    });

    test('Updating individual setting succeeds and audits change', () async {
      await modeSwitchService.setSetting(
        SettingsKeys.allowNegativeStock,
        '0',
        operator: ownerUser,
      );

      expect(settingsRepo.getFeatureFlags().allowNegativeStock, isFalse);

      final auditEntries = await db.select(db.auditLogs).get();
      final flagEntry = auditEntries.firstWhere(
        (e) => e.action == 'settings.flag_updated',
      );
      expect(flagEntry.userId, ownerUser.id);
      expect(flagEntry.details, contains('allow_negative_stock'));
    });
  });
}
