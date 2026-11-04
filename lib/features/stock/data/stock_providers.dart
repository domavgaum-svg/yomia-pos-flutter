import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/utils/providers.dart';
import '../../catalog/data/catalog_providers.dart' hide permissionServiceProvider;
import '../domain/models/stock_models.dart';
import '../domain/services/stock_service.dart';
import 'stock_repository.dart';

final stockRepositoryProvider = Provider<StockRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(clockProvider);
  return StockRepository(db: db, clock: clock);
});

final stockServiceProvider = Provider<StockService>((ref) {
  final stockRepo = ref.watch(stockRepositoryProvider);
  final auditService = ref.watch(auditServiceProvider);
  final permService = ref.watch(permissionServiceProvider);
  return StockService(
    stockRepository: stockRepo,
    auditService: auditService,
    permissionService: permService,
  );
});

/// Streams inventory summary KPI metrics for S9.
final stockSummaryStreamProvider = StreamProvider<StockOverviewSummary>((ref) {
  final stockService = ref.watch(stockServiceProvider);
  return stockService.watchStockSummary();
});

class StockFilterParams {
  const StockFilterParams({
    this.searchQuery,
    this.categoryId,
    this.filter = StockOverviewFilter.all,
  });

  final String? searchQuery;
  final int? categoryId;
  final StockOverviewFilter filter;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StockFilterParams &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          categoryId == other.categoryId &&
          filter == other.filter;

  @override
  int get hashCode => Object.hash(searchQuery, categoryId, filter);
}

/// Streams stock items matching the given filter params.
final stockItemsStreamProvider =
    StreamProvider.family<List<StockItemDetail>, StockFilterParams>((ref, params) {
  final stockService = ref.watch(stockServiceProvider);
  return stockService.watchStockItems(
    searchQuery: params.searchQuery,
    categoryId: params.categoryId,
    filter: params.filter,
  );
});

/// Streams stock movements for a specific product.
final productStockMovementsStreamProvider =
    StreamProvider.family<List<StockMovementWithDetails>, int>((ref, productId) {
  final stockService = ref.watch(stockServiceProvider);
  return stockService.watchMovementsForProduct(productId);
});

/// Streams current stock for a specific product.
final productCurrentStockStreamProvider =
    StreamProvider.family<int, int>((ref, productId) {
  final stockService = ref.watch(stockServiceProvider);
  return stockService.watchCurrentStock(productId);
});

/// Streams category stock valuations breakdown for S9.
final categoryStockValuationsStreamProvider =
    StreamProvider<List<CategoryStockValuation>>((ref) {
  final stockService = ref.watch(stockServiceProvider);
  return stockService.watchCategoryStockValuations();
});
