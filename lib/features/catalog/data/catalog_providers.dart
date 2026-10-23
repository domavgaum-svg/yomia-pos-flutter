import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/settings/settings_providers.dart';
import '../domain/models/catalog_models.dart';
import '../domain/services/catalog_service.dart';
import 'category_repository.dart';
import 'unit_repository.dart';

final auditServiceProvider = Provider<AuditService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return AuditService(db: db);
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final auditService = ref.watch(auditServiceProvider);
  return CategoryRepository(db: db, auditService: auditService);
});

final unitRepositoryProvider = Provider<UnitRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final auditService = ref.watch(auditServiceProvider);
  return UnitRepository(db: db, auditService: auditService);
});

final permissionServiceProvider = Provider<PermissionService>((ref) {
  return const PermissionService();
});

final catalogServiceProvider = Provider<CatalogService>((ref) {
  final catRepo = ref.watch(categoryRepositoryProvider);
  final unitRepo = ref.watch(unitRepositoryProvider);
  final permService = ref.watch(permissionServiceProvider);
  return CatalogService(
    categoryRepository: catRepo,
    unitRepository: unitRepo,
    permissionService: permService,
  );
});

/// Streams all categories with their product count (including inactive).
final categoriesWithCountStreamProvider = StreamProvider<List<CategoryWithCount>>((ref) {
  final repo = ref.watch(categoryRepositoryProvider);
  return repo.watchCategoriesWithCount(includeInactive: true);
});

/// Streams only active categories (for product selection).
final activeCategoriesStreamProvider = StreamProvider<List<Category>>((ref) {
  final repo = ref.watch(categoryRepositoryProvider);
  return repo.watchCategories(includeInactive: false);
});

/// Streams all units with their product count.
final unitsWithCountStreamProvider = StreamProvider<List<UnitWithCount>>((ref) {
  final repo = ref.watch(unitRepositoryProvider);
  return repo.watchUnitsWithCount();
});

/// Streams all units.
final allUnitsStreamProvider = StreamProvider<List<Unit>>((ref) {
  final repo = ref.watch(unitRepositoryProvider);
  return repo.watchUnits();
});
