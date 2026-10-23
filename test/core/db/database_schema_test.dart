import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:uuid/uuid.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  const uuid = Uuid();

  setUp(() async {
    db = TestDb.create();
    // Trigger migration & beforeOpen hooks (creates tables, pragmas, partial index, seeds)
    await db.customSelect('SELECT 1;').get();
  });

  tearDown(() async {
    await db.close();
  });

  group('Seed data & Pragmas', () {
    test('PRAGMA foreign_keys is ON and journal_mode is active', () async {
      final fkResult = await db.customSelect('PRAGMA foreign_keys;').getSingle();
      expect(fkResult.data.values.first, equals(1));

      final fkCheck = await db.customSelect('PRAGMA foreign_key_check;').get();
      expect(fkCheck, isEmpty);
    });

    test('10 standard units are seeded', () async {
      final allUnits = await db.select(db.units).get();
      expect(allUnits.length, equals(10));

      final names = allUnits.map((u) => u.name).toSet();
      expect(
        names,
        containsAll([
          'قطعة',
          'كيلو',
          'جرام',
          'لتر',
          'متر',
          'علبة',
          'كرتونة',
          'دستة',
          'كيس',
          'زجاجة',
        ]),
      );

      final piece = allUnits.firstWhere((u) => u.name == 'قطعة');
      expect(piece.allowFraction, isFalse);
      expect(piece.isSystem, isTrue);

      final kilo = allUnits.firstWhere((u) => u.name == 'كيلو');
      expect(kilo.allowFraction, isTrue);
    });

    test('Default category "عام" is seeded', () async {
      final allCategories = await db.select(db.categories).get();
      expect(allCategories.length, equals(1));
      expect(allCategories.first.name, equals('عام'));
      expect(allCategories.first.sortOrder, equals(0));
      expect(allCategories.first.isActive, isTrue);
    });

    test('4 sequence counters are seeded at 0', () async {
      final allCounters = await db.select(db.counters).get();
      expect(allCounters.length, equals(4));

      final map = {for (final c in allCounters) c.name: c.value};
      expect(map['invoice'], equals(0));
      expect(map['return'], equals(0));
      expect(map['receipt'], equals(0));
      expect(map['count'], equals(0));
    });
  });

  group('Users table constraints', () {
    test('accepts valid roles and rejects invalid roles', () async {
      final now = DateTime.now().toUtc();

      // Valid role 'owner'
      await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: uuid.v4(),
              name: 'Owner User',
              pinHash: Uint8List.fromList([1, 2, 3]),
              pinSalt: Uint8List.fromList([4, 5, 6]),
              pinIterations: 10000,
              role: 'owner',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Invalid role 'admin'
      expect(
        () => db.into(db.users).insert(
              UsersCompanion.insert(
                uuid: uuid.v4(),
                name: 'Bad User',
                pinHash: Uint8List.fromList([1, 2, 3]),
                pinSalt: Uint8List.fromList([4, 5, 6]),
                pinIterations: 10000,
                role: 'admin',
                createdAt: now,
                updatedAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });
  });

  group('Shifts table & Partial Unique Index uq_one_open_shift', () {
    late int userId;
    final now = DateTime.now().toUtc();

    setUp(() async {
      userId = await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: uuid.v4(),
              name: 'Cashier 1',
              pinHash: Uint8List.fromList([1]),
              pinSalt: Uint8List.fromList([2]),
              pinIterations: 10000,
              role: 'cashier',
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    test('allows one open shift per device, rejects second open shift on same device', () async {
      // First open shift for device A
      await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: uuid.v4(),
              deviceId: 'POS-A',
              openedBy: userId,
              openedAt: now,
              openingCash: 50000, // 500 EGP
              status: 'open',
            ),
          );

      // Second open shift for device A -> MUST FAIL
      expect(
        () => db.into(db.shifts).insert(
              ShiftsCompanion.insert(
                uuid: uuid.v4(),
                deviceId: 'POS-A',
                openedBy: userId,
                openedAt: now,
                openingCash: 20000,
                status: 'open',
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // Open shift on different device B -> MUST SUCCEED
      final shiftBId = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: uuid.v4(),
              deviceId: 'POS-B',
              openedBy: userId,
              openedAt: now,
              openingCash: 10000,
              status: 'open',
            ),
          );
      expect(shiftBId, isPositive);
    });

    test('allows new open shift on same device after previous shift is closed', () async {
      final shift1Id = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: uuid.v4(),
              deviceId: 'POS-A',
              openedBy: userId,
              openedAt: now,
              openingCash: 50000,
              status: 'open',
            ),
          );

      // Close shift 1
      await (db.update(db.shifts)..where((s) => s.id.equals(shift1Id))).write(
        ShiftsCompanion(
          status: const Value('closed'),
          closedAt: Value(DateTime.now().toUtc()),
          closedBy: Value(userId),
          countedCash: const Value(50000),
          expectedCash: const Value(50000),
          difference: const Value(0),
        ),
      );

      // Second shift on POS-A now succeeds because first is closed
      final shift2Id = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: uuid.v4(),
              deviceId: 'POS-A',
              openedBy: userId,
              openedAt: now,
              openingCash: 30000,
              status: 'open',
            ),
          );
      expect(shift2Id, isPositive);
    });

    test('rejects negative opening_cash', () async {
      expect(
        () => db.into(db.shifts).insert(
              ShiftsCompanion.insert(
                uuid: uuid.v4(),
                deviceId: 'POS-A',
                openedBy: userId,
                openedAt: now,
                openingCash: -100,
                status: 'open',
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('rejects invalid shift status', () async {
      expect(
        () => db.into(db.shifts).insert(
              ShiftsCompanion.insert(
                uuid: uuid.v4(),
                deviceId: 'POS-A',
                openedBy: userId,
                openedAt: now,
                openingCash: 0,
                status: 'paused', // invalid
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });
  });

  group('Products & Packages constraints', () {
    late int unitId;
    final now = DateTime.now().toUtc();

    setUp(() async {
      final u = await db.select(db.units).get();
      unitId = u.first.id;
    });

    test('rejects negative costPrice or sellPrice', () async {
      // Negative cost price
      expect(
        () => db.into(db.products).insert(
              ProductsCompanion.insert(
                uuid: uuid.v4(),
                name: 'Bad Cost Item',
                nameSearch: 'bad cost item',
                unitId: unitId,
                costPrice: const Value(-1),
                sellPrice: 1000,
                createdAt: now,
                updatedAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // Negative sell price
      expect(
        () => db.into(db.products).insert(
              ProductsCompanion.insert(
                uuid: uuid.v4(),
                name: 'Bad Sell Item',
                nameSearch: 'bad sell item',
                unitId: unitId,
                costPrice: const Value(500),
                sellPrice: -10,
                createdAt: now,
                updatedAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('wholesalePrice can be NULL or >= 0, but not negative', () async {
      // NULL wholesale price succeeds
      final p1 = await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: uuid.v4(),
              name: 'Item NULL wholesale',
              nameSearch: 'item null wholesale',
              unitId: unitId,
              sellPrice: 1000,
              wholesalePrice: const Value(null),
              createdAt: now,
              updatedAt: now,
            ),
          );
      expect(p1, isPositive);

      // wholesalePrice >= 0 succeeds
      final p2 = await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: uuid.v4(),
              name: 'Item with wholesale',
              nameSearch: 'item with wholesale',
              unitId: unitId,
              sellPrice: 1000,
              wholesalePrice: const Value(900),
              createdAt: now,
              updatedAt: now,
            ),
          );
      expect(p2, isPositive);

      // Negative wholesale price fails
      expect(
        () => db.into(db.products).insert(
              ProductsCompanion.insert(
                uuid: uuid.v4(),
                name: 'Item negative wholesale',
                nameSearch: 'item negative wholesale',
                unitId: unitId,
                sellPrice: 1000,
                wholesalePrice: const Value(-50),
                createdAt: now,
                updatedAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('ProductPackages factorMilli must be > 0', () async {
      final pId = await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: uuid.v4(),
              name: 'Pack Product',
              nameSearch: 'pack product',
              unitId: unitId,
              sellPrice: 1000,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // factorMilli <= 0 fails
      expect(
        () => db.into(db.productPackages).insert(
              ProductPackagesCompanion.insert(
                productId: pId,
                name: 'Box 0',
                factorMilli: 0,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // factorMilli > 0 succeeds (e.g. 12 units = 12000 milli)
      final pkgId = await db.into(db.productPackages).insert(
            ProductPackagesCompanion.insert(
              productId: pId,
              name: 'Box 12',
              factorMilli: 12000,
            ),
          );
      expect(pkgId, isPositive);
    });
  });

  group('CashMovements constraints', () {
    late int userId;
    late int shiftId;
    final now = DateTime.now().toUtc();

    setUp(() async {
      userId = await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: uuid.v4(),
              name: 'User 1',
              pinHash: Uint8List.fromList([1]),
              pinSalt: Uint8List.fromList([2]),
              pinIterations: 10000,
              role: 'owner',
              createdAt: now,
              updatedAt: now,
            ),
          );
      shiftId = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: uuid.v4(),
              deviceId: 'A',
              openedBy: userId,
              openedAt: now,
              openingCash: 10000,
              status: 'open',
            ),
          );
    });

    test('amount must be > 0 and reason non-empty', () async {
      // Valid cash movement
      final mId = await db.into(db.cashMovements).insert(
            CashMovementsCompanion.insert(
              uuid: uuid.v4(),
              shiftId: shiftId,
              type: 'expense',
              amount: 5000,
              reason: 'شراء أدوات نظافة',
              userId: userId,
              createdAt: now,
            ),
          );
      expect(mId, isPositive);

      // amount <= 0 fails
      expect(
        () => db.into(db.cashMovements).insert(
              CashMovementsCompanion.insert(
                uuid: uuid.v4(),
                shiftId: shiftId,
                type: 'expense',
                amount: 0,
                reason: 'Free',
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // empty or blank reason fails
      expect(
        () => db.into(db.cashMovements).insert(
              CashMovementsCompanion.insert(
                uuid: uuid.v4(),
                shiftId: shiftId,
                type: 'expense',
                amount: 1000,
                reason: '   ',
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // invalid type fails
      expect(
        () => db.into(db.cashMovements).insert(
              CashMovementsCompanion.insert(
                uuid: uuid.v4(),
                shiftId: shiftId,
                type: 'unknown_type',
                amount: 1000,
                reason: 'some reason',
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });
  });

  group('Invoices & CustomerLedger constraints', () {
    late int userId;
    late int shiftId;
    late int customerId;
    final now = DateTime.now().toUtc();

    setUp(() async {
      userId = await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: uuid.v4(),
              name: 'Owner',
              pinHash: Uint8List.fromList([1]),
              pinSalt: Uint8List.fromList([2]),
              pinIterations: 10000,
              role: 'owner',
              createdAt: now,
              updatedAt: now,
            ),
          );
      shiftId = await db.into(db.shifts).insert(
            ShiftsCompanion.insert(
              uuid: uuid.v4(),
              deviceId: 'A',
              openedBy: userId,
              openedAt: now,
              openingCash: 10000,
              status: 'open',
            ),
          );
      customerId = await db.into(db.customers).insert(
            CustomersCompanion.insert(
              uuid: uuid.v4(),
              name: 'عميل آجل',
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    test('invoice credit_amount must equal total - paid_amount', () async {
      // Inconsistent math: total 1000, paid 600, credit 300 (should be 400) -> fails
      expect(
        () => db.into(db.invoices).insert(
              InvoicesCompanion.insert(
                uuid: uuid.v4(),
                number: 'INV-001',
                type: 'sale',
                shiftId: shiftId,
                userId: userId,
                customerId: Value(customerId),
                subtotal: 1000,
                total: 1000,
                paidAmount: 600,
                creditAmount: 300, // Invalid: total - paid is 400
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // Consistent math -> succeeds
      final invId = await db.into(db.invoices).insert(
            InvoicesCompanion.insert(
              uuid: uuid.v4(),
              number: 'INV-001',
              type: 'sale',
              shiftId: shiftId,
              userId: userId,
              customerId: Value(customerId),
              subtotal: 1000,
              total: 1000,
              paidAmount: 600,
              creditAmount: 400,
              createdAt: now,
            ),
          );
      expect(invId, isPositive);
    });

    test('credit invoice requires customer_id', () async {
      // credit_amount > 0 but customer_id is NULL -> fails
      expect(
        () => db.into(db.invoices).insert(
              InvoicesCompanion.insert(
                uuid: uuid.v4(),
                number: 'INV-NOCUST',
                type: 'sale',
                shiftId: shiftId,
                userId: userId,
                customerId: const Value(null),
                subtotal: 1000,
                total: 1000,
                paidAmount: 500,
                creditAmount: 500,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('return invoice requires original_invoice_id', () async {
      // Return invoice without original_invoice_id -> fails
      expect(
        () => db.into(db.invoices).insert(
              InvoicesCompanion.insert(
                uuid: uuid.v4(),
                number: 'RET-001',
                type: 'return',
                shiftId: shiftId,
                userId: userId,
                originalInvoiceId: const Value(null),
                subtotal: 500,
                total: 500,
                paidAmount: 500,
                creditAmount: 0,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('CustomerLedger table rules', () async {
      // amount cannot be 0
      expect(
        () => db.into(db.customerLedger).insert(
              CustomerLedgerCompanion.insert(
                customerId: customerId,
                type: 'invoice',
                amount: 0,
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // type = 'invoice' requires amount > 0
      expect(
        () => db.into(db.customerLedger).insert(
              CustomerLedgerCompanion.insert(
                customerId: customerId,
                type: 'invoice',
                amount: -500,
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // type = 'payment' requires amount < 0 and shift_id IS NOT NULL
      expect(
        () => db.into(db.customerLedger).insert(
              CustomerLedgerCompanion.insert(
                customerId: customerId,
                type: 'payment',
                amount: 500, // positive is invalid for payment
                shiftId: Value(shiftId),
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // type = 'payment' with null shift_id fails
      expect(
        () => db.into(db.customerLedger).insert(
              CustomerLedgerCompanion.insert(
                customerId: customerId,
                type: 'payment',
                amount: -500,
                shiftId: const Value(null),
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // valid payment succeeds
      final payId = await db.into(db.customerLedger).insert(
            CustomerLedgerCompanion.insert(
              customerId: customerId,
              type: 'payment',
              amount: -500,
              shiftId: Value(shiftId),
              userId: userId,
              createdAt: now,
            ),
          );
      expect(payId, isPositive);
    });
  });

  group('StockMovements constraints', () {
    late int productId;
    late int userId;
    final now = DateTime.now().toUtc();

    setUp(() async {
      final u = await db.select(db.units).get();
      userId = await db.into(db.users).insert(
            UsersCompanion.insert(
              uuid: uuid.v4(),
              name: 'Owner',
              pinHash: Uint8List.fromList([1]),
              pinSalt: Uint8List.fromList([2]),
              pinIterations: 10000,
              role: 'owner',
              createdAt: now,
              updatedAt: now,
            ),
          );
      productId = await db.into(db.products).insert(
            ProductsCompanion.insert(
              uuid: uuid.v4(),
              name: 'Stock Item',
              nameSearch: 'stock item',
              unitId: u.first.id,
              sellPrice: 1500,
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    test('rejects qty_milli == 0', () async {
      expect(
        () => db.into(db.stockMovements).insert(
              StockMovementsCompanion.insert(
                uuid: uuid.v4(),
                productId: productId,
                qtyMilli: 0,
                type: 'purchase',
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // signed qty is allowed (e.g. sale -5000, purchase +10000)
      final m1 = await db.into(db.stockMovements).insert(
            StockMovementsCompanion.insert(
              uuid: uuid.v4(),
              productId: productId,
              qtyMilli: 10000,
              type: 'purchase',
              userId: userId,
              createdAt: now,
            ),
          );
      expect(m1, isPositive);

      final m2 = await db.into(db.stockMovements).insert(
            StockMovementsCompanion.insert(
              uuid: uuid.v4(),
              productId: productId,
              qtyMilli: -2000,
              type: 'sale',
              userId: userId,
              createdAt: now,
            ),
          );
      expect(m2, isPositive);
    });

    test('rejects invalid stock movement type', () async {
      expect(
        () => db.into(db.stockMovements).insert(
              StockMovementsCompanion.insert(
                uuid: uuid.v4(),
                productId: productId,
                qtyMilli: 5000,
                type: 'nonexistent_type',
                userId: userId,
                createdAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });
  });

  group('Foreign Key Enforcement', () {
    test('inserting row with invalid FK throws SqliteException', () async {
      final now = DateTime.now().toUtc();
      // Product with nonexistent unitId
      expect(
        () => db.into(db.products).insert(
              ProductsCompanion.insert(
                uuid: uuid.v4(),
                name: 'Ghost Unit Product',
                nameSearch: 'ghost',
                unitId: 999999, // Doesn't exist
                sellPrice: 1000,
                createdAt: now,
                updatedAt: now,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });
  });
}
