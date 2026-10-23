import 'package:drift/drift.dart';

import '../../../../core/audit/audit_actions.dart';
import '../../../../core/audit/audit_service.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../domain/models/catalog_models.dart';

class CategoryRepository {
  CategoryRepository({
    required this.db,
    required this.auditService,
    Clock? clock,
    UuidGenerator? uuidGenerator,
  })  : _clock = clock ?? const SystemClock(),
        _uuidGenerator = uuidGenerator ?? const UuidGenerator();

  final AppDatabase db;
  final AuditService auditService;
  final Clock _clock;
  final UuidGenerator _uuidGenerator;

  /// Cleans and normalizes category name (trim and collapses whitespace).
  static String cleanName(String name) {
    return name.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Retrieves all categories, optionally including inactive ones.
  Future<List<Category>> getAllCategories({bool includeInactive = false}) async {
    final query = db.select(db.categories);
    if (!includeInactive) {
      query.where((c) => c.isActive.equals(true));
    }
    query.orderBy([
      (c) => OrderingTerm.asc(c.sortOrder),
      (c) => OrderingTerm.asc(c.name),
    ]);
    return query.get();
  }

  /// Watches all categories as a reactive stream.
  Stream<List<Category>> watchCategories({bool includeInactive = false}) {
    final query = db.select(db.categories);
    if (!includeInactive) {
      query.where((c) => c.isActive.equals(true));
    }
    query.orderBy([
      (c) => OrderingTerm.asc(c.sortOrder),
      (c) => OrderingTerm.asc(c.name),
    ]);
    return query.watch();
  }

  /// Watches categories combined with the count of products in each category.
  Stream<List<CategoryWithCount>> watchCategoriesWithCount({bool includeInactive = false}) {
    final countCol = db.products.id.count();
    final query = db.select(db.categories).join([
      leftOuterJoin(
        db.products,
        db.products.categoryId.equalsExp(db.categories.id),
      ),
    ]);

    if (!includeInactive) {
      query.where(db.categories.isActive.equals(true));
    }

    query
      ..groupBy([db.categories.id])
      ..addColumns([countCol])
      ..orderBy([
        OrderingTerm.asc(db.categories.sortOrder),
        OrderingTerm.asc(db.categories.name),
      ]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final category = row.readTable(db.categories);
        final count = row.read(countCol) ?? 0;
        return CategoryWithCount(category: category, productCount: count);
      }).toList();
    });
  }

  /// Finds a category by ID.
  Future<Category?> getCategoryById(int id) async {
    final query = db.select(db.categories)..where((c) => c.id.equals(id));
    return query.getSingleOrNull();
  }

  /// Finds a category by UUID.
  Future<Category?> getCategoryByUuid(String uuid) async {
    final query = db.select(db.categories)..where((c) => c.uuid.equals(uuid));
    return query.getSingleOrNull();
  }

  /// Counts products referencing this category.
  Future<int> countProductsUsingCategory(int categoryId) async {
    final countCol = db.products.id.count();
    final query = db.selectOnly(db.products)
      ..where(db.products.categoryId.equals(categoryId))
      ..addColumns([countCol]);
    final row = await query.getSingle();
    return row.read(countCol) ?? 0;
  }

  /// Creates a new category.
  Future<Category> createCategory({
    required String name,
    int sortOrder = 0,
    int? userId,
  }) async {
    final cleaned = cleanName(name);
    _validateName(cleaned);

    await _ensureUniqueName(cleaned);

    final now = _clock.now().toUtc();
    final uuid = _uuidGenerator.v4();

    return db.transaction(() async {
      final companion = CategoriesCompanion.insert(
        uuid: uuid,
        name: cleaned,
        sortOrder: Value(sortOrder),
        isActive: const Value(true),
        createdAt: now,
        updatedAt: now,
      );

      final id = await db.into(db.categories).insert(companion);
      final created = (await getCategoryById(id))!;

      await auditService.log(
        action: AuditActions.categoryCreate,
        userId: userId,
        entity: 'category',
        entityId: id,
        details: {
          'name': cleaned,
          'sort_order': sortOrder,
        },
      );

      return created;
    });
  }

  /// Updates an existing category.
  Future<Category> updateCategory(
    int id, {
    String? name,
    int? sortOrder,
    bool? isActive,
    int? userId,
  }) async {
    final existing = await getCategoryById(id);
    if (existing == null) {
      throw const NotFoundException(
        entity: 'category',
        message: 'القسم المطلوب غير موجود',
        key: 'category_not_found',
      );
    }

    String finalName = existing.name;
    if (name != null) {
      final cleaned = cleanName(name);
      _validateName(cleaned);
      if (cleaned.toLowerCase() != existing.name.toLowerCase()) {
        await _ensureUniqueName(cleaned, excludeId: id);
      }
      finalName = cleaned;
    }

    final finalSortOrder = sortOrder ?? existing.sortOrder;
    final finalIsActive = isActive ?? existing.isActive;
    final now = _clock.now().toUtc();

    return db.transaction(() async {
      await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(
          name: Value(finalName),
          sortOrder: Value(finalSortOrder),
          isActive: Value(finalIsActive),
          updatedAt: Value(now),
        ),
      );

      final updated = (await getCategoryById(id))!;

      if (isActive != null && isActive != existing.isActive) {
        await auditService.log(
          action: isActive
              ? AuditActions.categoryActivate
              : AuditActions.categoryDeactivate,
          userId: userId,
          entity: 'category',
          entityId: id,
          details: {'name': finalName},
        );
      }

      await auditService.log(
        action: AuditActions.categoryUpdate,
        userId: userId,
        entity: 'category',
        entityId: id,
        details: {
          'name': finalName,
          'sort_order': finalSortOrder,
          'is_active': finalIsActive,
        },
      );

      return updated;
    });
  }

  /// Deactivates a category.
  Future<Category> deactivateCategory(int id, {int? userId}) {
    return updateCategory(id, isActive: false, userId: userId);
  }

  /// Activates a category.
  Future<Category> activateCategory(int id, {int? userId}) {
    return updateCategory(id, isActive: true, userId: userId);
  }

  /// Deletes a category if no products reference it.
  Future<void> deleteCategory(int id, {int? userId}) async {
    final existing = await getCategoryById(id);
    if (existing == null) {
      throw const NotFoundException(
        entity: 'category',
        message: 'القسم المطلوب غير موجود',
        key: 'category_not_found',
      );
    }

    final productCount = await countProductsUsingCategory(id);
    if (productCount > 0) {
      throw ValidationException(
        field: 'category_id',
        message: 'لا يمكن حذف قسم يحتوي على منتجات مسجلة ($productCount منتج). يمكنك إلغاء تفعيله بدلاً من ذلك.',
        key: 'category_has_products',
      );
    }

    await db.transaction(() async {
      await (db.delete(db.categories)..where((c) => c.id.equals(id))).go();
      await auditService.log(
        action: AuditActions.categoryDelete,
        userId: userId,
        entity: 'category',
        entityId: id,
        details: {'name': existing.name},
      );
    });
  }

  void _validateName(String name) {
    if (name.isEmpty) {
      throw const ValidationException(
        field: 'name',
        message: 'اسم القسم مطلوب ولا يمكن تركه فارغاً',
        key: 'category_name_required',
      );
    }
    if (name.length > 120) {
      throw const ValidationException(
        field: 'name',
        message: 'اسم القسم يجب ألا يتجاوز 120 حرفاً',
        key: 'category_name_too_long',
      );
    }
  }

  Future<void> _ensureUniqueName(String name, {int? excludeId}) async {
    final all = await db.select(db.categories).get();
    final nameLower = name.toLowerCase();
    final duplicate = all.any((c) {
      if (excludeId != null && c.id == excludeId) return false;
      return c.name.trim().toLowerCase() == nameLower;
    });

    if (duplicate) {
      throw const ValidationException(
        field: 'name',
        message: 'يوجد قسم آخر بنفس هذا الاسم بالفعل',
        key: 'duplicate_category_name',
      );
    }
  }
}
