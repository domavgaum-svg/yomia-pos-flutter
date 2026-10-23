import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';

/// Available product fields that can be mapped from CSV columns.
enum CsvProductField {
  name('name', 'الاسم / الصنف', isRequired: true),
  barcode('barcode', 'الباركود', isRequired: false),
  sellPrice('sellPrice', 'سعر البيع', isRequired: true),
  costPrice('costPrice', 'سعر الشراء / التكلفة', isRequired: false),
  wholesalePrice('wholesalePrice', 'سعر الجملة', isRequired: false),
  quantity('quantity', 'الكمية / رصيد افتتاحي', isRequired: false),
  unit('unit', 'الوحدة', isRequired: false),
  category('category', 'القسم / التصنيف', isRequired: false),
  minStock('minStock', 'الحد الأدنى للمخزون', isRequired: false),
  notes('notes', 'ملاحظات', isRequired: false);

  const CsvProductField(this.key, this.arabicLabel, {required this.isRequired});

  final String key;
  final String arabicLabel;
  final bool isRequired;
}

/// Policy for handling rows where barcode or name matches an existing product.
enum DuplicateBarcodePolicy {
  /// Skip the row and leave the existing product untouched.
  skip('تخطي المنتجات المكررة والاحتفاظ بالبيانات الحالية'),

  /// Update the existing product's prices, notes, and add opening/adjustment quantity.
  update('تحديث بيانات وأسعار المنتجات الموجودة'),

  /// Treat duplicate as an error and reject it.
  reject('اعتبار التكرار خطأ وعدم إدخاله');

  const DuplicateBarcodePolicy(this.arabicLabel);
  final String arabicLabel;
}

/// Represents a parsed product from a single CSV row before DB persistence.
class ParsedProductData {
  const ParsedProductData({
    required this.name,
    this.barcode,
    required this.sellPricePiasters,
    this.costPricePiasters = 0,
    this.wholesalePricePiasters,
    this.qtyMilli = 0,
    this.unitName,
    this.categoryName,
    this.minStockMilli = 0,
    this.notes,
  });

  final String name;
  final String? barcode;
  final int sellPricePiasters;
  final int costPricePiasters;
  final int? wholesalePricePiasters;
  final int qtyMilli;
  final String? unitName;
  final String? categoryName;
  final int minStockMilli;
  final String? notes;

  String get sellPriceFormatted => Money(sellPricePiasters).format();
  String get costPriceFormatted => Money(costPricePiasters).format();
  String get qtyFormatted => Qty(qtyMilli).format();
}

/// Represents a parsed row with validation status and error messages.
class ParsedCsvRow {
  ParsedCsvRow({
    required this.rowIndex,
    required this.rawCells,
    this.productData,
    this.errors = const [],
    this.isDuplicateInFile = false,
    this.existingProductId,
  });

  final int rowIndex; // 1-based data row number (excluding header)
  final List<String> rawCells;
  final ParsedProductData? productData;
  final List<String> errors;
  final bool isDuplicateInFile;
  final int? existingProductId;

  bool get isValid => errors.isEmpty && productData != null;
  bool get isDuplicateInDb => existingProductId != null;

  ParsedCsvRow copyWith({
    int? rowIndex,
    List<String>? rawCells,
    ParsedProductData? productData,
    List<String>? errors,
    bool? isDuplicateInFile,
    int? existingProductId,
  }) {
    return ParsedCsvRow(
      rowIndex: rowIndex ?? this.rowIndex,
      rawCells: rawCells ?? this.rawCells,
      productData: productData ?? this.productData,
      errors: errors ?? this.errors,
      isDuplicateInFile: isDuplicateInFile ?? this.isDuplicateInFile,
      existingProductId: existingProductId ?? this.existingProductId,
    );
  }
}

/// Result of parsing the entire CSV file before committing to DB.
class CsvParseResult {
  const CsvParseResult({
    required this.headers,
    required this.fieldMapping,
    required this.delimiter,
    required this.rows,
  });

  final List<String> headers;
  final Map<int, CsvProductField> fieldMapping;
  final String delimiter;
  final List<ParsedCsvRow> rows;

  int get totalRows => rows.length;
  int get validRowsCount => rows.where((r) => r.isValid).length;
  int get errorRowsCount => rows.where((r) => !r.isValid).length;
  int get duplicatesInFileCount => rows.where((r) => r.isDuplicateInFile).length;
  int get duplicatesInDbCount => rows.where((r) => r.isDuplicateInDb).length;

  bool get hasRequiredMappings {
    final mappedFields = fieldMapping.values.toSet();
    return mappedFields.contains(CsvProductField.name) &&
        mappedFields.contains(CsvProductField.sellPrice);
  }
}

/// Progress callback data during batch import.
class CsvImportProgress {
  const CsvImportProgress({
    required this.processedRows,
    required this.totalRows,
    required this.currentProductName,
  });

  final int processedRows;
  final int totalRows;
  final String currentProductName;

  double get percentage => totalRows > 0 ? (processedRows / totalRows).clamp(0.0, 1.0) : 0.0;
}

/// Result returned after importing CSV rows into the database.
class CsvImportResult {
  const CsvImportResult({
    required this.totalRows,
    required this.importedCount,
    required this.updatedCount,
    required this.skippedCount,
    required this.failedCount,
    required this.elapsedDuration,
    required this.failedRows,
    required this.errorCsvString,
  });

  final int totalRows;
  final int importedCount;
  final int updatedCount;
  final int skippedCount;
  final int failedCount;
  final Duration elapsedDuration;
  final List<ParsedCsvRow> failedRows;
  final String errorCsvString;

  bool get hasErrors => failedCount > 0;
}
