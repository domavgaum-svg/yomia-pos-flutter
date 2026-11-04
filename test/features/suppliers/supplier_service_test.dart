import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/suppliers/data/supplier_repository.dart';
import 'package:kashir_pos/features/suppliers/domain/models/supplier_models.dart';
import 'package:kashir_pos/features/suppliers/domain/services/supplier_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SupplierRepository repo;
  late SettingsRepository settingsRepo;
  late AuditService audit;
  late SupplierService service;

  late User testOwner;
  late User testCashier;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 10, 0, 0));
    repo = SupplierRepository(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.suppliersEnabled, true);

    audit = AuditService(db: db, clock: clock);
    service = SupplierService(
      supplierRepository: repo,
      auditService: audit,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );

    // Seed test users
    final now = clock.now();
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner',
            name: 'المالك أحمد',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            createdAt: now,
            updatedAt: now,
          ),
        );
    testOwner = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier',
            name: 'الكاشير محمود',
            role: 'cashier',
            pinHash: Uint8List.fromList([9, 8, 7, 6]),
            pinSalt: Uint8List.fromList([5, 4, 3, 2]),
            pinIterations: 10,
            createdAt: now,
            updatedAt: now,
          ),
        );
    testCashier = await (db.select(db.users)..where((u) => u.id.equals(cashierId))).getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  group('SupplierService CRUD & Validation Tests', () {
    test('Creating a supplier stores data and records audit log', () async {
      const input = SupplierInput(
        name: 'شركة الأهرام للمشروبات والتوزيع',
        phone: '01012345678',
        address: 'المنطقة الصناعية - 6 أكتوبر',
        notes: 'توريد أسبوعي كل يوم خميس',
      );

      final supplier = await service.createSupplier(input, operator: testOwner);

      expect(supplier.id, isPositive);
      expect(supplier.name, equals('شركة الأهرام للمشروبات والتوزيع'));
      expect(supplier.phone, equals('01012345678'));
      expect(supplier.isActive, isTrue);

      // Verify audit log
      final logs = await db.select(db.auditLogs).get();
      final createLog = logs.firstWhere((l) => l.action == 'supplier.create');
      expect(createLog.entity, equals('supplier'));
      expect(createLog.entityId, equals(supplier.id));
    });

    test('Creating supplier fails if name is empty', () async {
      const input = SupplierInput(name: '   ');

      expect(
        () => service.createSupplier(input, operator: testOwner),
        throwsA(isA<ValidationException>().having((e) => e.key, 'key', 'name_required')),
      );
    });

    test('Updating supplier updates fields and records audit log', () async {
      final created = await service.createSupplier(
        const SupplierInput(name: 'المورد القديم'),
        operator: testOwner,
      );

      final updated = await service.updateSupplier(
        created.id,
        const SupplierInput(
          name: 'المورد الجديد المطور',
          phone: '01223344556',
        ),
        operator: testOwner,
      );

      expect(updated.name, equals('المورد الجديد المطور'));
      expect(updated.phone, equals('01223344556'));

      final logs = await db.select(db.auditLogs).get();
      expect(logs.any((l) => l.action == 'supplier.update'), isTrue);
    });

    test('Deactivating and activating supplier toggles isActive and logs audit', () async {
      final created = await service.createSupplier(
        const SupplierInput(name: 'مورد مجمد'),
        operator: testOwner,
      );

      final deactivated = await service.toggleSupplierStatus(
        created.id,
        false,
        operator: testOwner,
      );
      expect(deactivated.isActive, isFalse);

      final activated = await service.toggleSupplierStatus(
        created.id,
        true,
        operator: testOwner,
      );
      expect(activated.isActive, isTrue);
    });

    test('Cashier is blocked from managing suppliers (PermissionDeniedException)', () async {
      const input = SupplierInput(name: 'مورد محاولة كاشير');

      expect(
        () => service.createSupplier(input, operator: testCashier),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('Creating supplier is blocked when suppliersEnabled flag is false', () async {
      await settingsRepo.setBool(SettingsKeys.suppliersEnabled, false);

      expect(
        () => service.createSupplier(
          const SupplierInput(name: 'مورد اختبار'),
          operator: testOwner,
        ),
        throwsA(isA<BusinessRuleException>().having((e) => e.key, 'key', 'suppliers_disabled')),
      );
    });
  });
}
