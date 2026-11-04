import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/stock/data/stock_receipt_repository.dart';
import 'package:kashir_pos/features/stock/domain/models/stock_receipt_models.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_receipt_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late CounterService counterService;
  late StockReceiptRepository repo;
  late SettingsRepository settingsRepo;
  late AuditService audit;
  late StockReceiptService service;

  late User testOwner;
  late User testCashier;
  late Unit testUnit;
  late Product testProduct;
  late ProductPackage testPackage;
  late Supplier testSupplier;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 11, 0, 0));
    counterService = CounterService(db);
    repo = StockReceiptRepository(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.stockReceiptsEnabled, true);

    audit = AuditService(db: db, clock: clock);
    service = StockReceiptService(
      db: db,
      stockReceiptRepository: repo,
      counterService: counterService,
      auditService: audit,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
      clock: clock,
    );

    // Seed test users
    final now = clock.now();
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner',
            name: 'المالك أحمد',
            role: 'owner',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            createdAt: now,
            updatedAt: now,
          ),
        );
    testOwner = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier',
            name: 'الكاشير محمود',
            role: 'cashier',
            pinHash: Uint8List.fromList([9, 8, 7, 6]),
            pinSalt: Uint8List.fromList([5, 4, 3, 2]),
            pinIterations: 10,
            createdAt: now,
            updatedAt: now,
          ),
        );
    testCashier = await (db.select(db.users)..where((u) => u.id.equals(cashierId))).getSingle();

    // Units are pre-seeded by TestDb
    final units = await db.select(db.units).get();
    testUnit = units.first;

    final prodId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-tuna',
            name: 'تونة صن شاين قطعة واحدة 185جم',
            nameSearch: 'تونة صن شاين قطعة واحدة 185جم',
            unitId: testUnit.id,
            costPrice: const Value(4000), // 40.00 EGP initial cost
            sellPrice: 5500, // 55.00 EGP
            wholesalePrice: const Value(5000),
            trackStock: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );
    testProduct = await (db.select(db.products)..where((p) => p.id.equals(prodId))).getSingle();

    // Package: Carton of 24 pieces (factor = 24000)
    final pkgId = await db.into(db.productPackages).insert(
          ProductPackagesCompanion.insert(
            productId: testProduct.id,
            name: 'كرتونة 24 علبة',
            factorMilli: 24000,
            sellPrice: const Value(120000),
            wholesalePrice: const Value(115000),
            isActive: const Value(true),
          ),
        );
    testPackage = await (db.select(db.productPackages)..where((p) => p.id.equals(pkgId))).getSingle();

    // Seed Supplier
    final supId = await db.into(db.suppliers).insert(
          SuppliersCompanion.insert(
            uuid: 'sup-sunshine',
            name: 'المصرية للأغذية وتوزيع التونة',
            phone: const Value('01122334455'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    testSupplier = await (db.select(db.suppliers)..where((s) => s.id.equals(supId))).getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  group('StockReceiptService Tests', () {
    test('Receiving base units creates receipt, purchase movement, updates product cost & logs audit', () async {
      // 50 pieces at 42.50 EGP each (4250 piasters)
      final input = StockReceiptInput(
        supplierId: testSupplier.id,
        note: 'فاتورة توريد رقم 1044',
        items: [
          const StockReceiptItemInput(
            productId: 1,
            qty: Qty(50000), // 50 pieces
            unitCost: Money(4250), // 42.50 EGP
          ),
        ],
      );

      final result = await service.createReceipt(input, operator: testOwner);

      // Verify Receipt & items
      expect(result.receipt.id, isPositive);
      expect(result.receipt.number, equals('REC-000001'));
      expect(result.receipt.totalCost, equals(50 * 4250)); // 212500 piasters = 2,125.00 EGP
      expect(result.items.length, equals(1));
      expect(result.items.first.qty.milli, equals(50000));
      expect(result.items.first.baseQty.milli, equals(50000));

      // Verify Stock Movement
      final movements = await db.select(db.stockMovements).get();
      expect(movements.length, equals(1));
      final m = movements.first;
      expect(m.type, equals('purchase'));
      expect(m.productId, equals(testProduct.id));
      expect(m.qtyMilli, equals(50000)); // +50 pieces
      expect(m.unitCost, equals(4250));
      expect(m.refType, equals('receipt'));
      expect(m.refId, equals(result.receipt.id));

      // Verify Cost Policy 'last' updated product.costPrice
      final updatedProd = await (db.select(db.products)..where((p) => p.id.equals(testProduct.id))).getSingle();
      expect(updatedProd.costPrice, equals(4250)); // Updated from 4000 to 4250

      // Verify Audit logs
      final logs = await db.select(db.auditLogs).get();
      expect(logs.any((l) => l.action == 'receipt.create'), isTrue);
      expect(logs.any((l) => l.action == 'product.cost_change'), isTrue);
    });

    test('Receiving packages converts base quantity, base unit cost and updates stock in base units', () async {
      // 5 cartons (each 24 pieces) at 960.00 EGP per carton (96000 piasters)
      // Base cost per piece = 960.00 / 24 = 40.00 EGP (4000 piasters)
      // Total base qty = 5 * 24 = 120 pieces (120000 milli)
      final input = StockReceiptInput(
        supplierId: testSupplier.id,
        items: [
          StockReceiptItemInput(
            productId: testProduct.id,
            packageId: testPackage.id,
            qty: const Qty(5000), // 5 cartons
            unitCost: const Money(96000), // 960.00 EGP per carton
          ),
        ],
      );

      final result = await service.createReceipt(input, operator: testOwner);

      expect(result.receipt.totalCost, equals(5 * 96000)); // 480000 piasters = 4,800.00 EGP
      final item = result.items.first;
      expect(item.qty.milli, equals(5000)); // 5 cartons
      expect(item.baseQty.milli, equals(120000)); // 120 base pieces

      // Verify Stock movement
      final movements = await db.select(db.stockMovements).get();
      final m = movements.first;
      expect(m.qtyMilli, equals(120000)); // 120 base units
      expect(m.unitCost, equals(4000)); // 40.00 EGP per base unit

      // Master product cost price is updated to 4000 piasters
      final updatedProd = await (db.select(db.products)..where((p) => p.id.equals(testProduct.id))).getSingle();
      expect(updatedProd.costPrice, equals(4000));
    });

    test('Purchase return to supplier creates negative movement in base units and audits', () async {
      // First create receipt of 10 pieces
      final input = StockReceiptInput(
        supplierId: testSupplier.id,
        items: [
          StockReceiptItemInput(
            productId: testProduct.id,
            qty: const Qty(10000),
            unitCost: const Money(4000),
          ),
        ],
      );
      final receipt = await service.createReceipt(input, operator: testOwner);

      // Return 2 pieces
      await service.createPurchaseReturn(
        receiptId: receipt.receipt.id,
        productId: testProduct.id,
        returnBaseQty: const Qty(2000),
        unitCost: const Money(4000),
        reason: 'علب معطوبة أثناء النقل',
        operator: testOwner,
      );

      final movements = await (db.select(db.stockMovements)
            ..where((m) => m.type.equals('purchase_return')))
          .get();

      expect(movements.length, equals(1));
      final ret = movements.first;
      expect(ret.qtyMilli, equals(-2000)); // -2 pieces
      expect(ret.note, contains('علب معطوبة'));

      final logs = await db.select(db.auditLogs).get();
      expect(logs.any((l) => l.action == 'receipt.purchase_return'), isTrue);
    });

    test('Cashier is blocked from creating goods receipts', () async {
      final input = StockReceiptInput(
        items: [
          StockReceiptItemInput(
            productId: testProduct.id,
            qty: const Qty(5000),
            unitCost: const Money(4000),
          ),
        ],
      );

      expect(
        () => service.createReceipt(input, operator: testCashier),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('Creating receipt is blocked when stockReceiptsEnabled is false', () async {
      await settingsRepo.setBool(SettingsKeys.stockReceiptsEnabled, false);

      final input = StockReceiptInput(
        items: [
          StockReceiptItemInput(
            productId: testProduct.id,
            qty: const Qty(5000),
            unitCost: const Money(4000),
          ),
        ],
      );

      expect(
        () => service.createReceipt(input, operator: testOwner),
        throwsA(isA<BusinessRuleException>().having((e) => e.key, 'key', 'stock_receipts_disabled')),
      );
    });
  });
}
