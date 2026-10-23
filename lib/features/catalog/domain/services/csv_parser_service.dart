import 'package:csv/csv.dart';

import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../models/csv_import_models.dart';

class CsvParserService {
  const CsvParserService();

  /// UTF-8 Byte Order Mark
  static const String utf8Bom = '\uFEFF';

  /// Auto-detects column mappings from header names.
  Map<int, CsvProductField> autoDetectMapping(List<String> headers) {
    final mapping = <int, CsvProductField>{};
    final usedFields = <CsvProductField>{};

    for (var i = 0; i < headers.length; i++) {
      final header = _cleanHeader(headers[i]);
      if (header.isEmpty) continue;

      final field = _matchField(header);
      if (field != null && !usedFields.contains(field)) {
        mapping[i] = field;
        usedFields.add(field);
      }
    }

    return mapping;
  }

  /// Parses CSV string into a validated [CsvParseResult].
  CsvParseResult parseCsv(
    String content, {
    Map<int, CsvProductField>? customMapping,
    String? explicitDelimiter,
  }) {
    var text = content;
    if (text.startsWith(utf8Bom)) {
      text = text.substring(1);
    }

    if (text.trim().isEmpty) {
      return const CsvParseResult(
        headers: [],
        fieldMapping: {},
        delimiter: ',',
        rows: [],
      );
    }

    final detectedDelimiter = explicitDelimiter ?? _detectDelimiter(text);

    final csvInstance = Csv(
      fieldDelimiter: detectedDelimiter,
      autoDetect: false,
      skipEmptyLines: true,
      dynamicTyping: false,
    );

    final rawTable = csvInstance.decode(text);
    if (rawTable.isEmpty) {
      return CsvParseResult(
        headers: [],
        fieldMapping: {},
        delimiter: detectedDelimiter,
        rows: [],
      );
    }

    final headerRow = rawTable.first.map((e) => e.toString().trim()).toList();
    final mapping = customMapping ?? autoDetectMapping(headerRow);

    final parsedRows = <ParsedCsvRow>[];
    final seenBarcodesInFile = <String>{};
    final duplicateBarcodesInFile = <String>{};

    // First pass to find duplicate barcodes within the CSV file itself
    final barcodeColIndex = mapping.entries
        .where((e) => e.value == CsvProductField.barcode)
        .map((e) => e.key)
        .firstOrNull;

    if (barcodeColIndex != null) {
      for (var i = 1; i < rawTable.length; i++) {
        final row = rawTable[i];
        if (barcodeColIndex < row.length) {
          final code = row[barcodeColIndex].toString().trim();
          if (code.isNotEmpty) {
            if (!seenBarcodesInFile.add(code)) {
              duplicateBarcodesInFile.add(code);
            }
          }
        }
      }
    }

    // Second pass to parse and validate each data row
    for (var i = 1; i < rawTable.length; i++) {
      final rawRow = rawTable[i];
      final stringCells = rawRow.map((c) => c.toString().trim()).toList();

      // Check if entire row is empty
      if (stringCells.every((c) => c.isEmpty)) continue;

      final errors = <String>[];

      String? name;
      String? barcode;
      Money? sellPrice;
      Money? costPrice;
      Money? wholesalePrice;
      Qty? qty;
      String? unitName;
      String? categoryName;
      Qty? minStock;
      String? notes;

      for (final entry in mapping.entries) {
        final colIndex = entry.key;
        final field = entry.value;

        if (colIndex >= stringCells.length) continue;
        final cellValue = stringCells[colIndex];

        switch (field) {
          case CsvProductField.name:
            if (cellValue.isEmpty) {
              errors.add('اسم الصنف مطلوب');
            } else {
              name = cellValue;
            }
            break;

          case CsvProductField.barcode:
            if (cellValue.isNotEmpty) {
              barcode = cellValue;
            }
            break;

          case CsvProductField.sellPrice:
            if (cellValue.isEmpty) {
              errors.add('سعر البيع مطلوب');
            } else {
              sellPrice = Money.tryFromInput(cellValue);
              if (sellPrice == null || sellPrice.piasters <= 0) {
                errors.add('سعر البيع غير صحيح: "$cellValue" (يجب أن يكون أكبر من صفر)');
              }
            }
            break;

          case CsvProductField.costPrice:
            if (cellValue.isNotEmpty) {
              costPrice = Money.tryFromInput(cellValue);
              if (costPrice == null || costPrice.piasters < 0) {
                errors.add('سعر التكلفة غير صحيح: "$cellValue"');
              }
            }
            break;

          case CsvProductField.wholesalePrice:
            if (cellValue.isNotEmpty) {
              wholesalePrice = Money.tryFromInput(cellValue);
              if (wholesalePrice == null || wholesalePrice.piasters <= 0) {
                errors.add('سعر الجملة غير صحيح: "$cellValue"');
              }
            }
            break;

          case CsvProductField.quantity:
            if (cellValue.isNotEmpty) {
              qty = Qty.tryFromInput(cellValue);
              if (qty == null || qty.milli < 0) {
                errors.add('الكمية غير صحيحة: "$cellValue"');
              }
            }
            break;

          case CsvProductField.unit:
            if (cellValue.isNotEmpty) {
              unitName = cellValue;
            }
            break;

          case CsvProductField.category:
            if (cellValue.isNotEmpty) {
              categoryName = cellValue;
            }
            break;

          case CsvProductField.minStock:
            if (cellValue.isNotEmpty) {
              minStock = Qty.tryFromInput(cellValue);
              if (minStock == null || minStock.milli < 0) {
                errors.add('الحد الأدنى غير صحيح: "$cellValue"');
              }
            }
            break;

          case CsvProductField.notes:
            if (cellValue.isNotEmpty) {
              notes = cellValue;
            }
            break;
        }
      }

      // Check mandatory name and sellPrice if not mapped or missing
      if (name == null && !errors.any((e) => e.contains('اسم الصنف'))) {
        errors.add('حقل اسم الصنف غير معين أو مفقود');
      }
      if (sellPrice == null && !errors.any((e) => e.contains('سعر البيع'))) {
        errors.add('حقل سعر البيع غير معين أو مفقود');
      }

      final isDupInFile = barcode != null && duplicateBarcodesInFile.contains(barcode);
      if (isDupInFile) {
        errors.add('الباركود "$barcode" مكرر داخل نفس الملف');
      }

      ParsedProductData? productData;
      if (name != null && sellPrice != null) {
        productData = ParsedProductData(
          name: name,
          barcode: barcode,
          sellPricePiasters: sellPrice.piasters,
          costPricePiasters: costPrice?.piasters ?? 0,
          wholesalePricePiasters: wholesalePrice?.piasters,
          qtyMilli: qty?.milli ?? 0,
          unitName: unitName,
          categoryName: categoryName,
          minStockMilli: minStock?.milli ?? 0,
          notes: notes,
        );
      }

      parsedRows.add(
        ParsedCsvRow(
          rowIndex: i,
          rawCells: stringCells,
          productData: productData,
          errors: errors,
          isDuplicateInFile: isDupInFile,
        ),
      );
    }

    return CsvParseResult(
      headers: headerRow,
      fieldMapping: mapping,
      delimiter: detectedDelimiter,
      rows: parsedRows,
    );
  }

  /// Generates a downloadable CSV template with standard Arabic headers and sample products.
  String generateTemplateCsv() {
    final rows = [
      [
        'الاسم',
        'الباركود',
        'سعر البيع',
        'سعر الشراء',
        'الكمية',
        'الوحدة',
        'القسم',
        'الحد الأدنى',
        'ملاحظات',
      ],
      [
        'شيبسي جبنة 50جم',
        '6221001001001',
        '10.00',
        '8.50',
        '48',
        'قطعة',
        'شيبس وسناكس',
        '12',
        'كرتونة 48 كيس',
      ],
      [
        'بيبسي كانز 330مل',
        '6221001001002',
        '15.00',
        '12.00',
        '24',
        'قطعة',
        'مشروبات',
        '10',
        '',
      ],
      [
        'سكر أبيض 1كجم',
        '',
        '30.00',
        '26.00',
        '50',
        'كجم',
        'بقالة',
        '15',
        'بدون باركود - يولد باركود داخلي تلقائياً',
      ],
    ];

    final csvInstance = Csv(
      fieldDelimiter: ',',
      lineDelimiter: '\r\n',
      addBom: true,
    );
    return csvInstance.encode(rows);
  }

  /// Generates an error CSV containing failed rows and their error reasons.
  String generateErrorCsv(List<String> originalHeaders, List<ParsedCsvRow> failedRows) {
    final headers = [...originalHeaders, 'سبب الخطأ / Error Reason'];
    final rows = <List<dynamic>>[headers];

    for (final row in failedRows) {
      final cells = List<dynamic>.from(row.rawCells);
      // Pad cells if fewer than original headers
      while (cells.length < originalHeaders.length) {
        cells.add('');
      }
      cells.add(row.errors.join(' | '));
      rows.add(cells);
    }

    final csvInstance = Csv(
      fieldDelimiter: ',',
      lineDelimiter: '\r\n',
      addBom: true,
    );
    return csvInstance.encode(rows);
  }

  /// Detects delimiter by counting candidates in the first line.
  String _detectDelimiter(String text) {
    final firstLine = text.split(RegExp(r'\r\n|\r|\n')).firstWhere(
          (line) => line.trim().isNotEmpty,
          orElse: () => '',
        );

    if (firstLine.isEmpty) return ',';

    var commas = 0;
    var semicolons = 0;
    var tabs = 0;

    var inQuote = false;
    for (var i = 0; i < firstLine.length; i++) {
      final char = firstLine[i];
      if (char == '"') {
        inQuote = !inQuote;
      } else if (!inQuote) {
        if (char == ',') commas++;
        if (char == ';') semicolons++;
        if (char == '\t') tabs++;
      }
    }

    if (semicolons > commas && semicolons >= tabs) return ';';
    if (tabs > commas && tabs > semicolons) return '\t';
    return ',';
  }

  /// Cleans and normalizes header for matching.
  String _cleanHeader(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '') // remove tashkeel
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[_\-\s]+'), ' ')
        .trim();
  }

  /// Matches cleaned header against known fields.
  CsvProductField? _matchField(String h) {
    final ns = h.replaceAll(' ', '');

    // Name
    if (h == 'الاسم' ||
        h == 'اسم' ||
        h == 'اسم الصنف' ||
        h == 'اسم المنتج' ||
        h == 'الصنف' ||
        h == 'المنتج' ||
        h == 'اسم صنف' ||
        ns == 'اسمالصنف' ||
        ns == 'اسمالمنتج' ||
        ns == 'اسمصنف' ||
        h == 'name' ||
        ns == 'productname' ||
        h == 'product' ||
        h == 'item' ||
        h == 'title') {
      return CsvProductField.name;
    }

    // Barcode
    if (h == 'الباركود' ||
        h == 'باركود' ||
        h == 'كود' ||
        h == 'كود الصنف' ||
        h == 'كود المنتج' ||
        h == 'كود الباركود' ||
        ns == 'كودالصنف' ||
        ns == 'كودالمنتج' ||
        ns == 'كودالباركود' ||
        h == 'barcode' ||
        h == 'code' ||
        h == 'upc' ||
        h == 'ean' ||
        h == 'sku') {
      return CsvProductField.barcode;
    }

    // Sell Price
    if (h == 'سعر البيع' ||
        h == 'البيع' ||
        h == 'سعر قطاعي' ||
        h == 'قطاعي' ||
        h == 'سعر بيع' ||
        h == 'سعر' ||
        h == 'السعر' ||
        ns == 'سعرالبيع' ||
        ns == 'سعرقطاعي' ||
        ns == 'سيعربيع' ||
        ns == 'sellprice' ||
        ns == 'saleprice' ||
        h == 'price' ||
        ns == 'retailprice') {
      return CsvProductField.sellPrice;
    }

    // Cost Price
    if (h == 'سعر الشراء' ||
        h == 'سعر التكلفه' ||
        h == 'التكلفه' ||
        h == 'تكلفه' ||
        h == 'شراء' ||
        h == 'سعر شراء' ||
        h == 'سعر تكلفه' ||
        h == 'سعر جمله الشراء' ||
        ns == 'سعرالشراء' ||
        ns == 'سعرالتكلفه' ||
        ns == 'سعرشراء' ||
        ns == 'سعرتكلفه' ||
        ns == 'costprice' ||
        h == 'cost' ||
        ns == 'buyprice' ||
        ns == 'purchaseprice') {
      return CsvProductField.costPrice;
    }

    // Wholesale Price
    if (h == 'سعر الجمله' ||
        h == 'الجمله' ||
        h == 'جمله' ||
        h == 'سعر جمله' ||
        ns == 'سعرالجمله' ||
        ns == 'سعرجمله' ||
        ns == 'wholesaleprice' ||
        h == 'wholesale') {
      return CsvProductField.wholesalePrice;
    }

    // Quantity / Opening stock
    if (h == 'الكميه' ||
        h == 'كميه' ||
        h == 'الرصيد' ||
        h == 'رصيد' ||
        h == 'رصيد افتتاحي' ||
        h == 'المخزون' ||
        h == 'مخزون' ||
        h == 'عدد' ||
        ns == 'رصيدافتتاحي' ||
        h == 'qty' ||
        h == 'quantity' ||
        h == 'stock' ||
        ns == 'initialstock' ||
        ns == 'openingstock') {
      return CsvProductField.quantity;
    }

    // Unit
    if (h == 'الوحده' ||
        h == 'وحده' ||
        h == 'وحده القياس' ||
        ns == 'وحدهالقياس' ||
        h == 'unit' ||
        ns == 'unitname' ||
        h == 'uom') {
      return CsvProductField.unit;
    }

    // Category
    if (h == 'القسم' ||
        h == 'قسم' ||
        h == 'التصنيف' ||
        h == 'تصنيف' ||
        h == 'المجموعه' ||
        h == 'مجموعه' ||
        h == 'category' ||
        ns == 'categoryname' ||
        h == 'dept' ||
        h == 'department') {
      return CsvProductField.category;
    }

    // Min Stock
    if (h == 'الحد الادني' ||
        h == 'حد الطلب' ||
        h == 'النواقص' ||
        h == 'حد النواقص' ||
        h == 'حد ادني' ||
        ns == 'الحدالادني' ||
        ns == 'حدالطلب' ||
        ns == 'حدالنواقص' ||
        ns == 'حدادني' ||
        ns == 'minstock' ||
        ns == 'reorderlevel' ||
        ns == 'minqty') {
      return CsvProductField.minStock;
    }

    // Notes
    if (h == 'ملاحظات' ||
        h == 'ملاحظه' ||
        h == 'الوصف' ||
        h == 'وصف' ||
        h == 'notes' ||
        h == 'note' ||
        h == 'description') {
      return CsvProductField.notes;
    }

    return null;
  }
}
