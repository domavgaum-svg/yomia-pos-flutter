import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/services/counter_service.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../data/stock_count_repository.dart';
import '../models/stock_count_models.dart';

class StockCountService {
  StockCountService({
    required this.countRepo,
    required this.counterService,
    this.permissionService = const PermissionService(),
    this.clock = const SystemClock(),
  });

  final StockCountRepository countRepo;
  final CounterService counterService;
  final PermissionService permissionService;
  final Clock clock;

  /// Starts a new stock count draft per docs/03 §11.
  ///
  /// Requires [Permission.startStockCount] (manager+).
  /// Fails if an active draft count already exists.
  Future<StockCount> startCount({
    required int userId,
    required UserRole userRole,
    required StockCountScope scope,
    String? note,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.startStockCount,
    );

    final activeDraft = await countRepo.getActiveDraftCount();
    if (activeDraft != null) {
      throw StateError('يوجد جرد مسودة قيد التنفيذ بالفعل برقم #${activeDraft.number}');
    }

    final seq = await counterService.next('stock_count');
    final countNumber = counterService.formatCountNumber(seq, prefix: 'C-');
    final uuid = UuidGenerator.generate();

    return countRepo.createDraftCount(
      uuid: uuid,
      number: countNumber,
      userId: userId,
      scope: scope,
      note: note,
    );
  }

  /// Sets the exact counted quantity for an item.
  Future<void> recordItemCount({
    required int countId,
    required int productId,
    required int countedQtyMilli,
  }) async {
    await countRepo.saveCountItem(
      countId: countId,
      productId: productId,
      countedQtyMilli: countedQtyMilli,
    );
  }

  /// Increments counted quantity (default +1 unit / +1000 milli).
  Future<void> incrementItemCount({
    required int countId,
    required int productId,
    int incrementMilli = 1000,
  }) async {
    await countRepo.incrementCountItem(
      countId: countId,
      productId: productId,
      incrementMilli: incrementMilli,
    );
  }

  /// Removes an item from a draft count.
  Future<void> removeCountItem({
    required int countId,
    required int productId,
  }) async {
    await countRepo.removeCountItem(
      countId: countId,
      productId: productId,
    );
  }

  /// Updates draft count note.
  Future<void> updateCountNote(int countId, String? note) async {
    await countRepo.updateCountNote(countId, note);
  }

  /// Retrieves full review data (counted items with differences, uncounted items).
  Future<StockCountReviewData> getReviewData(int countId) async {
    final count = await countRepo.getCountById(countId);
    if (count == null) {
      throw StateError('Stock count #$countId not found');
    }

    final startedByUser = await (countRepo.db.select(countRepo.db.users)
          ..where((t) => t.id.equals(count.userId)))
        .getSingleOrNull();

    User? confirmedByUser;
    if (count.confirmedBy != null) {
      confirmedByUser = await (countRepo.db.select(countRepo.db.users)
            ..where((t) => t.id.equals(count.confirmedBy!)))
          .getSingleOrNull();
    }

    final countedItems = await countRepo.getCountItems(countId);
    final uncounted = count.scope == StockCountScope.full.value
        ? await countRepo.getUncountedTrackedProducts(countId)
        : <UncountedProductItem>[];

    return StockCountReviewData(
      count: count,
      startedByName: startedByUser?.name ?? 'مستخدم #${count.userId}',
      confirmedByName: confirmedByUser?.name,
      countedItems: countedItems,
      uncountedProducts: uncounted,
    );
  }

  /// Confirms and posts a stock count.
  ///
  /// Requires [Permission.confirmStockCount] (manager+).
  /// Creates atomic delta adjustments in `stock_movements`.
  Future<void> confirmCount({
    required int countId,
    required int userId,
    required UserRole userRole,
    required UncountedPolicy uncountedPolicy,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.confirmStockCount,
    );

    await countRepo.confirmCount(
      countId: countId,
      confirmedByUserId: userId,
      uncountedPolicy: uncountedPolicy,
    );
  }

  /// Cancels a draft count without creating any stock movements.
  Future<void> cancelCount({
    required int countId,
    required int userId,
    required UserRole userRole,
  }) async {
    permissionService.requirePermission(
      role: userRole,
      permission: Permission.startStockCount,
    );

    await countRepo.cancelCount(
      countId: countId,
      userId: userId,
    );
  }

  /// Returns the timestamp of the last confirmed stock count.
  Future<DateTime?> getLastConfirmedCountDate() {
    return countRepo.getLastConfirmedCountDate();
  }
}
