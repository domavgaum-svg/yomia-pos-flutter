import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/domain/models/csv_import_models.dart';
import 'package:kashir_pos/features/catalog/domain/services/csv_import_service.dart';
import 'package:kashir_pos/features/catalog/domain/services/csv_parser_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late AuditService auditService;
  late CsvParserService parserService;
  late CsvImportService importService;
  late int testUserId;
  final testClock = FakeClock(DateTime(2026, 10, 23, 12, 0, 0));

  setUp(() async {
    db = TestDb.create();
    auditService = AuditService(db: db);
    parserService = const CsvParserService();
    importService = CsvImportService(
      db: db,
      auditService: auditService,
      clock: testClock,
      parserService: parserService,
    );

    // Seed user for foreign key constraints
    testUserId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-test-csv',
            name: 'Test Owner',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 100000,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('CsvParserService Tests', () {
    test('auto-detects Arabic headers and maps them correctly', () {
      final headers = [
        'اسم الصنف',
        'الباركود',
        'سعر البيع',
        'سعر الشراء',
        'الكمية',
        'الوحدة',
        'القسم',
        'الحد الأدنى',
        'ملاحظات',
      ];
      final mapping = parserService.autoDetectMapping(headers);

      expect(mapping[0], CsvProductField.name);
      expect(mapping[1], CsvProductField.barcode);
      expect(mapping[2], CsvProductField.sellPrice);
      expect(mapping[3], CsvProductField.costPrice);
      expect(mapping[4], CsvProductField.quantity);
      expect(mapping[5], CsvProductField.unit);
      expect(mapping[6], CsvProductField.category);
      expect(mapping[7], CsvProductField.minStock);
      expect(mapping[8], CsvProductField.notes);
    });

    test('auto-detects English headers and maps them correctly', () {
      final headers = [
        'name',
        'barcode',
        'price',
        'cost',
        'qty',
        'unit',
        'category',
        'min_stock',
        'description',
      ];
      final mapping = parserService.autoDetectMapping(headers);

      expect(mapping[0], CsvProductField.name);
      expect(mapping[1], CsvProductField.barcode);
      expect(mapping[2], CsvProductField.sellPrice);
      expect(mapping[3], CsvProductField.costPrice);
      expect(mapping[4], CsvProductField.quantity);
      expect(mapping[5], CsvProductField.unit);
      expect(mapping[6], CsvProductField.category);
      expect(mapping[7], CsvProductField.minStock);
      expect(mapping[8], CsvProductField.notes);
    });

    test('strips UTF-8 BOM and parses semicolon-delimited CSV', () {
      const csvWithBom =
          '${CsvParserService.utf8Bom}الاسم;سعر البيع;الكمية\r\nجبنة بيضاء;35.50;10\r\nحلاوة طحينية;25.00;5';
      final result = parserService.parseCsv(csvWithBom);

      expect(result.delimiter, ';');
      expect(result.totalRows, 2);
      expect(result.validRowsCount, 2);
      expect(result.rows[0].productData!.name, 'جبنة بيضاء');
      expect(result.rows[0].productData!.sellPricePiasters, 3550);
      expect(result.rows[0].productData!.qtyMilli, 10000);
      expect(result.rows[1].productData!.name, 'حلاوة طحينية');
      expect(result.rows[1].productData!.sellPricePiasters, 2500);
      expect(result.rows[1].productData!.qtyMilli, 5000);
    });

    test('handles quoted strings with commas and line breaks', () {
      const csv = '''الاسم,سعر البيع,ملاحظات
"شاي العروسة, عبوة خاصة",15.00,"عرض خاص
2 عبوة معاً"''';
      final result = parserService.parseCsv(csv);

      expect(result.totalRows, 1);
      expect(result.validRowsCount, 1);
      final product = result.rows.first.productData!;
      expect(product.name, 'شاي العروسة, عبوة خاصة');
      expect(product.sellPricePiasters, 1500);
      expect(product.notes, contains('عرض خاص\n2 عبوة معاً'));
    });

    test('flags invalid rows: missing name, invalid price, negative values', () {
      const csv = '''الاسم,سعر البيع,سعر الشراء,الكمية
,10.00,8.00,5
منتج بسعر خطأ,abc,5.00,10
منتج بسعر سالب,-15.00,10.00,2''';
      final result = parserService.parseCsv(csv);

      expect(result.totalRows, 3);
      expect(result.validRowsCount, 0);
      expect(result.rows[0].errors, contains('اسم الصنف مطلوب'));
      expect(result.rows[1].errors.first, contains('سعر البيع غير صحيح'));
      expect(result.rows[2].errors.first, contains('سعر البيع غير صحيح'));
    });

    test('detects duplicate barcodes inside the same CSV file', () {
      const csv = '''الاسم,الباركود,سعر البيع
منتج 1,6221001001001,10.00
منتج 2,6221001001002,12.00
منتج 3 مكرر,6221001001001,15.00''';
      final result = parserService.parseCsv(csv);

      expect(result.totalRows, 3);
      expect(result.rows[0].isDuplicateInFile, isTrue);
      expect(result.rows[1].isDuplicateInFile, isFalse);
      expect(result.rows[2].isDuplicateInFile, isTrue);
      expect(result.rows[0].isValid, isFalse);
      expect(result.rows[2].isValid, isFalse);
    });

    test('generates downloadable template and error CSV with BOM', () {
      final template = parserService.generateTemplateCsv();
      expect(template.startsWith(CsvParserService.utf8Bom), isTrue);
      expect(template, contains('الاسم,الباركود,سعر البيع'));
      expect(template, contains('شيبسي جبنة 50جم'));

      final failedRow = ParsedCsvRow(
        rowIndex: 1,
        rawCells: ['منتج معيب', '', '0.00'],
        errors: ['سعر البيع غير صحيح'],
      );
      final errorCsv = parserService.generateErrorCsv(['الاسم', 'الباركود', 'سعر البيع'], [failedRow]);
      expect(errorCsv.startsWith(CsvParserService.utf8Bom), isTrue);
      expect(errorCsv, contains('سبب الخطأ / Error Reason'));
      expect(errorCsv, contains('سعر البيع غير صحيح'));
    });
  });

  group('CsvImportService DB & Transaction Tests', () {
    test('Cashier is denied import permission', () async {
      const csv = 'الاسم,سعر البيع\nمنتج تجربة,10.00';
      final parseResult = parserService.parseCsv(csv);

      expect(
        () => importService.importProducts(
          rows: parseResult.rows,
          duplicatePolicy: DuplicateBarcodePolicy.skip,
          userRole: UserRole.cashier,
          authorId: testUserId,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('Manager successfully imports new products with auto internal barcode & opening stock', () async {
      const csv = '''الاسم,الباركود,سعر البيع,سعر الشراء,الكمية,الوحدة,القسم,الحد الأدنى
مكرونة الملكة 400جم,6221005001001,12.50,9.00,50,كيس,بقوليات ومكرونة,10
أرز أبيض بلدي,,25.00,20.00,100,كجم,بقوليات ومكرونة,20''';

      final parseResult = parserService.parseCsv(csv);
      final result = await importService.importProducts(
        rows: parseResult.rows,
        duplicatePolicy: DuplicateBarcodePolicy.skip,
        userRole: UserRole.manager,
        authorId: testUserId,
        originalHeaders: parseResult.headers,
      );

      expect(result.totalRows, 2);
      expect(result.importedCount, 2);
      expect(result.failedCount, 0);

      // Verify product 1
      final p1 = await (db.select(db.products)..where((p) => p.name.equals('مكرونة الملكة 400جم'))).getSingle();
      expect(p1.sellPrice, 1250);
      expect(p1.costPrice, 900);
      expect(p1.minStockMilli, 10000);

      final b1 = await (db.select(db.productBarcodes)..where((b) => b.productId.equals(p1.id))).getSingle();
      expect(b1.barcode, '6221005001001');
      expect(b1.isInternal, isFalse);

      final m1 = await (db.select(db.stockMovements)..where((m) => m.productId.equals(p1.id))).getSingle();
      expect(m1.qtyMilli, 50000);
      expect(m1.type, 'opening');

      // Verify product 2 (auto-generated internal barcode)
      final p2 = await (db.select(db.products)..where((p) => p.name.equals('أرز أبيض بلدي'))).getSingle();
      expect(p2.sellPrice, 2500);
      expect(p2.costPrice, 2000);

      final b2 = await (db.select(db.productBarcodes)..where((b) => b.productId.equals(p2.id))).getSingle();
      expect(b2.isInternal, isTrue);
      expect(b2.barcode.startsWith('2'), isTrue);

      final m2 = await (db.select(db.stockMovements)..where((m) => m.productId.equals(p2.id))).getSingle();
      expect(m2.qtyMilli, 100000);
      expect(m2.type, 'opening');

      // Verify category was created on the fly
      final cat = await (db.select(db.categories)..where((c) => c.name.equals('بقوليات ومكرونة'))).getSingle();
      expect(p1.categoryId, cat.id);
      expect(p2.categoryId, cat.id);
    });

    test('Duplicate policy SKIP leaves existing product untouched', () async {
      // Seed existing product
      const csv1 = 'الاسم,الباركود,سعر البيع,سعر الشراء,الكمية\nلبن المراعي 1لتر,6221009990001,30.00,25.00,20';
      final parse1 = parserService.parseCsv(csv1);
      await importService.importProducts(
        rows: parse1.rows,
        duplicatePolicy: DuplicateBarcodePolicy.skip,
        userRole: UserRole.owner,
        authorId: testUserId,
      );

      // Attempt to re-import with different prices and policy skip
      const csv2 = 'الاسم,الباركود,سعر البيع,سعر الشراء,الكمية\nلبن المراعي 1لتر,6221009990001,40.00,32.00,50';
      final parse2 = parserService.parseCsv(csv2);
      final result2 = await importService.importProducts(
        rows: parse2.rows,
        duplicatePolicy: DuplicateBarcodePolicy.skip,
        userRole: UserRole.owner,
        authorId: testUserId,
      );

      expect(result2.totalRows, 1);
      expect(result2.importedCount, 0);
      expect(result2.skippedCount, 1);

      final p = await (db.select(db.products)..where((p) => p.name.equals('لبن المراعي 1لتر'))).getSingle();
      expect(p.sellPrice, 3000); // Unchanged 30.00 EGP
    });

    test('Duplicate policy UPDATE updates existing product prices and records adjustment movement', () async {
      // Seed existing product
      const csv1 = 'الاسم,الباركود,سعر البيع,سعر الشراء,الكمية\nشاي لبتون 100 فتلة,6221008880001,45.00,38.00,10';
      final parse1 = parserService.parseCsv(csv1);
      await importService.importProducts(
        rows: parse1.rows,
        duplicatePolicy: DuplicateBarcodePolicy.skip,
        userRole: UserRole.owner,
        authorId: testUserId,
      );

      // Re-import with UPDATE policy and new quantity
      const csv2 = 'الاسم,الباركود,سعر البيع,سعر الشراء,الكمية\nشاي لبتون 100 فتلة,6221008880001,52.00,42.00,15';
      final parse2 = parserService.parseCsv(csv2);
      final result2 = await importService.importProducts(
        rows: parse2.rows,
        duplicatePolicy: DuplicateBarcodePolicy.update,
        userRole: UserRole.owner,
        authorId: testUserId,
      );

      expect(result2.totalRows, 1);
      expect(result2.updatedCount, 1);
      expect(result2.importedCount, 0);

      final p = await (db.select(db.products)..where((p) => p.name.equals('شاي لبتون 100 فتلة'))).getSingle();
      expect(p.sellPrice, 5200); // Updated to 52.00 EGP
      expect(p.costPrice, 4200); // Updated to 42.00 EGP

      // Check stock movements: 1 opening + 1 manual_adjustment
      final movements = await (db.select(db.stockMovements)..where((m) => m.productId.equals(p.id))).get();
      expect(movements.length, 2);
      expect(movements[0].type, 'opening');
      expect(movements[0].qtyMilli, 10000);
      expect(movements[1].type, 'manual_adjustment');
      expect(movements[1].qtyMilli, 15000);
    });

    test('Duplicate policy REJECT records failure in result and error CSV', () async {
      // Seed existing product
      const csv1 = 'الاسم,الباركود,سعر البيع\nصابون سائل,6221007770001,20.00';
      final parse1 = parserService.parseCsv(csv1);
      await importService.importProducts(
        rows: parse1.rows,
        duplicatePolicy: DuplicateBarcodePolicy.skip,
        userRole: UserRole.owner,
        authorId: testUserId,
      );

      // Re-import with REJECT policy
      const csv2 = 'الاسم,الباركود,سعر البيع\nصابون سائل,6221007770001,25.00';
      final parse2 = parserService.parseCsv(csv2);
      final result2 = await importService.importProducts(
        rows: parse2.rows,
        duplicatePolicy: DuplicateBarcodePolicy.reject,
        userRole: UserRole.owner,
        authorId: testUserId,
        originalHeaders: parse2.headers,
      );

      expect(result2.totalRows, 1);
      expect(result2.failedCount, 1);
      expect(result2.errorCsvString, contains('الصنف موجود مسبقاً'));
    });

    test('Audit log is written after CSV import', () async {
      const csv = 'الاسم,سعر البيع\nمنتج تجربة تدقيق,10.00';
      final parse = parserService.parseCsv(csv);
      await importService.importProducts(
        rows: parse.rows,
        duplicatePolicy: DuplicateBarcodePolicy.skip,
        userRole: UserRole.owner,
        authorId: testUserId,
      );

      final logs = await (db.select(db.auditLogs)..where((l) => l.action.equals('product.import_csv'))).get();
      expect(logs.length, 1);
      expect(logs.first.userId, testUserId);
      expect(logs.first.details, contains('"imported":1'));
    });

    test('Performance test: 5,000 rows parsed and imported < 10 seconds', () async {
      final buffer = StringBuffer('الاسم,الباركود,سعر البيع,سعر الشراء,الكمية\n');
      for (var i = 1; i <= 5000; i++) {
        buffer.writeln('صنف رقم $i,6221000${i.toString().padLeft(6, '0')},${(i % 100 + 10)}.50,${(i % 50 + 5)}.00,10');
      }

      final parseSw = Stopwatch()..start();
      final parseResult = parserService.parseCsv(buffer.toString());
      parseSw.stop();
      expect(parseResult.totalRows, 5000);
      expect(parseResult.validRowsCount, 5000);
      // Parsing 5k rows should take < 3 seconds
      expect(parseSw.elapsedMilliseconds, lessThan(3000));

      final importSw = Stopwatch()..start();
      final importResult = await importService.importProducts(
        rows: parseResult.rows,
        duplicatePolicy: DuplicateBarcodePolicy.skip,
        userRole: UserRole.owner,
        authorId: testUserId,
      );
      importSw.stop();

      expect(importResult.importedCount, 5000);
      expect(importResult.failedCount, 0);
      // Importing 5k rows into SQLite must be < 10 seconds (acceptance criterion)
      expect(importSw.elapsedMilliseconds, lessThan(10000));
    });
  });
}
