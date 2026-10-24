import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/audit/audit_providers.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/utils/providers.dart';
import '../domain/models/stock_count_models.dart';
import '../domain/services/stock_count_pdf_service.dart';
import '../domain/services/stock_count_service.dart';
import 'stock_count_repository.dart';

final stockCountRepositoryProvider = Provider<StockCountRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final auditService = ref.watch(auditServiceProvider);
  final clock = ref.watch(clockProvider);

  return StockCountRepository(
    db: db,
    auditService: auditService,
    clock: clock,
  );
});

final stockCountServiceProvider = Provider<StockCountService>((ref) {
  final countRepo = ref.watch(stockCountRepositoryProvider);
  final counterService = ref.watch(counterServiceProvider);
  final clock = ref.watch(clockProvider);

  return StockCountService(
    countRepo: countRepo,
    counterService: counterService,
    clock: clock,
  );
});

final stockCountPdfServiceProvider = Provider<StockCountPdfService>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return StockCountPdfService(settingsRepo: settingsRepo);
});

/// Watches the active draft stock count if any.
final activeDraftStockCountProvider = StreamProvider<StockCount?>((ref) {
  final repo = ref.watch(stockCountRepositoryProvider);
  return repo.watchActiveDraftCount();
});

/// Watches a specific stock count record.
final stockCountDetailProvider = StreamProvider.family<StockCount?, int>((ref, id) {
  final repo = ref.watch(stockCountRepositoryProvider);
  return repo.watchCountById(id);
});

/// Watches all counted items for a stock count.
final stockCountItemsProvider = StreamProvider.family<List<StockCountItemDetail>, int>((ref, countId) {
  final repo = ref.watch(stockCountRepositoryProvider);
  return repo.watchCountItems(countId);
});

/// Watches history of past stock counts.
final pastStockCountsProvider = StreamProvider<List<StockCountSummary>>((ref) {
  final repo = ref.watch(stockCountRepositoryProvider);
  return repo.watchPastCounts();
});

/// Future provider retrieving full review data for a count.
final stockCountReviewDataProvider = FutureProvider.family<StockCountReviewData, int>((ref, countId) {
  final service = ref.watch(stockCountServiceProvider);
  return service.getReviewData(countId);
});

/// Future provider for the last confirmed count date.
final lastConfirmedStockCountDateProvider = FutureProvider<DateTime?>((ref) {
  final repo = ref.watch(stockCountRepositoryProvider);
  return repo.getLastConfirmedCountDate();
});
