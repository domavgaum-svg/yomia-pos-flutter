import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_actions.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/features/catalog/data/category_repository.dart';
import 'package:kashir_pos/features/catalog/data/unit_repository.dart';
import 'package:kashir_pos/features/catalog/domain/services/catalog_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late AuditService auditService;
  late CategoryRepository categoryRepo;
  late UnitRepository unitRepo;
  late CatalogService catalogService;
  late int testUserId;

  setUp(() async {
    db = TestDb.create();
    auditService = AuditService(db: db);
    categoryRepo = CategoryRepository(db: db, auditService: auditService);
    unitRepo = UnitRepository(db: db, auditService: auditService);
    catalogService = CatalogService(
      categoryRepository: categoryRepo,
      unitRepository: unitRepo,
      permissionService: const PermissionService(),
    );

    // Seed a user for foreign key satisfaction in audit logs
    testUserId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-uuid-1',
            name: 'المالك',
            pinHash: drift.Uint8List(32),
            pinSalt: drift.Uint8List(16),
            pinIterations: 1000,
            role: 'owner',
            createdAt: DateTime.now().toUtc(),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('CategoryRepository & Service Tests', () {
    test('Initial seed contains category "عام"', () async {
      final categories = await categoryRepo.getAllCategories();
      expect(categories.length, 1);
      expect(categories.first.name, 'عام');
      expect(categories.first.isActive, isTrue);
    });

    test('Creates category with trimmed and whitespace-collapsed name', () async {
      final cat = await catalogService.createCategory(
        userRole: UserRole.owner,
        name: '   حلويات    ومكسرات   ',
        sortOrder: 5,
        userId: testUserId,
      );

      expect(cat.name, 'حلويات ومكسرات');
      expect(cat.sortOrder, 5);
      expect(cat.isActive, isTrue);

      final all = await categoryRepo.getAllCategories();
      expect(all.length, 2);
    });

    test('Throws ValidationException on empty or too long category name', () async {
      expect(
        () => catalogService.createCategory(
          userRole: UserRole.owner,
          name: '   ',
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'category_name_required',
        )),
      );

      final tooLong = 'أ' * 121;
      expect(
        () => catalogService.createCategory(
          userRole: UserRole.owner,
          name: tooLong,
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'category_name_too_long',
        )),
      );
    });

    test('Enforces normalized uniqueness for category names', () async {
      await catalogService.createCategory(
        userRole: UserRole.owner,
        name: 'ألبان وجبن',
      );

      expect(
        () => catalogService.createCategory(
          userRole: UserRole.owner,
          name: '  ألبان   وجبن  ',
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'duplicate_category_name',
        )),
      );

      expect(
        () => catalogService.createCategory(
          userRole: UserRole.owner,
          name: 'عام',
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'duplicate_category_name',
        )),
      );
    });

    test('Updates category name and sortOrder', () async {
      final cat = await catalogService.createCategory(
        userRole: UserRole.manager,
        name: 'مشروبات',
        sortOrder: 2,
      );

      final updated = await catalogService.updateCategory(
        userRole: UserRole.manager,
        id: cat.id,
        name: 'مشروبات باردة',
        sortOrder: 1,
      );

      expect(updated.name, 'مشروبات باردة');
      expect(updated.sortOrder, 1);
    });

    test('Throws duplicate error when renaming to existing category', () async {
      final cat = await catalogService.createCategory(
        userRole: UserRole.owner,
        name: 'منظفات',
      );

      expect(
        () => catalogService.updateCategory(
          userRole: UserRole.owner,
          id: cat.id,
          name: 'عام',
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'duplicate_category_name',
        )),
      );
    });

    test('Deactivates and activates category', () async {
      final cat = await catalogService.createCategory(
        userRole: UserRole.owner,
        name: 'مجمدات',
      );

      final deactivated = await catalogService.toggleCategoryStatus(
        userRole: UserRole.owner,
        id: cat.id,
        isActive: false,
      );
      expect(deactivated.isActive, isFalse);

      final activeOnly = await categoryRepo.getAllCategories(includeInactive: false);
      expect(activeOnly.any((c) => c.name == 'مجمدات'), isFalse);

      final all = await categoryRepo.getAllCategories(includeInactive: true);
      expect(all.any((c) => c.name == 'مجمدات'), isTrue);

      final reactivated = await catalogService.toggleCategoryStatus(
        userRole: UserRole.owner,
        id: cat.id,
        isActive: true,
      );
      expect(reactivated.isActive, isTrue);
    });

    test('Deletes category if no products reference it', () async {
      final cat = await catalogService.createCategory(
        userRole: UserRole.owner,
        name: 'خضار وفواكه',
      );

      await catalogService.deleteCategory(
        userRole: UserRole.owner,
        id: cat.id,
      );

      final found = await categoryRepo.getCategoryById(cat.id);
      expect(found, isNull);
    });

    test('Prevents deleting category when active products reference it', () async {
      final cat = await catalogService.createCategory(
        userRole: UserRole.owner,
        name: 'أدوات منزلية',
      );

      final units = await unitRepo.getAllUnits();
      final baseUnit = units.first;

      // Insert product referencing category
      await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: 'prod-uuid-1',
              name: 'كوب شاي',
              nameSearch: 'كوب شاي',
              categoryId: drift.Value(cat.id),
              unitId: baseUnit.id,
              sellPrice: 1500,
              createdAt: DateTime.now().toUtc(),
              updatedAt: DateTime.now().toUtc(),
            ),
          );

      expect(
        () => catalogService.deleteCategory(
          userRole: UserRole.owner,
          id: cat.id,
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'category_has_products',
        )),
      );
    });

    test('Logs audit trail on category actions', () async {
      final cat = await catalogService.createCategory(
        userRole: UserRole.owner,
        name: 'تسالي',
        userId: testUserId,
      );

      await catalogService.toggleCategoryStatus(
        userRole: UserRole.owner,
        id: cat.id,
        isActive: false,
        userId: testUserId,
      );

      final logs = await db.select(db.auditLogs).get();
      final createLog = logs.firstWhere((l) => l.action == AuditActions.categoryCreate);
      expect(createLog.entity, 'category');
      expect(createLog.entityId, cat.id);
      expect(createLog.userId, testUserId);

      final deactLog = logs.firstWhere((l) => l.action == AuditActions.categoryDeactivate);
      expect(deactLog.entityId, cat.id);
    });

    test('Enforces cashier permission restriction on categories', () async {
      expect(
        () => catalogService.createCategory(
          userRole: UserRole.cashier,
          name: 'بسكويت',
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      expect(
        () => catalogService.updateCategory(
          userRole: UserRole.cashier,
          id: 1,
          name: 'عام جديد',
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      expect(
        () => catalogService.deleteCategory(
          userRole: UserRole.cashier,
          id: 1,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });
  });

  group('UnitRepository & Service Tests', () {
    test('Initial seed contains 10 system units', () async {
      final units = await unitRepo.getAllUnits();
      expect(units.length, 10);
      expect(units.every((u) => u.isSystem), isTrue);

      final kilo = units.firstWhere((u) => u.name == 'كيلو');
      expect(kilo.allowFraction, isTrue);

      final piece = units.firstWhere((u) => u.name == 'قطعة');
      expect(piece.allowFraction, isFalse);
    });

    test('Creates custom unit with allowFraction', () async {
      final unit = await catalogService.createUnit(
        userRole: UserRole.owner,
        name: 'شيكارة',
        allowFraction: true,
        userId: testUserId,
      );

      expect(unit.name, 'شيكارة');
      expect(unit.allowFraction, isTrue);
      expect(unit.isSystem, isFalse);

      final all = await unitRepo.getAllUnits();
      expect(all.length, 11);
    });

    test('Throws ValidationException on duplicate unit name', () async {
      expect(
        () => catalogService.createUnit(
          userRole: UserRole.owner,
          name: '  كيلو  ',
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'duplicate_unit_name',
        )),
      );
    });

    test('Updates custom unit name and allowFraction', () async {
      final unit = await catalogService.createUnit(
        userRole: UserRole.manager,
        name: 'رول',
        allowFraction: false,
      );

      final updated = await catalogService.updateUnit(
        userRole: UserRole.manager,
        id: unit.id,
        name: 'رول كبير',
        allowFraction: true,
      );

      expect(updated.name, 'رول كبير');
      expect(updated.allowFraction, isTrue);
    });

    test('Throws ValidationException when attempting to update or delete system unit', () async {
      final units = await unitRepo.getAllUnits();
      final systemUnit = units.firstWhere((u) => u.isSystem);

      expect(
        () => catalogService.updateUnit(
          userRole: UserRole.owner,
          id: systemUnit.id,
          name: 'قطعة معدلة',
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'system_unit_immutable',
        )),
      );

      expect(
        () => catalogService.deleteUnit(
          userRole: UserRole.owner,
          id: systemUnit.id,
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'cannot_delete_system_unit',
        )),
      );
    });

    test('Prevents deleting custom unit when products reference it', () async {
      final customUnit = await catalogService.createUnit(
        userRole: UserRole.owner,
        name: 'كرتونة خاصة',
        allowFraction: false,
      );

      final categories = await categoryRepo.getAllCategories();

      await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: 'prod-uuid-2',
              name: 'علبة تونة كرتونة',
              nameSearch: 'علبة تونة',
              categoryId: drift.Value(categories.first.id),
              unitId: customUnit.id,
              sellPrice: 5000,
              createdAt: DateTime.now().toUtc(),
              updatedAt: DateTime.now().toUtc(),
            ),
          );

      expect(
        () => catalogService.deleteUnit(
          userRole: UserRole.owner,
          id: customUnit.id,
        ),
        throwsA(isA<ValidationException>().having(
          (e) => e.key,
          'key',
          'unit_has_products',
        )),
      );
    });

    test('Deletes custom unit when not used by products', () async {
      final unit = await catalogService.createUnit(
        userRole: UserRole.owner,
        name: 'باكت',
      );

      await catalogService.deleteUnit(
        userRole: UserRole.owner,
        id: unit.id,
      );

      final found = await unitRepo.getUnitById(unit.id);
      expect(found, isNull);
    });

    test('Enforces cashier permission restriction on units', () async {
      expect(
        () => catalogService.createUnit(
          userRole: UserRole.cashier,
          name: 'صندوق',
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      expect(
        () => catalogService.deleteUnit(
          userRole: UserRole.cashier,
          id: 1,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });
  });
}
