import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/db/app_database.dart';
import '../../../core/feedback/scan_feedback.dart';
import '../../../core/money/money.dart';
import '../../../core/quantity/qty.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/providers.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../catalog/data/catalog_providers.dart';
import '../../catalog/domain/models/barcode_models.dart';
import '../../catalog/domain/models/product_models.dart';
import '../../catalog/domain/services/barcode_service.dart';
import '../domain/models/cart.dart';
import '../domain/models/cart_discount.dart';
import '../domain/models/cart_line.dart';
import '../domain/services/cart_calculator.dart';
import 'cart_state.dart';
import 'held_carts_repository.dart';
import 'sales_providers.dart';

class CartNotifier extends Notifier<CartState> {
  late BarcodeService _barcodeService;
  late HeldCartsRepository _heldCartsRepo;
  late CartCalculator _calculator;
  late Clock _clock;
  late UuidGenerator _uuid;

  @override
  CartState build() {
    _barcodeService = ref.watch(barcodeServiceProvider);
    _heldCartsRepo = ref.watch(heldCartsRepositoryProvider);
    _calculator = ref.watch(cartCalculatorProvider);
    final settingsRepo = ref.watch(settingsRepositoryProvider);
    _clock = ref.watch(clockProvider);
    _uuid = ref.watch(uuidProvider);

    final cart = Cart(
      id: _uuid.v4(),
      createdAt: _clock.now(),
    );
    final defaultPriceTier = settingsRepo.getString(
      SettingsKeys.defaultPriceTier,
      defaultValue: 'retail',
    );
    final maxDiscount = settingsRepo.getInt(
      SettingsKeys.maxCashierDiscountPct,
      defaultValue: 5,
    );
    final totals = _calculator.computeCart(cart, maxCashierDiscountPct: maxDiscount);
    return CartState(
      cart: cart,
      totals: totals,
      priceTier: defaultPriceTier,
    );
  }

  int get _maxDiscountPct {
    final settingsRepo = ref.read(settingsRepositoryProvider);
    return settingsRepo.getInt(SettingsKeys.maxCashierDiscountPct, defaultValue: 5);
  }

  /// Scans a [barcode] via [BarcodeService].
  ///
  /// If product or package is found, adds it to the cart (or increments quantity).
  /// If not found, sets [CartState.unknownBarcode] to trigger S4 prompt.
  Future<void> scanBarcode(String barcode) async {
    final result = await _barcodeService.lookup(barcode);

    if (result is BarcodeFoundProduct) {
      unawaited(ref.read(scanFeedbackProvider).playSuccess());
      final price = _calculator.resolveUnitPrice(
        product: result.product.product,
        defaultPriceTier: state.priceTier,
      );
      final cost = _calculator.resolveUnitCost(product: result.product.product);

      final line = CartLine(
        id: _uuid.v4(),
        productId: result.product.product.id,
        productName: result.product.product.name,
        barcode: result.matchedBarcode,
        unitName: result.product.unit.name,
        unitPrice: price,
        unitCost: cost,
        qty: const Qty(1000),
      );

      _addLine(line);
    } else if (result is BarcodeFoundPackage) {
      unawaited(ref.read(scanFeedbackProvider).playSuccess());
      final price = _calculator.resolveUnitPrice(
        product: result.product.product,
        package: result.package,
        defaultPriceTier: state.priceTier,
      );
      final cost = _calculator.resolveUnitCost(
        product: result.product.product,
        package: result.package,
      );

      final line = CartLine(
        id: _uuid.v4(),
        productId: result.product.product.id,
        productName: result.product.product.name,
        barcode: result.matchedBarcode,
        unitName: result.package.name,
        unitPrice: price,
        unitCost: cost,
        qty: const Qty(1000),
        packageId: result.package.id,
        packageFactorMilli: result.package.factorMilli,
      );

      _addLine(line);
    } else if (result is BarcodeNotFound) {
      unawaited(ref.read(scanFeedbackProvider).playError());
      final code = result.normalizedBarcode.isNotEmpty
          ? result.normalizedBarcode
          : result.rawBarcode;
      state = state.copyWith(unknownBarcode: code);
    }
  }

  /// Adds a product chosen from search or catalog picker directly to the cart.
  void addProduct(
    ProductWithDetails details, {
    ProductPackage? package,
    Qty? qty,
  }) {
    unawaited(ref.read(scanFeedbackProvider).playSuccess());
    final price = _calculator.resolveUnitPrice(
      product: details.product,
      package: package,
      defaultPriceTier: state.priceTier,
    );
    final cost = _calculator.resolveUnitCost(
      product: details.product,
      package: package,
    );

    final line = CartLine(
      id: _uuid.v4(),
      productId: details.product.id,
      productName: details.product.name,
      barcode: package?.barcode ??
          (details.barcodes.isNotEmpty ? details.barcodes.first.barcode : null),
      unitName: package?.name ?? details.unit.name,
      unitPrice: price,
      unitCost: cost,
      qty: qty ?? const Qty(1000),
      packageId: package?.id,
      packageFactorMilli: package?.factorMilli ?? 1000,
    );

    _addLine(line);
  }

  void _addLine(CartLine line) {
    final updatedCart = state.cart.addLine(line, modifiedAt: _clock.now());
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(
      cart: updatedCart,
      totals: totals,
      clearUnknownBarcode: true,
    );
  }

  /// Adjusts quantity of line [lineId] by [delta]. If resulting quantity <= 0, line is removed.
  void adjustQuantity(String lineId, Qty delta) {
    final updatedCart = state.cart.adjustLineQuantity(lineId, delta, modifiedAt: _clock.now());
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: updatedCart, totals: totals);
  }

  /// Explicitly sets quantity of line [lineId] to [exactQty].
  void setLineQuantity(String lineId, Qty exactQty) {
    if (exactQty.milli <= 0) {
      removeLine(lineId);
      return;
    }

    final updatedCart = state.cart.updateLine(
      lineId,
      (CartLine l) => l.copyWith(qty: exactQty),
      modifiedAt: _clock.now(),
    );
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: updatedCart, totals: totals);
  }

  /// Removes a line item and saves it to [CartState.lastRemovedLine] to support Undo.
  void removeLine(String lineId) {
    CartLine? removed;
    for (final l in state.cart.lines) {
      if (l.id == lineId) {
        removed = l;
        break;
      }
    }

    final updatedCart = state.cart.removeLine(lineId, modifiedAt: _clock.now());
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(
      cart: updatedCart,
      totals: totals,
      lastRemovedLine: removed,
    );
  }

  /// Restores the last removed line.
  void undoRemoveLine() {
    if (state.lastRemovedLine == null) return;

    final line = state.lastRemovedLine!;
    final updatedCart = state.cart.addLine(line, modifiedAt: _clock.now());
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(
      cart: updatedCart,
      totals: totals,
      clearLastRemovedLine: true,
    );
  }

  /// Sets unit price for a specific line.
  void setLineUnitPrice(String lineId, Money newPrice) {
    final updatedCart = state.cart.updateLine(
      lineId,
      (CartLine l) => l.copyWith(unitPrice: newPrice),
      modifiedAt: _clock.now(),
    );
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: updatedCart, totals: totals);
  }

  /// Updates line details (price, discount, qty, note) in a single update.
  void updateLineDetails({
    required String lineId,
    Money? unitPrice,
    Money? lineDiscount,
    Qty? qty,
    String? note,
  }) {
    final updatedCart = state.cart.updateLine(
      lineId,
      (CartLine l) => l.copyWith(
        unitPrice: unitPrice ?? l.unitPrice,
        lineDiscount: lineDiscount ?? l.lineDiscount,
        qty: qty ?? l.qty,
        note: note ?? l.note,
      ),
      modifiedAt: _clock.now(),
    );
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: updatedCart, totals: totals);
  }

  /// Switches package / base unit for line [lineId].
  void setLinePackage(
    String lineId,
    ProductWithDetails product,
    ProductPackage? package,
  ) {
    final price = _calculator.resolveUnitPrice(
      product: product.product,
      package: package,
      defaultPriceTier: state.priceTier,
    );
    final cost = _calculator.resolveUnitCost(
      product: product.product,
      package: package,
    );
    final barcode = package?.barcode ??
        (product.barcodes.isNotEmpty ? product.barcodes.first.barcode : null);
    final unitName = package?.name ?? product.unit.name;
    final factorMilli = package?.factorMilli ?? 1000;

    final updatedCart = state.cart.updateLine(
      lineId,
      (CartLine l) => l.copyWith(
        packageId: package?.id,
        clearPackage: package == null,
        packageFactorMilli: factorMilli,
        unitName: unitName,
        unitPrice: price,
        unitCost: cost,
        barcode: barcode,
      ),
      modifiedAt: _clock.now(),
    );
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: updatedCart, totals: totals);
  }

  /// Sets specific line discount.
  void setLineDiscount(String lineId, Money discount) {
    final updatedCart = state.cart.updateLine(
      lineId,
      (CartLine l) => l.copyWith(lineDiscount: discount),
      modifiedAt: _clock.now(),
    );
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: updatedCart, totals: totals);
  }

  /// Sets cart-level discount.
  void setDiscount(CartDiscount? discount) {
    final updatedCart = state.cart.setDiscount(discount, modifiedAt: _clock.now());
    final totals = _calculator.computeCart(
      updatedCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: updatedCart, totals: totals);
  }

  /// Links a customer to the cart.
  void setCustomer(int? customerId) {
    final updatedCart = state.cart.setCustomer(customerId, modifiedAt: _clock.now());
    state = state.copyWith(cart: updatedCart);
  }

  /// Clears the unknown barcode event after S4 shows dialog/sheet.
  void clearUnknownBarcode() {
    state = state.copyWith(clearUnknownBarcode: true);
  }

  /// Sets the price tier explicitly ('retail' | 'wholesale').
  void setPriceTier(String tier) {
    if (state.priceTier == tier) return;
    state = state.copyWith(priceTier: tier);
  }

  /// Toggles price tier between retail and wholesale.
  void togglePriceTier() {
    final newTier = state.priceTier == 'retail' ? 'wholesale' : 'retail';
    state = state.copyWith(priceTier: newTier);
  }

  /// Parks current cart into `held_carts` and initializes a fresh cart.
  Future<void> parkCart({String? name, required int userId}) async {
    if (state.cart.isEmpty) return;

    await _heldCartsRepo.parkCart(
      cart: state.cart,
      userId: userId,
      name: name,
    );

    clearCart();
  }

  /// Resumes a parked cart by [uuid].
  Future<bool> resumeCart(String uuid) async {
    final cart = await _heldCartsRepo.resumeCart(uuid);
    if (cart == null) return false;

    final totals = _calculator.computeCart(
      cart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: cart, totals: totals);
    return true;
  }

  /// Loads an existing [Cart] into the notifier and recalculates totals.
  void loadCart(Cart cart) {
    final totals = _calculator.computeCart(
      cart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(cart: cart, totals: totals);
  }

  /// Clears the active cart.
  void clearCart() {
    final freshCart = Cart(
      id: _uuid.v4(),
      createdAt: _clock.now(),
    );
    final totals = _calculator.computeCart(
      freshCart,
      maxCashierDiscountPct: _maxDiscountPct,
    );
    state = state.copyWith(
      cart: freshCart,
      totals: totals,
      clearLastRemovedLine: true,
      clearUnknownBarcode: true,
    );
  }
}
