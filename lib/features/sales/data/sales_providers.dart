import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audit/audit_providers.dart';
import '../../../core/db/app_database.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/utils/providers.dart';
import '../../shifts/data/shift_providers.dart';
import '../../stock/data/stock_providers.dart';
import '../domain/models/invoice_with_details.dart';
import '../domain/services/cart_calculator.dart';
import '../domain/services/invoice_service.dart';
import '../domain/services/receipt_service.dart';
import 'cart_notifier.dart';
import 'cart_state.dart';
import 'held_carts_repository.dart';
import 'invoice_repository.dart';

final cartCalculatorProvider = Provider<CartCalculator>((ref) {
  return const CartCalculator();
});

final heldCartsRepositoryProvider = Provider<HeldCartsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(clockProvider);
  final uuid = ref.watch(uuidProvider);
  return HeldCartsRepository(
    db: db,
    clock: clock,
    uuidGenerator: uuid,
  );
});

final heldCartsStreamProvider = StreamProvider<List<HeldCart>>((ref) {
  final repo = ref.watch(heldCartsRepositoryProvider);
  return repo.watchHeldCarts();
});

/// Controls whether the embedded camera scanner in the SaleScreen is active.
class SaleCameraExpandedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setExpanded(bool value) => state = value;
  void toggle() => state = !state;
}

final saleCameraExpandedProvider =
    NotifierProvider<SaleCameraExpandedNotifier, bool>(SaleCameraExpandedNotifier.new);

final cartNotifierProvider =
    NotifierProvider<CartNotifier, CartState>(CartNotifier.new);

final invoiceRepositoryProvider = Provider<InvoiceRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(clockProvider);
  return InvoiceRepository(db: db, clock: clock);
});

final invoiceServiceProvider = Provider<InvoiceService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final invoiceRepo = ref.watch(invoiceRepositoryProvider);
  final stockRepo = ref.watch(stockRepositoryProvider);
  final shiftService = ref.watch(shiftServiceProvider);
  final counterService = ref.watch(counterServiceProvider);
  final cartCalculator = ref.watch(cartCalculatorProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final auditService = ref.watch(auditServiceProvider);
  final clock = ref.watch(clockProvider);
  final uuid = ref.watch(uuidProvider);

  return InvoiceService(
    db: db,
    invoiceRepo: invoiceRepo,
    stockRepo: stockRepo,
    shiftService: shiftService,
    counterService: counterService,
    cartCalculator: cartCalculator,
    settingsRepo: settingsRepo,
    auditService: auditService,
    clock: clock,
    uuidGenerator: uuid,
  );
});

final activeCustomersStreamProvider = StreamProvider<List<Customer>>((ref) {
  final repo = ref.watch(invoiceRepositoryProvider);
  return repo.watchActiveCustomers();
});

final receiptServiceProvider = Provider<ReceiptService>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  return ReceiptService(settingsRepo: settingsRepo);
});

final returnsStreamProvider =
    StreamProvider.autoDispose<List<InvoiceWithDetails>>((ref) {
  final repo = ref.watch(invoiceRepositoryProvider);
  return repo.watchReturns();
});

final recentSalesStreamProvider =
    StreamProvider.autoDispose<List<InvoiceWithDetails>>((ref) {
  final repo = ref.watch(invoiceRepositoryProvider);
  return repo.watchRecentSales(limit: 15);
});
