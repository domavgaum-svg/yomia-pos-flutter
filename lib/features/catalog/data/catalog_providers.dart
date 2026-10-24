import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/settings/settings_providers.dart';
import '../domain/models/catalog_models.dart';
import '../domain/models/product_models.dart';
import '../domain/services/barcode_service.dart';
import '../domain/services/catalog_service.dart';
import '../domain/services/csv_import_service.dart';
import '../domain/services/csv_parser_service.dart';
import '../domain/services/product_service.dart';
import 'category_repository.dart';
import 'product_repository.dart';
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

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ProductRepository(db: db);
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

final productServiceProvider = Provider<ProductService>((ref) {
  final productRepo = ref.watch(productRepositoryProvider);
  final auditService = ref.watch(auditServiceProvider);
  final permService = ref.watch(permissionServiceProvider);
  return ProductService(
    productRepository: productRepo,
    auditService: auditService,
    permissionService: permService,
  );
});

final barcodeServiceProvider = Provider<BarcodeService>((ref) {
  final productRepo = ref.watch(productRepositoryProvider);
  return BarcodeService(productRepository: productRepo);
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

/// Notifier for product filter
class ProductFilterNotifier extends Notifier<ProductFilter> {
  @override
  ProductFilter build() => const ProductFilter();

  void updateFilter(ProductFilter Function(ProductFilter) updater) {
    state = updater(state);
  }

  void reset() {
    state = const ProductFilter();
  }
}

final productFilterProvider =
    NotifierProvider<ProductFilterNotifier, ProductFilter>(ProductFilterNotifier.new);

/// Streams products according to current filter.
final productsStreamProvider = StreamProvider<List<ProductWithDetails>>((ref) {
  final repo = ref.watch(productRepositoryProvider);
  final filter = ref.watch(productFilterProvider);
  return repo.watchProducts(filter);
});

/// Searches products by name or barcode.
final searchProductsProvider =
    FutureProvider.family<List<ProductWithDetails>, String>((ref, query) {
  final repo = ref.watch(productRepositoryProvider);
  return repo.queryProducts(ProductFilter(query: query.isEmpty ? null : query, limit: 30));
});

/// Fetches product details by ID.
final productDetailsFamily = FutureProvider.family<ProductWithDetails?, int>((ref, productId) {
  final repo = ref.watch(productRepositoryProvider);
  return repo.getProductById(productId);
});

/// Streams live product details by ID.
final productWithDetailsStreamProvider =
    StreamProvider.family<ProductWithDetails?, int>((ref, productId) {
  final repo = ref.watch(productRepositoryProvider);
  return repo.watchProductById(productId);
});

/// Fetches stock movements for a specific product.
final productStockMovementsFamily =
    FutureProvider.family<List<StockMovement>, int>((ref, productId) {
  final repo = ref.watch(productRepositoryProvider);
  return repo.getProductStockMovements(productId);
});

final csvParserServiceProvider = Provider<CsvParserService>((ref) {
  return const CsvParserService();
});

final csvImportServiceProvider = Provider<CsvImportService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final auditService = ref.watch(auditServiceProvider);
  final parserService = ref.watch(csvParserServiceProvider);
  return CsvImportService(
    db: db,
    auditService: auditService,
    parserService: parserService,
  );
});
