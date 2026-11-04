import '../../../../core/audit/audit_actions.dart';
import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/quantity/qty.dart';
import '../../data/stock_repository.dart';
import '../models/stock_models.dart';

class StockService {
  StockService({
    required this.stockRepository,
    required this.auditService,
    this.permissionService = const PermissionService(),
  });

  final StockRepository stockRepository;
  final AuditService auditService;
  final PermissionService permissionService;

  StockRepository get _stockRepo => stockRepository;
  AuditService get _auditService => auditService;
  PermissionService get _permService => permissionService;

  /// Retrieves current stock for [productId] in milli-units.
  Future<int> getCurrentStock(int productId) => _stockRepo.getCurrentStock(productId);

  /// Streams current stock for [productId].
  Stream<int> watchCurrentStock(int productId) => _stockRepo.watchCurrentStock(productId);

  /// Records opening stock for a product (manager/owner only).
  Future<StockMovement> recordOpeningStock({
    required int productId,
    required int qtyMilli,
    required int userId,
    required UserRole userRole,
    int? unitCost,
    String? note,
  }) async {
    _permService.requirePermission(
      role: userRole,
      permission: Permission.stockAdjustmentsDamage,
      message: 'تسجيل الرصيد الافتتاحي يتطلب صلاحية مدير أو مالك',
    );

    if (qtyMilli <= 0) {
      throw const ValidationException(
        field: 'qty_milli',
        message: 'الكمية الافتتاحية يجب أن تكون أكبر من الصفر',
        key: 'invalid_opening_qty',
      );
    }

    final movement = await _stockRepo.recordMovement(
      productId: productId,
      qtyMilli: qtyMilli,
      type: StockMovementType.opening.value,
      userId: userId,
      refType: 'opening',
      unitCost: unitCost,
      note: note,
    );

    await _auditService.log(
      action: AuditActions.stockOpening,
      userId: userId,
      entity: 'stock_movements',
      entityId: movement.id,
      details: {
        'product_id': productId,
        'qty_milli': qtyMilli,
        'formatted_qty': Qty(qtyMilli).format(),
        'note': note,
      },
    );

    return movement;
  }

  /// Records a manual stock adjustment (+ or -) with mandatory note.
  Future<StockMovement> recordManualAdjustment({
    required int productId,
    required int deltaQtyMilli,
    required String note,
    required int userId,
    required UserRole userRole,
    int? unitCost,
  }) async {
    _permService.requirePermission(
      role: userRole,
      permission: Permission.stockAdjustmentsDamage,
      message: 'تسوية رصيد المخزن يتطلب صلاحية مدير أو مالك',
    );

    if (deltaQtyMilli == 0) {
      throw const ValidationException(
        field: 'delta_qty_milli',
        message: 'قيمة التسوية لا يمكن أن تكون صفراً',
        key: 'zero_adjustment_qty',
      );
    }

    final cleanNote = note.trim();
    if (cleanNote.isEmpty) {
      throw const ValidationException(
        field: 'note',
        message: 'يجب كتابة سبب أو ملاحظة للتسوية اليدوية',
        key: 'note_required',
      );
    }

    final movement = await _stockRepo.recordMovement(
      productId: productId,
      qtyMilli: deltaQtyMilli,
      type: StockMovementType.manualAdjustment.value,
      userId: userId,
      refType: 'manual',
      unitCost: unitCost,
      note: cleanNote,
    );

    await _auditService.log(
      action: AuditActions.stockAdjust,
      userId: userId,
      entity: 'stock_movements',
      entityId: movement.id,
      details: {
        'product_id': productId,
        'delta_qty_milli': deltaQtyMilli,
        'formatted_delta': Qty(deltaQtyMilli).format(),
        'note': cleanNote,
      },
    );

    return movement;
  }

  /// Records product damage / spoilage (stored as negative qty) with mandatory note.
  Future<StockMovement> recordDamage({
    required int productId,
    required int qtyMilli,
    required String note,
    required int userId,
    required UserRole userRole,
    int? unitCost,
  }) async {
    _permService.requirePermission(
      role: userRole,
      permission: Permission.stockAdjustmentsDamage,
      message: 'تسجيل الهالك أو التالف يتطلب صلاحية مدير أو مالك',
    );

    if (qtyMilli <= 0) {
      throw const ValidationException(
        field: 'qty_milli',
        message: 'كمية الهالك أو التالف يجب أن تكون أكبر من الصفر',
        key: 'invalid_damage_qty',
      );
    }

    final cleanNote = note.trim();
    if (cleanNote.isEmpty) {
      throw const ValidationException(
        field: 'note',
        message: 'يجب كتابة سبب أو ملاحظة تسجيل التالف',
        key: 'note_required',
      );
    }

    // Damage is a reduction from inventory
    final movement = await _stockRepo.recordMovement(
      productId: productId,
      qtyMilli: -qtyMilli,
      type: StockMovementType.damage.value,
      userId: userId,
      refType: 'damage',
      unitCost: unitCost,
      note: cleanNote,
    );

    await _auditService.log(
      action: AuditActions.stockDamage,
      userId: userId,
      entity: 'stock_movements',
      entityId: movement.id,
      details: {
        'product_id': productId,
        'damage_qty_milli': qtyMilli,
        'formatted_qty': Qty(qtyMilli).format(),
        'note': cleanNote,
      },
    );

    return movement;
  }

  /// Retrieves movement history for a product.
  Future<List<StockMovementWithDetails>> getMovementsForProduct(
    int productId, {
    int limit = 50,
    int offset = 0,
  }) {
    return _stockRepo.getMovementsForProduct(productId, limit: limit, offset: offset);
  }

  /// Streams movement history for a product.
  Stream<List<StockMovementWithDetails>> watchMovementsForProduct(
    int productId, {
    int limit = 50,
  }) {
    return _stockRepo.watchMovementsForProduct(productId, limit: limit);
  }

  /// Retrieves high-level inventory KPI summary.
  Future<StockOverviewSummary> getStockSummary() => _stockRepo.getStockSummary();

  /// Streams high-level inventory KPI summary.
  Stream<StockOverviewSummary> watchStockSummary() => _stockRepo.watchStockSummary();

  /// Queries stock items with filters.
  Future<List<StockItemDetail>> queryStockItems({
    String? searchQuery,
    int? categoryId,
    StockOverviewFilter filter = StockOverviewFilter.all,
  }) {
    return _stockRepo.queryStockItems(
      searchQuery: searchQuery,
      categoryId: categoryId,
      filter: filter,
    );
  }

  /// Streams stock items with filters.
  Stream<List<StockItemDetail>> watchStockItems({
    String? searchQuery,
    int? categoryId,
    StockOverviewFilter filter = StockOverviewFilter.all,
  }) {
    return _stockRepo.watchStockItems(
      searchQuery: searchQuery,
      categoryId: categoryId,
      filter: filter,
    );
  }

  /// Streams stock valuation and quantities grouped by category.
  Stream<List<CategoryStockValuation>> watchCategoryStockValuations() {
    return _stockRepo.watchCategoryStockValuations();
  }
}
