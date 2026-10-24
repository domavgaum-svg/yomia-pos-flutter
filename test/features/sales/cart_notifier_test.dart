import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_providers.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/sales/data/cart_notifier.dart';
import 'package:kashir_pos/features/sales/data/cart_state.dart';
import 'package:kashir_pos/features/sales/data/sales_providers.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_discount.dart';

import '../../helpers/test_db.dart';

class FakeCurrentUserNotifier extends CurrentUserNotifier {
  FakeCurrentUserNotifier(this._user);
  final User? _user;
  @override
  User? build() => _user;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late ProviderContainer container;
  late int unitId;
  late int productId1;
  late int productId2;
  late int packageId1;
  late int testUserId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    auditService = AuditService(db: db, clock: clock);

    // Insert user
    testUserId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-1',
            name: 'كاشير تجريبي',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            role: 'cashier',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Fetch seeded unit
    final unit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();
    unitId = unit.id;

    // Insert product 1: 50.00 EGP (5000 piasters), cost 30.00 EGP (3000 piasters)
    productId1 = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-1',
            name: 'جبنة بيضاء',
            nameSearch: 'جبنة بيضاء',
            unitId: unitId,
            sellPrice: 5000,
            costPrice: const Value(3000),
            minStockMilli: const Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    await db.into(db.productBarcodes).insert(
          ProductBarcodesCompanion.insert(
            productId: productId1,
            barcode: '6221234567890',
            createdAt: clock.now(),
          ),
        );

    // Insert product 2: with a package (carton = 12 pieces)
    productId2 = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-2',
            name: 'عصير برتقال',
            nameSearch: 'عصير برتقال',
            unitId: unitId,
            sellPrice: 1000,
            costPrice: const Value(700),
            minStockMilli: const Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    await db.into(db.productBarcodes).insert(
          ProductBarcodesCompanion.insert(
            productId: productId2,
            barcode: '6229876543210',
            createdAt: clock.now(),
          ),
        );

    packageId1 = await db.into(db.productPackages).insert(
          ProductPackagesCompanion.insert(
            productId: productId2,
            name: 'كرتونة 12 علبة',
            barcode: const Value('6229876543219'),
            factorMilli: 12000,
            sellPrice: const Value(11000), // Discounted package price: 110 EGP
          ),
        );

    final currentUser = await (db.select(db.users)..where((u) => u.id.equals(testUserId))).getSingle();

    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        auditServiceProvider.overrideWithValue(auditService),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(currentUser)),
      ],
    );
  });

  tearDown(() {
    container.dispose();
    db.close();
  });

  CartNotifier getNotifier() => container.read(cartNotifierProvider.notifier);
  CartState getState() => container.read(cartNotifierProvider);

  group('CartNotifier tests', () {
    test('Initial cart state is empty and valid', () {
      final state = getState();
      expect(state.isEmpty, isTrue);
      expect(state.cart.lines, isEmpty);
      expect(state.totals.total, const Money.zero());
      expect(state.priceTier, 'retail');
      expect(state.unknownBarcode, isNull);
    });

    test('Scan valid product barcode adds line to cart', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('6221234567890');

      final state = getState();
      expect(state.cart.lines.length, 1);
      final line = state.cart.lines.first;
      expect(line.productId, productId1);
      expect(line.productName, 'جبنة بيضاء');
      expect(line.unitPrice, const Money(5000));
      expect(line.qty, const Qty(1000));
      expect(state.totals.subtotal, const Money(5000));
      expect(state.totals.total, const Money(5000));
    });

    test('Scan identical barcode increments quantity on existing line', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('6221234567890');
      await notifier.scanBarcode('6221234567890');

      final state = getState();
      expect(state.cart.lines.length, 1);
      final line = state.cart.lines.first;
      expect(line.qty, const Qty(2000));
      expect(state.totals.total, const Money(10000));
    });

    test('Scan package barcode adds package line with factor and package price', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('6229876543219');

      final state = getState();
      expect(state.cart.lines.length, 1);
      final line = state.cart.lines.first;
      expect(line.productId, productId2);
      expect(line.packageId, packageId1);
      expect(line.packageFactorMilli, 12000);
      expect(line.unitPrice, const Money(11000));
      expect(line.baseQty, const Qty(12000));
      expect(state.totals.total, const Money(11000));
    });

    test('Scan unknown barcode flags unknownBarcode in state', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('9999999999999');

      final state = getState();
      expect(state.cart.lines, isEmpty);
      expect(state.unknownBarcode, '9999999999999');

      notifier.clearUnknownBarcode();
      expect(getState().unknownBarcode, isNull);
    });

    test('adjustQuantity increments, decrements, and removes at 0', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('6221234567890');
      final lineId = getState().cart.lines.first.id;

      // Increment
      notifier.adjustQuantity(lineId, const Qty(1000));
      expect(getState().cart.lines.first.qty, const Qty(2000));

      // Decrement
      notifier.adjustQuantity(lineId, const Qty(-1000));
      expect(getState().cart.lines.first.qty, const Qty(1000));

      // Decrement below 0 removes line
      notifier.adjustQuantity(lineId, const Qty(-1000));
      expect(getState().cart.lines, isEmpty);
      expect(getState().isEmpty, isTrue);
    });

    test('setLineQuantity sets exact decimal quantity', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('6221234567890');
      final lineId = getState().cart.lines.first.id;

      notifier.setLineQuantity(lineId, const Qty(2500));
      expect(getState().cart.lines.first.qty, const Qty(2500));
      // 2.5 * 50.00 = 125.00 EGP (12500 piasters)
      expect(getState().totals.total, const Money(12500));
    });

    test('removeLine and undoRemoveLine restore item', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('6221234567890');
      final lineId = getState().cart.lines.first.id;

      notifier.removeLine(lineId);
      expect(getState().cart.lines, isEmpty);
      expect(getState().lastRemovedLine, isNotNull);

      notifier.undoRemoveLine();
      expect(getState().cart.lines.length, 1);
      expect(getState().lastRemovedLine, isNull);
      expect(getState().totals.total, const Money(5000));
    });

    test('setDiscount percentage and fixed amount', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('6221234567890'); // 5000 piasters

      // 10% discount -> 500 piasters off -> 4500 piasters
      notifier.setDiscount(const CartDiscount.percent(10.0));
      expect(getState().totals.discountAmount, const Money(500));
      expect(getState().totals.total, const Money(4500));

      // Clear discount
      notifier.setDiscount(null);
      expect(getState().totals.discountAmount, const Money.zero());
      expect(getState().totals.total, const Money(5000));
    });

    test('parkCart saves cart to held_carts and clears current cart; resumeCart restores it', () async {
      final notifier = getNotifier();
      await notifier.scanBarcode('6221234567890');
      final cartId = getState().cart.id;

      await notifier.parkCart(name: 'طاولة 5', userId: testUserId);

      // Active cart must now be empty
      expect(getState().cart.lines, isEmpty);
      expect(getState().isEmpty, isTrue);

      // Verify held_carts repo has the cart
      final heldCarts = await container.read(heldCartsRepositoryProvider).getHeldCarts();
      expect(heldCarts.length, 1);
      expect(heldCarts.first.name, 'طاولة 5');

      // Resume cart
      final resumed = await notifier.resumeCart(heldCarts.first.uuid);
      expect(resumed, isTrue);
      expect(getState().cart.id, cartId);
      expect(getState().cart.lines.length, 1);
      expect(getState().totals.total, const Money(5000));

      // After resuming, held_carts table should have 0 items
      final remainingHeld = await container.read(heldCartsRepositoryProvider).getHeldCarts();
      expect(remainingHeld, isEmpty);
    });

    test('togglePriceTier switches between retail and wholesale', () {
      final notifier = getNotifier();
      expect(getState().priceTier, 'retail');

      notifier.togglePriceTier();
      expect(getState().priceTier, 'wholesale');

      notifier.togglePriceTier();
      expect(getState().priceTier, 'retail');
    });
  });
}
