import 'package:drift/drift.dart';

import '../../../../core/audit/audit_service.dart';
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
  });

  final Cart cart;
  final int userId;
  final int shiftId;
  final int paidAmountPiasters;
  final int? customerId;
  final String? note;
  final String? heldCartUuid;
  final bool creditOverrideApproved;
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

      // Credit limit policy check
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

    // 7. Stock policy check for tracked items (docs/03 §6, docs/06 F4)
    final allowNegativeStock = settingsRepo.getBool(
      SettingsKeys.allowNegativeStock,
      defaultValue: false,
    );
    final insufficientItems = <InsufficientStockItem>[];

    for (final line in params.cart.lines) {
      final prod = await (db.select(db.products)
            ..where((p) => p.id.equals(line.productId)))
          .getSingle();
      if (prod.trackStock) {
        final currentStock = await stockRepo.getCurrentStock(line.productId);
        final projected = currentStock - line.baseQty.milli;
        if (projected < 0 && !allowNegativeStock) {
          insufficientItems.add(
            InsufficientStockItem(
              productId: line.productId,
              productName: line.productName,
              availableMilli: currentStock,
              requestedMilli: line.baseQty.milli,
            ),
          );
        }
      }
    }

    if (insufficientItems.isNotEmpty) {
      throw InsufficientStockException(items: insufficientItems);
    }

    // 8. Atomic single-database transaction
    return db.transaction(() async {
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

        // Deduct stock for tracked items
        final prod = await (db.select(db.products)
              ..where((p) => p.id.equals(line.productId)))
            .getSingle();
        if (prod.trackStock) {
          await db.into(db.stockMovements).insert(
                StockMovementsCompanion.insert(
                  uuid: uuidGenerator.v4(),
                  productId: line.productId,
                  qtyMilli: -line.baseQty.milli,
                  type: 'sale',
                  refType: const Value('invoice'),
                  refId: Value(invoiceId),
                  unitCost: Value(line.unitCost.piasters),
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
}
