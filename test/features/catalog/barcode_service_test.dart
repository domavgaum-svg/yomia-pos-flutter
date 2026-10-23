import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/barcode_models.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/catalog/domain/services/barcode_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late ProductRepository productRepo;
  late BarcodeService barcodeService;
  late FakeClock clock;
  late int defaultCategoryId;
  late int defaultUnitId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));
    productRepo = ProductRepository(db: db, clock: clock);
    barcodeService = BarcodeService(productRepository: productRepo);

    final categories = await db.select(db.categories).get();
    defaultCategoryId = categories.first.id;

    final units = await db.select(db.units).get();
    defaultUnitId = units.first.id;
  });

  tearDown(() async {
    await db.close();
  });

  group('BarcodeService.lookup', () {
    test('resolves exact product barcode', () async {
      final productId = await productRepo.createProduct(
        ProductInput(
          name: 'شيبسي عائلي بالجبنة',
          categoryId: defaultCategoryId,
          unitId: defaultUnitId,
          sellPrice: 1500, // 15 EGP
          costPrice: 1100,
          barcodes: const ['6221234567890'],
        ),
        userId: 1,
      );

      final result = await barcodeService.lookup('6221234567890');

      expect(result, isA<BarcodeFoundProduct>());
      final found = result as BarcodeFoundProduct;
      expect(found.product.product.id, productId);
      expect(found.product.product.name, 'شيبسي عائلي بالجبنة');
      expect(found.matchedBarcode, '6221234567890');
      expect(found.isFound, isTrue);
      expect(found.isNotFound, isFalse);
    });

    test('preserves leading zeros in barcode lookup', () async {
      await productRepo.createProduct(
        ProductInput(
          name: 'منتج بباركود يبدأ بأصفار',
          categoryId: defaultCategoryId,
          unitId: defaultUnitId,
          sellPrice: 2000,
          barcodes: const ['0001234567890'],
        ),
        userId: 1,
      );

      final result = await barcodeService.lookup('0001234567890');
      expect(result, isA<BarcodeFoundProduct>());
      expect((result as BarcodeFoundProduct).product.product.name, 'منتج بباركود يبدأ بأصفار');
      expect(result.normalizedBarcode, '0001234567890');
    });

    test('normalizes raw barcode with whitespace and Arabic-Indic numerals', () async {
      await productRepo.createProduct(
        ProductInput(
          name: 'بسكويت شوكولاتة',
          categoryId: defaultCategoryId,
          unitId: defaultUnitId,
          sellPrice: 500,
          barcodes: const ['6224000123456'],
        ),
        userId: 1,
      );

      // Input with leading/trailing space and Eastern Arabic digits
      // '٦٢٢٤٠٠٠١٢٣٤٥٦' corresponds to '6224000123456'
      const rawInput = '  ٦٢٢٤٠٠٠١٢٣٤٥٦  ';
      final result = await barcodeService.lookup(rawInput);

      expect(result, isA<BarcodeFoundProduct>());
      expect(result.normalizedBarcode, '6224000123456');
      expect((result as BarcodeFoundProduct).product.product.name, 'بسكويت شوكولاتة');
    });

    test('resolves product package (wholesale carton/box barcode)', () async {
      final productId = await productRepo.createProduct(
        ProductInput(
          name: 'علبة تونة صن شاين',
          categoryId: defaultCategoryId,
          unitId: defaultUnitId,
          sellPrice: 4500,
          barcodes: const ['6221111222333'],
        ),
        userId: 1,
      );

      // Insert carton package (24 units per carton)
      await db.into(db.productPackages).insert(
            ProductPackagesCompanion.insert(
              productId: productId,
              name: 'كرتونة 24 علبة',
              factorMilli: 24000,
              sellPrice: const drift.Value(100000), // 1000 EGP
              wholesalePrice: const drift.Value(95000),
              barcode: const drift.Value('6229999888777'),
              isActive: const drift.Value(true),
            ),
          );

      final result = await barcodeService.lookup('6229999888777');

      expect(result, isA<BarcodeFoundPackage>());
      final found = result as BarcodeFoundPackage;
      expect(found.package.name, 'كرتونة 24 علبة');
      expect(found.package.factorMilli, 24000);
      expect(found.product.product.name, 'علبة تونة صن شاين');
      expect(found.isFound, isTrue);
    });

    test('returns BarcodeNotFound for unregistered barcodes', () async {
      final result = await barcodeService.lookup('9999999999999');

      expect(result, isA<BarcodeNotFound>());
      expect(result.isFound, isFalse);
      expect(result.isNotFound, isTrue);
      expect(result.normalizedBarcode, '9999999999999');
      expect(result.productOrNull, isNull);
      expect(result.packageOrNull, isNull);
    });

    test('handles empty and blank barcodes safely', () async {
      final emptyResult = await barcodeService.lookup('');
      expect(emptyResult, isA<BarcodeNotFound>());
      expect(emptyResult.normalizedBarcode, isEmpty);

      final spaceResult = await barcodeService.lookup('   \t\n  ');
      expect(spaceResult, isA<BarcodeNotFound>());
      expect(spaceResult.normalizedBarcode, isEmpty);
    });
  });
}
