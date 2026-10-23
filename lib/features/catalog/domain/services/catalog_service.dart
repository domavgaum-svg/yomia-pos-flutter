import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../data/category_repository.dart';
import '../../data/unit_repository.dart';
import '../models/catalog_models.dart';

class CatalogService {
  const CatalogService({
    required this.categoryRepository,
    required this.unitRepository,
    this.permissionService = const PermissionService(),
  });

  final CategoryRepository categoryRepository;
  final UnitRepository unitRepository;
  final PermissionService permissionService;

  // ---------------------------------------------------------------------------
  // Categories
  // ---------------------------------------------------------------------------

  Stream<List<Category>> watchCategories({bool includeInactive = false}) {
    return categoryRepository.watchCategories(includeInactive: includeInactive);
  }

  Stream<List<CategoryWithCount>> watchCategoriesWithCount({bool includeInactive = false}) {
    return categoryRepository.watchCategoriesWithCount(includeInactive: includeInactive);
  }

  Future<List<Category>> getAllCategories({bool includeInactive = false}) {
    return categoryRepository.getAllCategories(includeInactive: includeInactive);
  }

  Future<Category?> getCategoryById(int id) {
    return categoryRepository.getCategoryById(id);
  }

  Future<Category> createCategory({
    required UserRole userRole,
    required String name,
    int sortOrder = 0,
    int? userId,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.manageCatalog,
      message: 'ليس لديك صلاحية لإضافة أقسام جديدة',
    );

    return categoryRepository.createCategory(
      name: name,
      sortOrder: sortOrder,
      userId: userId,
    );
  }

  Future<Category> updateCategory({
    required UserRole userRole,
    required int id,
    String? name,
    int? sortOrder,
    bool? isActive,
    int? userId,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.manageCatalog,
      message: 'ليس لديك صلاحية لتعديل بيانات القسم',
    );

    return categoryRepository.updateCategory(
      id,
      name: name,
      sortOrder: sortOrder,
      isActive: isActive,
      userId: userId,
    );
  }

  Future<Category> toggleCategoryStatus({
    required UserRole userRole,
    required int id,
    required bool isActive,
    int? userId,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.manageCatalog,
      message: 'ليس لديك صلاحية لتغيير حالة القسم',
    );

    return categoryRepository.updateCategory(
      id,
      isActive: isActive,
      userId: userId,
    );
  }

  Future<void> deleteCategory({
    required UserRole userRole,
    required int id,
    int? userId,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.manageCatalog,
      message: 'ليس لديك صلاحية لحذف الأقسام',
    );

    return categoryRepository.deleteCategory(id, userId: userId);
  }

  // ---------------------------------------------------------------------------
  // Units
  // ---------------------------------------------------------------------------

  Stream<List<Unit>> watchUnits() {
    return unitRepository.watchUnits();
  }

  Stream<List<UnitWithCount>> watchUnitsWithCount() {
    return unitRepository.watchUnitsWithCount();
  }

  Future<List<Unit>> getAllUnits() {
    return unitRepository.getAllUnits();
  }

  Future<Unit?> getUnitById(int id) {
    return unitRepository.getUnitById(id);
  }

  Future<Unit> createUnit({
    required UserRole userRole,
    required String name,
    bool allowFraction = false,
    int? userId,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.manageCatalog,
      message: 'ليس لديك صلاحية لإضافة وحدات قياس جديدة',
    );

    return unitRepository.createUnit(
      name: name,
      allowFraction: allowFraction,
      userId: userId,
    );
  }

  Future<Unit> updateUnit({
    required UserRole userRole,
    required int id,
    String? name,
    bool? allowFraction,
    int? userId,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.manageCatalog,
      message: 'ليس لديك صلاحية لتعديل وحدات القياس',
    );

    return unitRepository.updateUnit(
      id,
      name: name,
      allowFraction: allowFraction,
      userId: userId,
    );
  }

  Future<void> deleteUnit({
    required UserRole userRole,
    required int id,
    int? userId,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.manageCatalog,
      message: 'ليس لديك صلاحية لحذف وحدات القياس',
    );

    return unitRepository.deleteUnit(id, userId: userId);
  }
}
