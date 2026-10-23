import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/role.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../data/catalog_providers.dart';
import '../domain/models/csv_import_models.dart';

class ProductCsvImportScreen extends ConsumerStatefulWidget {
  const ProductCsvImportScreen({super.key});

  @override
  ConsumerState<ProductCsvImportScreen> createState() => _ProductCsvImportScreenState();
}

class _ProductCsvImportScreenState extends ConsumerState<ProductCsvImportScreen> {
  String? _fileName;
  String? _rawCsvContent;
  CsvParseResult? _parseResult;
  DuplicateBarcodePolicy _duplicatePolicy = DuplicateBarcodePolicy.update;

  bool _isParsing = false;
  bool _isImporting = false;
  double _importProgress = 0.0;
  String _currentProcessingName = '';
  CsvImportResult? _importResult;
  String? _errorMessage;

  /// Downloads/shares the sample CSV template.
  Future<void> _downloadTemplate() async {
    final parser = ref.read(csvParserServiceProvider);
    final templateContent = parser.generateTemplateCsv();
    final bytes = Uint8List.fromList(utf8.encode(templateContent));

    final xFile = XFile.fromData(
      bytes,
      mimeType: 'text/csv',
      name: 'yomia_products_template.csv',
    );

    await SharePlus.instance.share(
      ShareParams(files: [xFile], text: 'نموذج استيراد المنتجات - تطبيق يومية'),
    );
  }

  /// Downloads/shares the error report CSV.
  Future<void> _downloadErrorReport() async {
    if (_importResult == null || _importResult!.errorCsvString.isEmpty) return;

    final bytes = Uint8List.fromList(utf8.encode(_importResult!.errorCsvString));
    final xFile = XFile.fromData(
      bytes,
      mimeType: 'text/csv',
      name: 'import_errors.csv',
    );

    await SharePlus.instance.share(
      ShareParams(files: [xFile], text: 'تقرير أخطاء استيراد المنتجات - يومية'),
    );
  }

  /// Picks a CSV file using FilePicker.
  Future<void> _pickFile() async {
    setState(() {
      _errorMessage = null;
      _isParsing = true;
    });

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (files.isEmpty) {
        setState(() => _isParsing = false);
        return;
      }

      final file = files.first;
      final bytes = await file.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);

      final parser = ref.read(csvParserServiceProvider);
      final parseResult = parser.parseCsv(content);

      setState(() {
        _fileName = file.name;
        _rawCsvContent = content;
        _parseResult = parseResult;
        _importResult = null;
        _isParsing = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'حدث خطأ أثناء قراءة الملف: $e';
        _isParsing = false;
      });
    }
  }

  /// Updates column mapping when user changes a dropdown.
  void _onMappingChanged(int colIndex, CsvProductField? field) {
    if (_parseResult == null || _rawCsvContent == null) return;

    final updatedMapping = Map<int, CsvProductField>.from(_parseResult!.fieldMapping);
    if (field == null) {
      updatedMapping.remove(colIndex);
    } else {
      updatedMapping[colIndex] = field;
    }

    final parser = ref.read(csvParserServiceProvider);
    final reParsed = parser.parseCsv(
      _rawCsvContent!,
      customMapping: updatedMapping,
      explicitDelimiter: _parseResult!.delimiter,
    );

    setState(() {
      _parseResult = reParsed;
    });
  }

  /// Starts the transactional import into database.
  Future<void> _startImport() async {
    if (_parseResult == null || !_parseResult!.hasRequiredMappings) return;

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      setState(() => _errorMessage = 'يجب تسجيل الدخول كمدير أو مالك لإجراء الاستيراد');
      return;
    }

    setState(() {
      _isImporting = true;
      _importProgress = 0.0;
      _errorMessage = null;
    });

    try {
      final importService = ref.read(csvImportServiceProvider);
      final result = await importService.importProducts(
        rows: _parseResult!.rows,
        duplicatePolicy: _duplicatePolicy,
        userRole: UserRole.fromValue(currentUser.role),
        authorId: currentUser.id,
        originalHeaders: _parseResult!.headers,
        onProgress: (progress) {
          if (mounted) {
            setState(() {
              _importProgress = progress.percentage;
              _currentProcessingName = progress.currentProductName;
            });
          }
        },
      );

      // Invalidate products provider so list immediately updates
      ref.invalidate(productsStreamProvider);

      setState(() {
        _importResult = result;
        _isImporting = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'حدث خطأ أثناء الاستيراد: ${e.toString()}';
        _isImporting = false;
      });
    }
  }

  void _resetAll() {
    setState(() {
      _fileName = null;
      _rawCsvContent = null;
      _parseResult = null;
      _importResult = null;
      _isImporting = false;
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppScaffold(
      title: 'استيراد المنتجات من CSV',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Error banner if any
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: BrandColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(color: BrandColors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: BrandColors.error, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: BrandColors.error, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Step 1: Initial State (Pick file & Download template)
            if (_parseResult == null && _importResult == null) ...[
              _buildIntroCard(theme),
              const SizedBox(height: 20),
              if (_isParsing) ...[
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
              ] else ...[
                AppButton(
                  text: 'اختيار ملف CSV من الجهاز',
                  onPressed: _pickFile,
                ),
              ],
            ],

            // Step 2: Mapping & Preview (File selected)
            if (_parseResult != null && _importResult == null) ...[
              _buildFileSummaryCard(theme),
              const SizedBox(height: 16),
              _buildMappingCard(theme),
              const SizedBox(height: 16),
              _buildDuplicatePolicyCard(theme),
              const SizedBox(height: 16),
              _buildPreviewTableCard(theme),
              const SizedBox(height: 24),
              if (_isImporting) ...[
                _buildImportProgressCard(theme),
              ] else ...[
                AppButton(
                  text: 'بدء الاستيراد الآن (${_parseResult!.validRowsCount} منتج)',
                  onPressed: _parseResult!.hasRequiredMappings ? _startImport : null,
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _resetAll,
                  child: const Text('اختيار ملف آخر'),
                ),
              ],
            ],

            // Step 3: Result Summary (Import completed)
            if (_importResult != null) ...[
              _buildResultCard(theme),
              const SizedBox(height: 20),
              AppButton(
                text: 'الذهاب لقائمة المنتجات',
                onPressed: () => context.go('/products'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _resetAll,
                child: const Text('استيراد ملف آخر'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildIntroCard(ThemeData theme) {
    return Card(
      elevation: 0,
      color: BrandColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: BrandColors.brandGreen.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.table_view, color: BrandColors.brandGreen, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إضافة كميات كبيرة بملف إكسل / CSV',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'يمكنك إدخال أسماء الأصناف، الباركود، والأسعار دفعة واحدة بدون إنترنت.',
                        style: theme.textTheme.bodyMedium?.copyWith(color: BrandColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 28),
            OutlinedButton.icon(
              icon: const Icon(Icons.download, size: 20),
              label: const Text('تحميل نموذج إكسل / CSV التجريبي'),
              onPressed: _downloadTemplate,
              style: OutlinedButton.styleFrom(
                foregroundColor: BrandColors.brandGreen,
                side: const BorderSide(color: BrandColors.brandGreen),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileSummaryCard(ThemeData theme) {
    return Card(
      elevation: 0,
      color: BrandColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.insert_drive_file, color: BrandColors.brandGreen, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _fileName ?? 'ملف CSV',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'الفاصل المكتشف: "${_parseResult!.delimiter}" · ${_parseResult!.totalRows} سطر تم رصده',
                    style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: BrandColors.onSurfaceVariant),
              tooltip: 'إلغاء الملف',
              onPressed: _resetAll,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMappingCard(ThemeData theme) {
    return Card(
      elevation: 0,
      color: BrandColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.compare_arrows, color: BrandColors.brandGreen, size: 22),
                const SizedBox(width: 8),
                Text(
                  'مطابقة الأعمدة (Column Mapping)',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'تعرف النظام تلقائياً على الأعمدة. يمكنك تغيير أي حقل إذا لزم الأمر.',
              style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _parseResult!.headers.length,
              separatorBuilder: (_, _) => const Divider(height: 8),
              itemBuilder: (context, colIndex) {
                final header = _parseResult!.headers[colIndex];
                final currentField = _parseResult!.fieldMapping[colIndex];

                return Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        header.isEmpty ? 'عمود ${colIndex + 1}' : header,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.arrow_forward, size: 16, color: BrandColors.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 6,
                      child: DropdownButtonFormField<CsvProductField?>(
                        initialValue: currentField,
                        isDense: true,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('(تجاهل هذا العمود)', style: TextStyle(color: Colors.grey)),
                          ),
                          ...CsvProductField.values.map(
                            (f) => DropdownMenuItem(
                              value: f,
                              child: Text(f.arabicLabel),
                            ),
                          ),
                        ],
                        onChanged: (val) => _onMappingChanged(colIndex, val),
                      ),
                    ),
                  ],
                );
              },
            ),
            if (!_parseResult!.hasRequiredMappings) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: BrandColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'تنبيه: يجب تحديد عمود "اسم الصنف" وعمود "سعر البيع" على الأقل للتمكن من الاستيراد.',
                  style: TextStyle(color: BrandColors.error, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRadioTile(DuplicateBarcodePolicy policy, String label) {
    return RadioListTile<DuplicateBarcodePolicy>(
      title: Text(label),
      value: policy,
      contentPadding: EdgeInsets.zero,
      activeColor: BrandColors.brandGreen,
    );
  }

  Widget _buildDuplicatePolicyCard(ThemeData theme) {    return Card(
      elevation: 0,
      color: BrandColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'التعامل مع المنتجات الموجودة مسبقاً بنفس الباركود',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            RadioGroup<DuplicateBarcodePolicy>(
              groupValue: _duplicatePolicy,
              onChanged: (val) {
                if (val != null) setState(() => _duplicatePolicy = val);
              },
              child: Column(
                children: [
                  _buildRadioTile(
                    DuplicateBarcodePolicy.update,
                    'تحديث بيانات وأسعار المنتجات الحالية وإضافة رصيدها',
                  ),
                  _buildRadioTile(
                    DuplicateBarcodePolicy.skip,
                    'تخطي المنتجات الموجودة والاحتفاظ ببياناتها كما هي',
                  ),
                  _buildRadioTile(
                    DuplicateBarcodePolicy.reject,
                    'اعتبار التكرار خطأ وعدم إدخال الصنف',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewTableCard(ThemeData theme) {
    final res = _parseResult!;
    final previewRows = res.rows.take(5).toList();

    return Card(
      elevation: 0,
      color: BrandColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'معاينة البيانات وفحص الأخطاء',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  'عرض أول ${previewRows.length} من أصل ${res.totalRows}',
                  style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Badges row
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildStatChip('إجمالي السطور', '${res.totalRows}', Colors.grey.shade700),
                _buildStatChip('سليمة وجاهزة', '${res.validRowsCount}', BrandColors.brandGreen),
                if (res.errorRowsCount > 0)
                  _buildStatChip('بها أخطاء', '${res.errorRowsCount}', BrandColors.error),
                if (res.duplicatesInFileCount > 0)
                  _buildStatChip('باركود مكرر بالملف', '${res.duplicatesInFileCount}', Colors.amber.shade800),
              ],
            ),
            const SizedBox(height: 14),

            // Table
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(BrandColors.card),
                columns: const [
                  DataColumn(label: Text('#')),
                  DataColumn(label: Text('الحالة')),
                  DataColumn(label: Text('اسم الصنف')),
                  DataColumn(label: Text('الباركود')),
                  DataColumn(label: Text('سعر البيع')),
                  DataColumn(label: Text('سعر الشراء')),
                  DataColumn(label: Text('الكمية')),
                ],
                rows: previewRows.map((row) {
                  final data = row.productData;
                  final isValid = row.isValid;

                  return DataRow(
                    cells: [
                      DataCell(Text('${row.rowIndex}')),
                      DataCell(
                        isValid
                            ? const Text('سليم', style: TextStyle(color: BrandColors.brandGreen, fontWeight: FontWeight.bold))
                            : Text(
                                row.errors.first,
                                style: const TextStyle(color: BrandColors.error, fontSize: 11),
                              ),
                      ),
                      DataCell(Text(data?.name ?? (row.rawCells.isNotEmpty ? row.rawCells[0] : '-'))),
                      DataCell(Text(data?.barcode ?? '-')),
                      DataCell(Text(data?.sellPriceFormatted ?? '-')),
                      DataCell(Text(data?.costPriceFormatted ?? '-')),
                      DataCell(Text(data?.qtyFormatted ?? '-')),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportProgressCard(ThemeData theme) {
    return Card(
      elevation: 0,
      color: BrandColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _importProgress),
            const SizedBox(height: 10),
            Text(
              'جارٍ استيراد المنتجات... (${(_importProgress * 100).toInt()}%)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (_currentProcessingName.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                _currentProcessingName,
                style: const TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(ThemeData theme) {
    final res = _importResult!;
    final isSuccess = res.failedCount == 0;

    return Card(
      elevation: 0,
      color: BrandColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              isSuccess ? Icons.check_circle : Icons.warning_amber_rounded,
              color: isSuccess ? BrandColors.brandGreen : Colors.amber.shade800,
              size: 56,
            ),
            const SizedBox(height: 12),
            Text(
              isSuccess ? 'تم استيراد المنتجات بنجاح!' : 'اكتملت العملية مع وجود بعض الأخطاء',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'استغرقت العملية ${(res.elapsedDuration.inMilliseconds / 1000.0).toStringAsFixed(1)} ثانية',
              textAlign: TextAlign.center,
              style: const TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 13),
            ),
            const Divider(height: 28),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                _buildStatBadge('منتجات جديدة', '${res.importedCount}', BrandColors.brandGreen),
                _buildStatBadge('تم تحديثها', '${res.updatedCount}', Colors.blue.shade700),
                _buildStatBadge('تم تخطيها', '${res.skippedCount}', Colors.grey.shade700),
                if (res.failedCount > 0)
                  _buildStatBadge('سطور معيبة', '${res.failedCount}', BrandColors.error),
              ],
            ),
            if (res.hasErrors) ...[
              const SizedBox(height: 20),
              OutlinedButton.icon(
                icon: const Icon(Icons.file_download, color: BrandColors.error),
                label: const Text('تنزيل ملف الأخطاء (CSV) لمراجعته'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: BrandColors.error,
                  side: const BorderSide(color: BrandColors.error),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _downloadErrorReport,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }

  Widget _buildStatBadge(String label, String count, Color color) {
    return Container(
      width: 130,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            count,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
