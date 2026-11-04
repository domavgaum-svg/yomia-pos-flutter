import 'package:drift/drift.dart';

import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/services/counter_service.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_repository.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../../shifts/domain/services/shift_guard.dart';
import '../../../shifts/domain/services/shift_service.dart';
import '../../../stock/data/stock_repository.dart';
import '../../data/invoice_repository.dart';
import '../errors/sales_exceptions.dart';
import '../models/cart.dart';
import '../models/invoice_with_details.dart';
import 'cart_calculator.dart';

class ReturnItemInput {
  const ReturnItemInput({
    required this.invoiceItemId,
    required this.qtyMilli,
    this.restock = true,
  });

  final int invoiceItemId;
  final int qtyMilli;
  final bool restock;
}

class CreateReturnParams {
  const CreateReturnParams({
    required this.originalInvoiceId,
    required this.userId,
    required this.items,
    this.approverId,
    this.note,
    this.refundCashPiasters,
  });

  final int originalInvoiceId;
  final int userId;
  final List<ReturnItemInput> items;
  final int? approverId;
  final String? note;
  final int? refundCashPiasters;
}

class VoidInvoiceParams {
  const VoidInvoiceParams({
    required this.invoiceId,
    required this.userId,
    required this.reason,
    this.approverId,
  });

  final int invoiceId;
  final int userId;
  final String reason;
  final int? approverId;
}

class CreateSaleParams {
  const CreateSaleParams({
    required this.cart,
    required this.userId,
    required this.shiftId,
    required this.paidAmountPiasters,
    this.customerId,
    this.note,
    this.heldCartUuid,
    this.creditOverrideApproved = false,
    this.approverId,
  });

  final Cart cart;
  final int userId;
  final int shiftId;
  final int paidAmountPiasters;
  final int? customerId;
  final String? note;
  final String? heldCartUuid;
  final bool creditOverrideApproved;
  final int? approverId;
}

class InvoiceService {
  const InvoiceService({
    required this.db,
    required this.invoiceRepo,
    required this.stockRepo,
    required this.shiftService,
    required this.counterService,
    required this.cartCalculator,
    required this.settingsRepo,
    required this.auditService,
    this.permissionService = const PermissionService(),
    this.clock = const SystemClock(),
    this.uuidGenerator = const UuidGenerator(),
  });

  final AppDatabase db;
  final InvoiceRepository invoiceRepo;
  final StockRepository stockRepo;
  final ShiftService shiftService;
  final CounterService counterService;
  final CartCalculator cartCalculator;
  final SettingsRepository settingsRepo;
  final AuditService auditService;
  final PermissionService permissionService;
  final Clock clock;
  final UuidGenerator uuidGenerator;

  /// Creates a sale invoice in a single atomic database transaction per docs/03 §6.
  Future<InvoiceWithDetails> createSale(CreateSaleParams params) async {
    // 1. Shift guard (Golden Rule 7)
    final activeShift = await shiftService.getCurrentShift();
    if (activeShift == null || activeShift.id != params.shiftId) {
      throw const NoOpenShiftException();
    }

    // 2. Cart validation
    if (params.cart.isEmpty) {
      throw const ValidationException(
        field: 'cart',
        key: 'cart_empty',
        message: 'لا يمكن إتمام البيع بسلة فارغة',
      );
    }

    // 3. Clock guard (docs/03 §6, docs/06 F10)
    final lastInvoiceAtIso = settingsRepo.getString(SettingsKeys.lastInvoiceAt);
    if (lastInvoiceAtIso.isNotEmpty) {
      final lastInvoiceAt = DateTime.parse(lastInvoiceAtIso);
      final now = clock.now();
      // Block if device clock is earlier than last_invoice_at by > 5 minutes
      if (now.isBefore(lastInvoiceAt.subtract(const Duration(minutes: 5)))) {
        throw ClockTamperedException(
          currentTime: now,
          lastInvoiceAt: lastInvoiceAt,
        );
      }
    }

    // 4. Idempotency check: if invoice with this cart UUID already exists, return it
    final existing = await invoiceRepo.getInvoiceByUuid(params.cart.id);
    if (existing != null) {
      final existingWithDetails =
          await invoiceRepo.getInvoiceWithDetails(existing.id);
      if (existingWithDetails != null) {
        return existingWithDetails;
      }
    }

    // 5. Compute totals with CartCalculator
    final maxDiscount = settingsRepo.getInt(
      SettingsKeys.maxCashierDiscountPct,
      defaultValue: 5,
    );
    final totals = cartCalculator.computeCart(
      params.cart,
      maxCashierDiscountPct: maxDiscount,
    );
    final totalPiasters = totals.total.piasters;

    // Enforce cashier discount cap inside the service (docs/03 §5)
    final user = await (db.select(db.users)
          ..where((u) => u.id.equals(params.userId)))
        .getSingleOrNull();
    final userRole =
        user != null ? UserRole.fromValue(user.role) : UserRole.cashier;

    final effectiveApproverId =
        params.approverId ?? params.cart.discount?.managerUserId;

    if (userRole == UserRole.cashier && totals.subtotal.piasters > 0) {
      final discountPct =
          (totals.discountAmount.piasters * 100) / totals.subtotal.piasters;
      if (discountPct > maxDiscount) {
        if (effectiveApproverId == null) {
          throw PermissionDeniedException(
            permission: 'discount.override',
            message:
                'تجاوز حد الخصم للكاشير ($maxDiscount%) يتطلب موافقة المدير',
          );
        }
        final approver = await (db.select(db.users)
              ..where((u) => u.id.equals(effectiveApproverId)))
            .getSingleOrNull();
        if (approver == null ||
            !permissionService.hasPermission(
              role: UserRole.fromValue(approver.role),
              permission: Permission.applyDiscountUnlimited,
            )) {
          throw const PermissionDeniedException(
            permission: 'discount.override',
            message: 'الموافق ليس لديه صلاحية تجاوز حد الخصم',
          );
        }
      }
    }

    // 6. Payment & credit split
    final int paidAmount;
    final int creditAmount;

    if (params.paidAmountPiasters >= totalPiasters) {
      // Full cash payment. Note: stored paid_amount is invoice total per docs/03 §6
      paidAmount = totalPiasters;
      creditAmount = 0;
    } else {
      // Partial or full credit
      final creditEnabled = settingsRepo.getBool(
        SettingsKeys.creditSalesEnabled,
        defaultValue: true,
      );
      if (!creditEnabled) {
        throw const BusinessRuleException(
          key: 'credit_sales_disabled',
          message: 'البيع الآجل غير مفعّل',
        );
      }

      if (params.customerId == null) {
        throw CustomerRequiredForCreditException();
      }

      paidAmount = params.paidAmountPiasters;
      creditAmount = totalPiasters - paidAmount;
    }

    // 7. Atomic single-database transaction (validations inside per docs/03 §6)
    return db.transaction(() async {
      // Validate shift is still open inside transaction
      final shift = await (db.select(db.shifts)
            ..where((s) => s.id.equals(params.shiftId)))
          .getSingleOrNull();
      if (shift == null || shift.status != 'open') {
        throw const NoOpenShiftException();
      }

      // Credit limit policy check INSIDE transaction
      if (creditAmount > 0) {
        final policy = settingsRepo.getString(
          SettingsKeys.creditLimitPolicy,
          defaultValue: 'off',
        );
        if (policy != 'off' && !params.creditOverrideApproved) {
          final customer =
              await invoiceRepo.getCustomerById(params.customerId!);
          if (customer?.creditLimit != null) {
            final currentBalance =
                await invoiceRepo.getCustomerBalance(params.customerId!);
            final newBalance = currentBalance + creditAmount;
            if (newBalance > customer!.creditLimit!) {
              if (policy == 'block') {
                throw CreditLimitExceededException(
                  currentBalance: Money(currentBalance),
                  creditLimit: Money(customer.creditLimit!),
                  requestedCredit: Money(creditAmount),
                );
              }
            }
          }
        }
      }

      // Stock check INSIDE transaction (aggregating baseQty across all cart lines per product)
      final allowNegativeStock = settingsRepo.getBool(
        SettingsKeys.allowNegativeStock,
        defaultValue: false,
      );
      final insufficientItems = <InsufficientStockItem>[];
      final requiredBaseQtyByProduct = <int, int>{};
      final productNames = <int, String>{};

      for (final line in params.cart.lines) {
        requiredBaseQtyByProduct[line.productId] =
            (requiredBaseQtyByProduct[line.productId] ?? 0) + line.baseQty.milli;
        productNames[line.productId] = line.productName;
      }

      for (final entry in requiredBaseQtyByProduct.entries) {
        final productId = entry.key;
        final totalRequiredMilli = entry.value;
        final prod = await (db.select(db.products)
              ..where((p) => p.id.equals(productId)))
            .getSingle();
        if (prod.trackStock) {
          final currentStock = await stockRepo.getCurrentStock(productId);
          final projected = currentStock - totalRequiredMilli;
          if (projected < 0 && !allowNegativeStock) {
            insufficientItems.add(
              InsufficientStockItem(
                productId: productId,
                productName: productNames[productId] ?? prod.name,
                availableMilli: currentStock,
                requestedMilli: totalRequiredMilli,
              ),
            );
          }
        }
      }

      if (insufficientItems.isNotEmpty) {
        throw InsufficientStockException(items: insufficientItems);
      }

      // Reserve next sequential gap-free number
      final seq = await counterService.next('invoice');
      final prefix =
          settingsRepo.getString(SettingsKeys.invoicePrefix, defaultValue: '');
      final invoiceNumber =
          counterService.formatInvoiceNumber(seq, prefix: prefix);

      // Insert invoice
      final invoiceId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: params.cart.id,
              number: invoiceNumber,
              type: 'sale',
              shiftId: params.shiftId,
              userId: params.userId,
              customerId: Value(params.customerId),
              status: const Value('completed'),
              subtotal: totals.subtotal.piasters,
              discountAmount: Value(totals.discountAmount.piasters),
              taxAmount: const Value(0),
              total: totalPiasters,
              paidAmount: paidAmount,
              creditAmount: creditAmount,
              paymentMethod: const Value('cash'),
              note: Value(params.note),
              createdAt: clock.now(),
            ),
          );

      // Insert line item snapshots
      for (final line in params.cart.lines) {
        await db.into(db.invoiceItems).insert(
              InvoiceItemsCompanion.insert(
                invoiceId: invoiceId,
                productId: line.productId,
                packageId: Value(line.packageId),
                productName: line.productName,
                barcode: Value(line.barcode),
                unitName: line.unitName,
                qtyMilli: line.qty.milli,
                baseQtyMilli: line.baseQty.milli,
                unitPrice: line.unitPrice.piasters,
                unitCost: line.unitCost.piasters,
                lineDiscount: Value(line.lineDiscount.piasters),
                lineTotal: line.lineTotal.piasters,
              ),
            );

        final prod = await (db.select(db.products)
              ..where((p) => p.id.equals(line.productId)))
            .getSingle();

        // Audit 'invoice.price_override' when line unitPrice differs from standard unit or package price
        int expectedPrice = prod.sellPrice;
        if (line.packageId != null) {
          final pkg = await (db.select(db.productPackages)
                ..where((p) => p.id.equals(line.packageId!)))
              .getSingleOrNull();
          if (pkg != null) {
            expectedPrice = pkg.sellPrice ??
                Money.roundDiv(prod.sellPrice * pkg.factorMilli, 1000);
          }
        }
        if (line.unitPrice.piasters != expectedPrice) {
          await auditService.log(
            action: 'invoice.price_override',
            entity: 'invoice',
            entityId: invoiceId,
            userId: params.userId,
            details: {
              'productId': line.productId,
              'productName': line.productName,
              'originalPrice': expectedPrice,
              'overridePrice': line.unitPrice.piasters,
              'approverId': ?effectiveApproverId,
            },
          );
        }

        // Deduct stock for tracked items (qty in base units, cost per base unit)
        if (prod.trackStock) {
          await db.into(db.stockMovements).insert(
                StockMovementsCompanion.insert(
                  uuid: uuidGenerator.v4(),
                  productId: line.productId,
                  qtyMilli: -line.baseQty.milli,
                  type: 'sale',
                  refType: const Value('invoice'),
                  refId: Value(invoiceId),
                  unitCost: Value(prod.costPrice),
                  userId: params.userId,
                  createdAt: clock.now(),
                ),
              );
        }
      }

      // If credit sale, record ledger entry
      if (creditAmount > 0) {
        await db.into(db.customerLedger).insert(
              CustomerLedgerCompanion.insert(
                customerId: params.customerId!,
                type: 'invoice',
                amount: creditAmount,
                invoiceId: Value(invoiceId),
                shiftId: Value(params.shiftId),
                userId: params.userId,
                createdAt: clock.now(),
              ),
            );
      }

      // Update last_invoice_at in settings
      await settingsRepo.setString(
        SettingsKeys.lastInvoiceAt,
        clock.now().toUtc().toIso8601String(),
      );

      // Audit log
      await auditService.log(
        action: 'invoice.create',
        entity: 'invoice',
        entityId: invoiceId,
        userId: params.userId,
        details: {
          'number': invoiceNumber,
          'type': 'sale',
          'total': totalPiasters,
          'paidAmount': paidAmount,
          'creditAmount': creditAmount,
          'linesCount': params.cart.lines.length,
          'approverId': ?effectiveApproverId,
        },
      );

      // Delete held cart if resumed from one
      if (params.heldCartUuid != null && params.heldCartUuid!.isNotEmpty) {
        await (db.delete(db.heldCarts)
              ..where((t) => t.uuid.equals(params.heldCartUuid!)))
            .go();
      }

      final result = await invoiceRepo.getInvoiceWithDetails(invoiceId);
      return result!;
    });
  }

  /// Voids a completed sale invoice in a single database transaction per docs/03 §8.
  Future<void> voidInvoice(VoidInvoiceParams params) async {
    final trimmedReason = params.reason.trim();
    if (trimmedReason.isEmpty) {
      throw const ValidationException(
        field: 'reason',
        key: 'reason_required',
        message: 'سبب الإلغاء إجباري',
      );
    }

    final user = await (db.select(db.users)
          ..where((u) => u.id.equals(params.userId)))
        .getSingleOrNull();
    if (user == null) {
      throw const NotFoundException(
        entity: 'user',
        message: 'المستخدم غير موجود',
      );
    }
    final userRole = UserRole.fromValue(user.role);
    if (!permissionService.hasPermission(
        role: userRole, permission: Permission.voidInvoice)) {
      if (params.approverId == null) {
        throw const PermissionDeniedException(
          permission: 'void_invoice',
          message: 'إلغاء الفاتورة يتطلب موافقة المدير',
        );
      }
      final approver = await (db.select(db.users)
            ..where((u) => u.id.equals(params.approverId!)))
          .getSingleOrNull();
      if (approver == null ||
          !permissionService.hasPermission(
            role: UserRole.fromValue(approver.role),
            permission: Permission.voidInvoice,
          )) {
        throw const PermissionDeniedException(
          permission: 'void_invoice',
          message: 'الموافق ليس لديه صلاحية إلغاء الفواتير',
        );
      }
    }

    await db.transaction(() async {
      final activeShift = await shiftService.getCurrentShift();
      if (activeShift == null) {
        throw const NoOpenShiftException();
      }

      final invoice = await invoiceRepo.getInvoiceById(params.invoiceId);
      if (invoice == null) {
        throw InvoiceNotFoundException(params.invoiceId);
      }

      if (invoice.type != 'sale') {
        throw const BusinessRuleException(
          key: 'cannot_void_non_sale',
          message: 'لا يمكن إلغاء سوى فواتير البيع',
        );
      }

      if (invoice.status == 'voided') {
        throw const BusinessRuleException(
          key: 'invoice_already_voided',
          message: 'الفاتورة ملغاة بالفعل',
        );
      }

      // Only while the invoice's shift is still open (docs/03 §8)
      if (invoice.shiftId != activeShift.id) {
        throw VoidShiftClosedException();
      }

      final hasReturns = await invoiceRepo.hasReturns(invoice.id);
      if (hasReturns) {
        throw CannotVoidWithReturnsException();
      }

      await (db.update(db.invoices)..where((t) => t.id.equals(invoice.id)))
          .write(
        InvoicesCompanion(
          status: const Value('voided'),
          voidedAt: Value(clock.now()),
          voidedBy: Value(params.approverId ?? params.userId),
          voidReason: Value(trimmedReason),
        ),
      );

      final items = await invoiceRepo.getInvoiceItems(invoice.id);
      for (final item in items) {
        final product = await (db.select(db.products)
              ..where((p) => p.id.equals(item.productId)))
            .getSingle();
        if (product.trackStock) {
          await db.into(db.stockMovements).insert(
            StockMovementsCompanion.insert(
              uuid: uuidGenerator.v4(),
              productId: item.productId,
              qtyMilli: item.baseQtyMilli,
              type: 'void_reversal',
              refType: const Value('invoice'),
              refId: Value(invoice.id),
              unitCost: Value(product.costPrice),
              userId: params.userId,
              note: Value('إلغاء فاتورة ${invoice.number}: $trimmedReason'),
              createdAt: clock.now(),
            ),
          );
        }
      }

      if (invoice.creditAmount > 0 && invoice.customerId != null) {
        await db.into(db.customerLedger).insert(
              CustomerLedgerCompanion.insert(
                customerId: invoice.customerId!,
                type: 'void',
                amount: -invoice.creditAmount,
                invoiceId: Value(invoice.id),
                shiftId: Value(activeShift.id),
                paymentMethod: const Value(null),
                note: Value('إلغاء فاتورة ${invoice.number}: $trimmedReason'),
                userId: params.userId,
                createdAt: clock.now(),
              ),
            );
      }

      await auditService.log(
        action: 'invoice.void',
        userId: params.userId,
        entity: 'invoice',
        entityId: invoice.id,
        details: {
          'invoice_number': invoice.number,
          'reason': trimmedReason,
          'voided_by': params.approverId ?? params.userId,
          'shift_id': activeShift.id,
          'total': invoice.total,
        },
      );
    });
  }

  /// Creates a return invoice in a single database transaction per docs/03 §7 and F5.
  Future<InvoiceWithDetails> createReturn(CreateReturnParams params) async {
    if (params.items.isEmpty || params.items.every((i) => i.qtyMilli <= 0)) {
      throw const ValidationException(
        field: 'items',
        key: 'empty_return',
        message: 'يجب تحديد كمية صالحة لبند واحد على الأقل للإرجاع',
      );
    }

    final user = await (db.select(db.users)
          ..where((u) => u.id.equals(params.userId)))
        .getSingleOrNull();
    if (user == null) {
      throw const NotFoundException(
        entity: 'user',
        message: 'المستخدم غير موجود',
      );
    }
    final userRole = UserRole.fromValue(user.role);
    if (!permissionService.hasPermission(
        role: userRole, permission: Permission.createReturn)) {
      if (params.approverId == null) {
        throw const PermissionDeniedException(
          permission: 'create_return',
          message: 'عمل مرتجع يتطلب موافقة المدير',
        );
      }
      final approver = await (db.select(db.users)
            ..where((u) => u.id.equals(params.approverId!)))
          .getSingleOrNull();
      if (approver == null ||
          !permissionService.hasPermission(
            role: UserRole.fromValue(approver.role),
            permission: Permission.createReturn,
          )) {
        throw const PermissionDeniedException(
          permission: 'create_return',
          message: 'الموافق ليس لديه صلاحية عمل المرتجع',
        );
      }
    }

    return db.transaction(() async {
      final activeShift = await shiftService.getCurrentShift();
      if (activeShift == null) {
        throw const NoOpenShiftException();
      }

      final originalInvoice =
          await invoiceRepo.getInvoiceById(params.originalInvoiceId);
      if (originalInvoice == null) {
        throw InvoiceNotFoundException(params.originalInvoiceId);
      }

      if (originalInvoice.type != 'sale') {
        throw const BusinessRuleException(
          key: 'cannot_return_non_sale',
          message: 'لا يمكن عمل مرتجع سوى على فواتير البيع',
        );
      }

      if (originalInvoice.status == 'voided') {
        throw const BusinessRuleException(
          key: 'cannot_return_voided',
          message: 'لا يمكن عمل مرتجع على فاتورة ملغاة',
        );
      }

      final returnableLines =
          await invoiceRepo.getReturnableLines(originalInvoice.id);
      final returnableByItemId = {
        for (final l in returnableLines) l.originalItem.id: l
      };

      // Aggregate requested quantities per invoiceItemId across all input lines
      final aggregatedRequestedMilli = <int, int>{};
      for (final input in params.items) {
        if (input.qtyMilli <= 0) continue;
        aggregatedRequestedMilli[input.invoiceItemId] =
            (aggregatedRequestedMilli[input.invoiceItemId] ?? 0) + input.qtyMilli;
      }

      for (final entry in aggregatedRequestedMilli.entries) {
        final itemId = entry.key;
        final requestedMilli = entry.value;
        final returnable = returnableByItemId[itemId];
        if (returnable == null) {
          throw const ValidationException(
            field: 'invoiceItemId',
            key: 'invalid_item',
            message: 'البند غير موجود في الفاتورة الأصلية',
          );
        }
        if (requestedMilli > returnable.remainingQtyMilli) {
          throw ReturnExceedsSoldException(
            productName: returnable.originalItem.productName,
            requestedMilli: requestedMilli,
            remainingMilli: returnable.remainingQtyMilli,
          );
        }
      }

      bool isFullRemainingReturn = true;
      for (final ret in returnableLines) {
        final totalRequestedForLine =
            aggregatedRequestedMilli[ret.originalItem.id] ?? 0;
        if (totalRequestedForLine < ret.remainingQtyMilli) {
          isFullRemainingReturn = false;
          break;
        }
      }

      final calculatedLines = <_CalculatedReturnLine>[];
      for (final input in params.items) {
        if (input.qtyMilli <= 0) continue;
        final ret = returnableByItemId[input.invoiceItemId]!;
        final orig = ret.originalItem;

        final valBefore =
            Money.roundDiv(orig.lineTotal * input.qtyMilli, orig.qtyMilli);
        final int discountShare;
        if (originalInvoice.discountAmount > 0 && originalInvoice.subtotal > 0) {
          discountShare = Money.roundDiv(
              originalInvoice.discountAmount * valBefore,
              originalInvoice.subtotal);
        } else {
          discountShare = 0;
        }
        final lineRefund = valBefore - discountShare;
        final baseQtyMilli =
            Money.roundDiv(input.qtyMilli * orig.baseQtyMilli, orig.qtyMilli);

        calculatedLines.add(
          _CalculatedReturnLine(
            originalItem: orig,
            input: input,
            valBefore: valBefore,
            discountShare: discountShare,
            lineRefund: lineRefund,
            baseQtyMilli: baseQtyMilli,
          ),
        );
      }

      final previousReturns =
          await invoiceRepo.getReturnsForInvoice(originalInvoice.id);
      final prevReturnTotal =
          previousReturns.fold<int>(0, (sum, r) => sum + r.total);
      final remainingInvoiceTotal = originalInvoice.total - prevReturnTotal;
      final sumCalculatedRefunds =
          calculatedLines.fold<int>(0, (sum, l) => sum + l.lineRefund);

      if (isFullRemainingReturn && calculatedLines.isNotEmpty) {
        final remainder = remainingInvoiceTotal - sumCalculatedRefunds;
        if (remainder != 0) {
          final lastLine = calculatedLines.last;
          lastLine.lineRefund += remainder;
          lastLine.discountShare -= remainder;
        }
      }

      final totalRefund =
          calculatedLines.fold<int>(0, (sum, l) => sum + l.lineRefund);
      final totalSubtotal =
          calculatedLines.fold<int>(0, (sum, l) => sum + l.valBefore);
      final totalDiscount =
          calculatedLines.fold<int>(0, (sum, l) => sum + l.discountShare);

      final int creditAmount;
      final int paidAmount;

      if (originalInvoice.customerId != null) {
        final currentBalance =
            await invoiceRepo.getCustomerBalance(originalInvoice.customerId!);
        final maxDebtReduction = currentBalance > 0
            ? (totalRefund < currentBalance ? totalRefund : currentBalance)
            : 0;

        if (params.refundCashPiasters != null) {
          paidAmount = params.refundCashPiasters!;
          creditAmount = totalRefund - paidAmount;
          if (creditAmount > maxDebtReduction) {
            throw const BusinessRuleException(
              key: 'invalid_debt_reduction',
              message: 'تخفيض المديونية لا يمكن أن يتجاوز رصيد العميل الحالي',
            );
          }
          if (paidAmount < 0 || paidAmount > totalRefund) {
            throw const BusinessRuleException(
              key: 'invalid_refund_amount',
              message: 'مبلغ الاسترداد النقدي غير صالح',
            );
          }
        } else {
          creditAmount = maxDebtReduction;
          paidAmount = totalRefund - creditAmount;
        }
      } else {
        paidAmount = totalRefund;
        creditAmount = 0;
      }

      final seq = await counterService.next('return');
      final returnNumber = counterService.formatReturnNumber(seq);

      final returnInvoiceId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: uuidGenerator.v4(),
              number: returnNumber,
              type: 'return',
              originalInvoiceId: Value(originalInvoice.id),
              shiftId: activeShift.id,
              userId: params.userId,
              customerId: Value(originalInvoice.customerId),
              status: const Value('completed'),
              subtotal: totalSubtotal,
              discountAmount: Value(totalDiscount),
              taxAmount: const Value(0),
              total: totalRefund,
              paidAmount: paidAmount,
              creditAmount: creditAmount,
              paymentMethod: const Value('cash'),
              note: Value(params.note),
              createdAt: clock.now(),
            ),
          );

      for (final line in calculatedLines) {
        await db.into(db.invoiceItems).insert(
              InvoiceItemsCompanion.insert(
                invoiceId: returnInvoiceId,
                productId: line.originalItem.productId,
                packageId: Value(line.originalItem.packageId),
                productName: line.originalItem.productName,
                barcode: Value(line.originalItem.barcode),
                unitName: line.originalItem.unitName,
                qtyMilli: line.input.qtyMilli,
                baseQtyMilli: line.baseQtyMilli,
                unitPrice: line.originalItem.unitPrice,
                unitCost: line.originalItem.unitCost,
                lineDiscount: Value(line.discountShare),
                lineTotal: line.valBefore,
              ),
            );

        if (line.input.restock) {
          final prod = await (db.select(db.products)
                ..where((p) => p.id.equals(line.originalItem.productId)))
              .getSingle();
          if (prod.trackStock) {
            await db.into(db.stockMovements).insert(
              StockMovementsCompanion.insert(
                uuid: uuidGenerator.v4(),
                productId: line.originalItem.productId,
                qtyMilli: line.baseQtyMilli,
                type: 'sale_return',
                refType: const Value('invoice'),
                refId: Value(returnInvoiceId),
                unitCost: Value(prod.costPrice),
                userId: params.userId,
                note: Value('مرتجع فاتورة ${originalInvoice.number}'),
                createdAt: clock.now(),
              ),
            );
          }
        }
      }

      if (creditAmount > 0 && originalInvoice.customerId != null) {
        await db.into(db.customerLedger).insert(
              CustomerLedgerCompanion.insert(
                customerId: originalInvoice.customerId!,
                type: 'return',
                amount: -creditAmount,
                invoiceId: Value(returnInvoiceId),
                shiftId: Value(activeShift.id),
                paymentMethod: const Value(null),
                note: Value('مرتجع فاتورة ${originalInvoice.number}'),
                userId: params.userId,
                createdAt: clock.now(),
              ),
            );
      }

      await auditService.log(
        action: 'invoice.return',
        userId: params.userId,
        entity: 'invoice',
        entityId: returnInvoiceId,
        details: {
          'return_number': returnNumber,
          'original_invoice_number': originalInvoice.number,
          'total_refund': totalRefund,
          'cash_refunded': paidAmount,
          'credit_reduced': creditAmount,
          'approver_id': params.approverId,
        },
      );

      final result = await invoiceRepo.getInvoiceWithDetails(returnInvoiceId);
      return result!;
    });
  }
}

class _CalculatedReturnLine {
  _CalculatedReturnLine({
    required this.originalItem,
    required this.input,
    required this.valBefore,
    required this.discountShare,
    required this.lineRefund,
    required this.baseQtyMilli,
  });

  final InvoiceItem originalItem;
  final ReturnItemInput input;
  final int valBefore;
  int discountShare;
  int lineRefund;
  final int baseQtyMilli;
}
