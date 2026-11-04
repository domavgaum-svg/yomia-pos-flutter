import 'package:drift/drift.dart';

import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/services/counter_service.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../data/stock_receipt_repository.dart';
import '../models/stock_receipt_models.dart';

class StockReceiptService {
  StockReceiptService({
    required this.db,
    required StockReceiptRepository stockReceiptRepository,
    required this.counterService,
    required AuditService auditService,
    required SettingsRepository settingsRepository,
    required PermissionService permissionService,
    this.clock = const SystemClock(),
  })  : _repo = stockReceiptRepository,
        _audit = auditService,
        _settingsRepo = settingsRepository,
        _perms = permissionService;

  final AppDatabase db;
  final StockReceiptRepository _repo;
  final CounterService counterService;
  final AuditService _audit;
  final SettingsRepository _settingsRepo;
  final PermissionService _perms;
  final Clock clock;

  AppDatabase get _db => db;
  CounterService get _counterService => counterService;
  Clock get _clock => clock;

  /// Ensures goods receipt feature is enabled.
  void _ensureReceiptsEnabled() {
    final enabled = _settingsRepo.getBool(
      SettingsKeys.stockReceiptsEnabled,
      defaultValue: false,
    );
    if (!enabled) {
      throw const BusinessRuleException(
        key: 'stock_receipts_disabled',
        message: 'ميزة استلام البضاعة معطلة في الإعدادات',
      );
    }
  }

  void _validateItems(List<StockReceiptItemInput> items) {
    if (items.isEmpty) {
      throw const ValidationException(
        field: 'items',
        key: 'empty_receipt_items',
        message: 'إذن الاستلام يجب أن يحتوي على صنف واحد على الأقل',
      );
    }

    for (final item in items) {
      if (item.qty.milli <= 0) {
        throw const ValidationException(
          field: 'qty',
          key: 'invalid_receipt_qty',
          message: 'كمية الصنف يجب أن تكون أكبر من صفر',
        );
      }
      if (item.unitCost.piasters < 0) {
        throw const ValidationException(
          field: 'unitCost',
          key: 'invalid_receipt_cost',
          message: 'سعر التكلفة لا يمكن أن يكون سالباً',
        );
      }
    }
  }

  /// Creates a goods receipt (إذن استلام بضاعة) in one atomic transaction.
  Future<StockReceiptWithDetails> createReceipt(
    StockReceiptInput input, {
    required User operator,
  }) async {
    _ensureReceiptsEnabled();
    final role = UserRole.fromValue(operator.role);
    _perms.requirePermission(
      role: role,
      permission: Permission.stockAdjustmentsDamage,
    );

    _validateItems(input.items);

    return _db.transaction(() async {
      final now = _clock.now();
      final seq = await _counterService.next('receipt', _db);
      final receiptNumber = _counterService.formatReceiptNumber(seq);
      final receiptUuid = UuidGenerator.generate();
      final costMethod = _settingsRepo.getString(
        SettingsKeys.costMethod,
        defaultValue: 'last',
      );

      // Verify supplier exists if supplied
      if (input.supplierId != null) {
        final supplier = await (_db.select(_db.suppliers)
              ..where((s) => s.id.equals(input.supplierId!)))
            .getSingleOrNull();
        if (supplier == null) {
          throw const NotFoundException(
            entity: 'supplier',
            message: 'المورد المحدد غير موجود',
          );
        }
      }

      // Calculate total cost
      final totalCost = input.totalCost;

      // 1. Insert StockReceipts row
      final receiptId = await _db.into(_db.stockReceipts).insert(
            StockReceiptsCompanion.insert(
              uuid: receiptUuid,
              number: receiptNumber,
              supplierId: Value(input.supplierId),
              userId: operator.id,
              note: Value(input.note?.trim()),
              totalCost: totalCost.piasters,
              createdAt: now,
            ),
          );

      // 2. Process each item
      for (final item in input.items) {
        final product = await (_db.select(_db.products)
              ..where((p) => p.id.equals(item.productId)))
            .getSingleOrNull();
        if (product == null) {
          throw NotFoundException(
            entity: 'product',
            message: 'المنتج رقم ${item.productId} غير موجود',
          );
        }

        int baseQtyMilli;
        int costPerBaseUnitPiasters;

        if (item.packageId != null) {
          final pkg = await (_db.select(_db.productPackages)
                ..where((p) => p.id.equals(item.packageId!)))
              .getSingleOrNull();
          if (pkg == null) {
            throw const NotFoundException(
              entity: 'package',
              message: 'العبوة المحددة غير موجودة',
            );
          }

          // base_qty = roundDiv(qty * factor, 1000)
          baseQtyMilli = Money.roundDiv(item.qty.milli * pkg.factorMilli, 1000);
          // cost per base unit = roundDiv(unitCost * 1000, factor)
          costPerBaseUnitPiasters = Money.roundDiv(
            item.unitCost.piasters * 1000,
            pkg.factorMilli,
          );
        } else {
          baseQtyMilli = item.qty.milli;
          costPerBaseUnitPiasters = item.unitCost.piasters;
        }

        final lineTotal = item.lineTotal;

        // Insert StockReceiptItem
        await _db.into(_db.stockReceiptItems).insert(
              StockReceiptItemsCompanion.insert(
                receiptId: receiptId,
                productId: item.productId,
                packageId: Value(item.packageId),
                qtyMilli: item.qty.milli,
                baseQtyMilli: baseQtyMilli,
                unitCost: item.unitCost.piasters,
                lineTotal: lineTotal.piasters,
              ),
            );

        // Insert StockMovement (type: purchase, positive base qty)
        await _db.into(_db.stockMovements).insert(
              StockMovementsCompanion.insert(
                uuid: UuidGenerator.generate(),
                productId: item.productId,
                type: 'purchase',
                qtyMilli: baseQtyMilli,
                unitCost: Value(costPerBaseUnitPiasters),
                refType: const Value('receipt'),
                refId: Value(receiptId),
                note: Value('إذن استلام $receiptNumber'),
                createdAt: now,
                userId: operator.id,
              ),
            );

        // Apply Cost Policy per docs/03 §10
        if (costMethod == 'last') {
          if (product.costPrice != costPerBaseUnitPiasters) {
            await (_db.update(_db.products)
                  ..where((p) => p.id.equals(product.id)))
                .write(
              ProductsCompanion(
                costPrice: Value(costPerBaseUnitPiasters),
                updatedAt: Value(now),
              ),
            );

            await _audit.log(
              userId: operator.id,
              action: 'product.cost_change',
              entity: 'product',
              entityId: product.id,
              details: {
                'productId': product.id,
                'productName': product.name,
                'oldCost': product.costPrice,
                'newCost': costPerBaseUnitPiasters,
                'receiptId': receiptId,
                'receiptNumber': receiptNumber,
              },
            );
          }
        }
      }

      // Audit log receipt creation
      await _audit.log(
        userId: operator.id,
        action: 'receipt.create',
        entity: 'stock_receipt',
        entityId: receiptId,
        details: {
          'number': receiptNumber,
          'supplierId': input.supplierId,
          'itemCount': input.items.length,
          'totalCost': totalCost.piasters,
        },
      );

      final details = await _repo.getReceiptWithDetails(receiptId);
      return details!;
    });
  }

  /// Records a purchase return to supplier (مرتجع للمورد).
  Future<void> createPurchaseReturn({
    required int receiptId,
    required int productId,
    required Qty returnBaseQty,
    required Money unitCost,
    String? reason,
    required User operator,
  }) async {
    _ensureReceiptsEnabled();
    final role = UserRole.fromValue(operator.role);
    _perms.requirePermission(
      role: role,
      permission: Permission.stockAdjustmentsDamage,
    );

    if (returnBaseQty.milli <= 0) {
      throw const ValidationException(
        field: 'qty',
        key: 'invalid_return_qty',
        message: 'كمية المرتجع يجب أن تكون أكبر من صفر',
      );
    }

    final receipt = await _repo.getReceiptById(receiptId);
    if (receipt == null) {
      throw const NotFoundException(
        entity: 'receipt',
        message: 'إذن الاستلام غير موجود',
      );
    }

    final now = _clock.now();

    await _db.into(_db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: UuidGenerator.generate(),
            productId: productId,
            type: 'purchase_return',
            qtyMilli: -returnBaseQty.milli, // Negative movement
            unitCost: Value(unitCost.piasters),
            refType: const Value('receipt'),
            refId: Value(receiptId),
            note: Value(reason?.trim().isNotEmpty == true
                ? 'مرتجع استلام ${receipt.number}: ${reason!.trim()}'
                : 'مرتجع استلام ${receipt.number}'),
            createdAt: now,
            userId: operator.id,
          ),
        );

    await _audit.log(
      userId: operator.id,
      action: 'receipt.purchase_return',
      entity: 'stock_receipt',
      entityId: receiptId,
      details: {
        'receiptId': receiptId,
        'productId': productId,
        'returnBaseQty': returnBaseQty.milli,
        'unitCost': unitCost.piasters,
        'reason': reason,
      },
    );
  }
}
