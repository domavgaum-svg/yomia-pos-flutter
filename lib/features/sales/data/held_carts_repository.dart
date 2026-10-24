import 'dart:convert';
import 'package:drift/drift.dart';
import '../../../core/db/app_database.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/uuid_generator.dart';
import '../domain/models/cart.dart';

/// Repository for persisting and managing held (parked) carts in SQLite.
class HeldCartsRepository {
  HeldCartsRepository({
    required this.db,
    this.clock = const SystemClock(),
    this.uuidGenerator = const UuidGenerator(),
  });

  final AppDatabase db;
  final Clock clock;
  final UuidGenerator uuidGenerator;

  /// Returns a stream of all held carts ordered by creation time descending.
  Stream<List<HeldCart>> watchHeldCarts() {
    return (db.select(db.heldCarts)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  /// Retrieves all held carts ordered by creation time descending.
  Future<List<HeldCart>> getHeldCarts() {
    return (db.select(db.heldCarts)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  /// Parks (persists) a [cart] into `held_carts` with an optional display [name].
  Future<HeldCart> parkCart({
    required Cart cart,
    required int userId,
    String? name,
  }) async {
    final now = clock.now();
    final jsonPayload = jsonEncode(cart.toJson());

    final entry = HeldCartsCompanion.insert(
      uuid: uuidGenerator.v4(),
      userId: userId,
      name: Value(name ?? cart.name),
      payload: jsonPayload,
      createdAt: now,
    );

    final id = await db.into(db.heldCarts).insert(entry);
    return (db.select(db.heldCarts)..where((t) => t.id.equals(id))).getSingle();
  }

  /// Resumes a parked cart by [uuid], deleting it from `held_carts` in the same operation.
  Future<Cart?> resumeCart(String uuid) async {
    return db.transaction(() async {
      final record = await (db.select(db.heldCarts)..where((t) => t.uuid.equals(uuid)))
          .getSingleOrNull();

      if (record == null) return null;

      // Delete from held_carts as it is being resumed
      await (db.delete(db.heldCarts)..where((t) => t.uuid.equals(uuid))).go();

      final decoded = jsonDecode(record.payload) as Map<String, dynamic>;
      return Cart.fromJson(decoded);
    });
  }

  /// Deletes a parked cart by [uuid] without resuming it.
  Future<int> deleteHeldCart(String uuid) {
    return (db.delete(db.heldCarts)..where((t) => t.uuid.equals(uuid))).go();
  }

  /// Automatically purges held carts older than [olderThan] (default 7 days per docs/03 §16).
  Future<int> purgeOldCarts({Duration olderThan = const Duration(days: 7)}) {
    final cutoff = clock.now().subtract(olderThan);
    final cutoffMillis = cutoff.toUtc().millisecondsSinceEpoch;
    return (db.delete(db.heldCarts)..where((t) => t.createdAt.isSmallerThanValue(cutoffMillis)))
        .go();
  }
}
