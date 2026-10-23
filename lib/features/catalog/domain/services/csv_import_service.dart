import 'package:drift/drift.dart';

import '../../../../core/audit/audit_actions.dart';
import '../../../../core/audit/audit_service.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../models/csv_import_models.dart';
import 'barcode_normalizer.dart';
import 'csv_parser_service.dart';
import 'internal_barcode_generator.dart';
import 'name_search_generator.dart';

class CsvImportService {
  CsvImportService({
    required this.db,
    required this.auditService,
    this.permissionService = const PermissionService(),
    this.clock = const SystemClock(),
    this.parserService = const CsvParserService(),
  });

  final AppDatabase db;
  final AuditService auditService;
  final PermissionService permissionService;
  final Clock clock;
  final CsvParserService parserService;

  AppDatabase get _db => db;
  AuditService get _auditService => auditService;
  PermissionService get _permService => permissionService;
  Clock get _clock => clock;

  /// Inspects rows and identifies which ones already exist in DB by barcode or name.
  Future<List<ParsedCsvRow>> checkDuplicatesInDb(List<ParsedCsvRow> rows) async {
    final barcodeRows = await _db.select(_db.productBarcodes).get();
    final barcodeToProductId = <String, int>{};
    for (final b in barcodeRows) {
      final clean = BarcodeNormalizer.normalize(b.barcode);
      if (clean.isNotEmpty) {
        barcodeToProductId[clean] = b.productId;
      }
    }

    final allProducts = await _db.select(_db.products).get();
    final nameToProductId = <String, int>{};
    for (final p in allProducts) {
      nameToProductId[p.name.trim().toLowerCase()] = p.id;
    }

    return rows.map((row) {
      if (!row.isValid || row.productData == null) return row;

      int? existingId;
      final code = row.productData!.barcode;
      if (code != null && code.isNotEmpty) {
        final clean = BarcodeNormalizer.normalize(code);
        existingId = barcodeToProductId[clean];
      }

      if (existingId == null) {
        final nameKey = row.productData!.name.trim().toLowerCase();
        existingId = nameToProductId[nameKey];
      }

      if (existingId != null) {
        return row.copyWith(existingProductId: existingId);
      }
      return row;
    }).toList();
  }

  /// Imports parsed CSV rows into the database inside a single atomic transaction.
  Future<CsvImportResult> importProducts({
    required List<ParsedCsvRow> rows,
    required DuplicateBarcodePolicy duplicatePolicy,
    required UserRole userRole,
    required int authorId,
    List<String> originalHeaders = const [],
    void Function(CsvImportProgress progress)? onProgress,
  }) async {
    // 1. Permission check (manager+ required)
    _permService.requirePermission(
      role: userRole,
      permission: Permission.manageCatalog,
    );

    final stopwatch = Stopwatch()..start();
    final now = _clock.now();

    var importedCount = 0;
    var updatedCount = 0;
    var skippedCount = 0;
    final failedRows = <ParsedCsvRow>[];

    // Pre-cache active categories
    final categories = await _db.select(_db.categories).get();
    final categoryMap = <String, int>{};
    for (final c in categories) {
      categoryMap[c.name.trim().toLowerCase()] = c.id;
    }

    // Pre-cache active units
    final units = await _db.select(_db.units).get();
    final unitMap = <String, int>{};
    for (final u in units) {
      unitMap[u.name.trim().toLowerCase()] = u.id;
    }

    // Fallback default unit (unitId 1 is piece / قطعة)
    final defaultUnitId = units.isNotEmpty ? units.first.id : 1;

    // Check duplicates against DB if not already populated
    final enrichedRows = await checkDuplicatesInDb(rows);

    await _db.transaction(() async {
      final barcodeGenerator = const InternalBarcodeGenerator();

      for (var i = 0; i < enrichedRows.length; i++) {
        final row = enrichedRows[i];

        if (onProgress != null && (i % 25 == 0 || i == enrichedRows.length - 1)) {
          onProgress(
            CsvImportProgress(
              processedRows: i + 1,
              totalRows: enrichedRows.length,
              currentProductName: row.productData?.name ?? '...',
            ),
          );
        }

        // Handle invalid rows
        if (!row.isValid || row.productData == null) {
          failedRows.add(row);
          continue;
        }

        final data = row.productData!;

        // Handle duplicate rows
        if (row.isDuplicateInDb) {
          final existingId = row.existingProductId!;

          if (duplicatePolicy == DuplicateBarcodePolicy.skip) {
            skippedCount++;
            continue;
          } else if (duplicatePolicy == DuplicateBarcodePolicy.reject) {
            failedRows.add(
              row.copyWith(
                errors: [...row.errors, 'الصنف موجود مسبقاً في قاعدة البيانات (تم الرفض بموجب السياسة المحددة)'],
              ),
            );
            continue;
          } else if (duplicatePolicy == DuplicateBarcodePolicy.update) {
            // Update existing product
            await (_db.update(_db.products)..where((p) => p.id.equals(existingId))).write(
              ProductsCompanion(
                sellPrice: Value(data.sellPricePiasters),
                costPrice: data.costPricePiasters > 0 ? Value(data.costPricePiasters) : const Value.absent(),
                wholesalePrice: data.wholesalePricePiasters != null
                    ? Value(data.wholesalePricePiasters)
                    : const Value.absent(),
                minStockMilli: data.minStockMilli > 0 ? Value(data.minStockMilli) : const Value.absent(),
                notes: data.notes != null ? Value(data.notes) : const Value.absent(),
                updatedAt: Value(now),
              ),
            );

            // If quantity is provided, add stock movement
            if (data.qtyMilli > 0) {
              final movementUuid = UuidGenerator.generate();
              await _db.into(_db.stockMovements).insert(
                    StockMovementsCompanion.insert(
                      uuid: movementUuid,
                      productId: existingId,
                      qtyMilli: data.qtyMilli,
                      type: 'manual_adjustment',
                      refType: const Value('csv_import'),
                      unitCost: Value(data.costPricePiasters),
                      note: const Value('تحديث رصيد من استيراد CSV'),
                      userId: authorId,
                      createdAt: now,
                    ),
                  );
            }

            updatedCount++;
            continue;
          }
        }

        // New product insertion:
        // 1. Resolve Category
        int? categoryId;
        if (data.categoryName != null && data.categoryName!.trim().isNotEmpty) {
          final catName = data.categoryName!.trim();
          final catKey = catName.toLowerCase();
          if (categoryMap.containsKey(catKey)) {
            categoryId = categoryMap[catKey];
          } else {
            // Create category on the fly
            final newCatId = await _db.into(_db.categories).insert(
                  CategoriesCompanion.insert(
                    uuid: UuidGenerator.generate(),
                    name: catName,
                    createdAt: now,
                    updatedAt: now,
                  ),
                );
            categoryMap[catKey] = newCatId;
            categoryId = newCatId;
          }
        }

        // 2. Resolve Unit
        var unitId = defaultUnitId;
        if (data.unitName != null && data.unitName!.trim().isNotEmpty) {
          final unitKey = data.unitName!.trim().toLowerCase();
          if (unitMap.containsKey(unitKey)) {
            unitId = unitMap[unitKey]!;
          }
        }

        // 3. Resolve Barcode
        String primaryBarcode;
        var isGeneratedInternal = false;
        if (data.barcode != null && data.barcode!.trim().isNotEmpty) {
          primaryBarcode = BarcodeNormalizer.normalize(data.barcode!);
        } else {
          primaryBarcode = barcodeGenerator.generate();
          isGeneratedInternal = true;
        }

        // 4. Insert Product
        final newProductId = await _db.into(_db.products).insert(
              ProductsCompanion.insert(
                uuid: UuidGenerator.generate(),
                name: data.name.trim(),
                nameSearch: NameSearchGenerator.generate(data.name),
                categoryId: Value(categoryId),
                unitId: unitId,
                costPrice: Value(data.costPricePiasters),
                sellPrice: data.sellPricePiasters,
                wholesalePrice: Value(data.wholesalePricePiasters),
                minStockMilli: Value(data.minStockMilli),
                trackStock: const Value(true),
                notes: Value(data.notes?.trim()),
                isActive: const Value(true),
                createdAt: now,
                updatedAt: now,
              ),
            );

        // 5. Insert Barcode
        await _db.into(_db.productBarcodes).insert(
              ProductBarcodesCompanion.insert(
                productId: newProductId,
                barcode: primaryBarcode,
                isPrimary: const Value(true),
                isInternal: Value(isGeneratedInternal),
                createdAt: now,
              ),
            );

        // 6. Record Opening Stock Movement if qty > 0
        if (data.qtyMilli > 0) {
          final movementUuid = UuidGenerator.generate();
          await _db.into(_db.stockMovements).insert(
                StockMovementsCompanion.insert(
                  uuid: movementUuid,
                  productId: newProductId,
                  qtyMilli: data.qtyMilli,
                  type: 'opening',
                  refType: const Value('csv_import'),
                  unitCost: Value(data.costPricePiasters),
                  note: const Value('رصيد افتتاحي من استيراد CSV'),
                  userId: authorId,
                  createdAt: now,
                ),
              );
        }

        importedCount++;
      }

      // Log Audit Entry
      await _auditService.log(
        action: AuditActions.productImportCsv,
        entity: 'products',
        userId: authorId,
        details: {
          'total_rows': enrichedRows.length,
          'imported': importedCount,
          'updated': updatedCount,
          'skipped': skippedCount,
          'failed': failedRows.length,
          'policy': duplicatePolicy.name,
        },
      );
    });

    stopwatch.stop();

    final errorCsvString = failedRows.isNotEmpty
        ? parserService.generateErrorCsv(originalHeaders, failedRows)
        : '';

    return CsvImportResult(
      totalRows: enrichedRows.length,
      importedCount: importedCount,
      updatedCount: updatedCount,
      skippedCount: skippedCount,
      failedCount: failedRows.length,
      elapsedDuration: stopwatch.elapsed,
      failedRows: failedRows,
      errorCsvString: errorCsvString,
    );
  }
}
