import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/db/app_database.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/utils/providers.dart';
import '../domain/services/cart_calculator.dart';
import 'cart_notifier.dart';
import 'cart_state.dart';
import 'held_carts_repository.dart';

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

final cartNotifierProvider =
    NotifierProvider<CartNotifier, CartState>(CartNotifier.new);
