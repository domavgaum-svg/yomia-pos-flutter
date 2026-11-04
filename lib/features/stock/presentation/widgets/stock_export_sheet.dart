import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/utils/providers.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart' show ReceiptBusinessInfo;
import '../../data/stock_providers.dart';
import '../../domain/models/stock_models.dart';
import '../../domain/services/stock_export_builder.dart';

class StockExportSheet extends ConsumerStatefulWidget {
  const StockExportSheet({
    required this.filterParams,
    required this.canViewValuation,
    super.key,
  });

  final StockFilterParams filterParams;
  final bool canViewValuation;

  static Future<void> show(
    BuildContext context, {
    required StockFilterParams filterParams,
    required bool canViewValuation,
  }) {
    return showAppSheet<void>(
      context: context,
      builder: (context) => StockExportSheet(
        filterParams: filterParams,
        canViewValuation: canViewValuation,
      ),
    );
  }

  @override
  ConsumerState<StockExportSheet> createState() => _StockExportSheetState();
}

class _StockExportSheetState extends ConsumerState<StockExportSheet> {
  bool _includeValuation = true;
  bool _isExporting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _includeValuation = widget.canViewValuation;
  }

  ReceiptBusinessInfo _getBusinessInfo() {
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final name = settingsRepo.getString(SettingsKeys.businessName);
    return ReceiptBusinessInfo(
      name: name.isNotEmpty ? name : 'يومية / Yomia',
      phone: settingsRepo.getString(SettingsKeys.businessPhone),
      address: settingsRepo.getString(SettingsKeys.businessAddress),
    );
  }

  String _getFilterDescription() {
    final parts = <String>[];
    if (widget.filterParams.filter != StockOverviewFilter.all) {
      parts.add(widget.filterParams.filter.label);
    }
    if (widget.filterParams.searchQuery != null &&
        widget.filterParams.searchQuery!.isNotEmpty) {
      parts.add('بحث: "${widget.filterParams.searchQuery}"');
    }
    return parts.isEmpty ? 'جميع الأصناف' : parts.join(' | ');
  }

  Future<void> _handlePrintPdf(List<StockItemDetail> items) async {
    setState(() {
      _isExporting = true;
      _errorMessage = null;
    });

    try {
      final builder = await StockExportBuilder.create();
      final businessInfo = _getBusinessInfo();
      final clock = ref.read(clockProvider);

      final pdfBytes = await builder.buildPdf(
        items: items,
        businessInfo: businessInfo,
        date: clock.now(),
        filterDescription: _getFilterDescription(),
        includeValuation: _includeValuation && widget.canViewValuation,
      );

      await Printing.layoutPdf(
        onLayout: (_) => pdfBytes,
        name: 'كشف_المخزون_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      setState(() => _errorMessage = 'تعذر تجهيز ملف PDF للطباعة: $e');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _handleSharePdf(List<StockItemDetail> items) async {
    setState(() {
      _isExporting = true;
      _errorMessage = null;
    });

    try {
      final builder = await StockExportBuilder.create();
      final businessInfo = _getBusinessInfo();
      final clock = ref.read(clockProvider);

      final pdfBytes = await builder.buildPdf(
        items: items,
        businessInfo: businessInfo,
        date: clock.now(),
        filterDescription: _getFilterDescription(),
        includeValuation: _includeValuation && widget.canViewValuation,
      );

      final filename = 'كشف_المخزون_${DateTime.now().millisecondsSinceEpoch}.pdf';
      await Printing.sharePdf(bytes: pdfBytes, filename: filename);
    } catch (e) {
      setState(() => _errorMessage = 'تعذر مشاركة ملف PDF: $e');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _handleShareCsv(List<StockItemDetail> items) async {
    setState(() {
      _isExporting = true;
      _errorMessage = null;
    });

    try {
      final builder = await StockExportBuilder.create();
      final csvString = builder.buildCsv(
        items: items,
        includeValuation: _includeValuation && widget.canViewValuation,
      );

      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/stock_export_${DateTime.now().millisecondsSinceEpoch}.csv');
      await file.writeAsString(csvString);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          text: 'كشف أرصدة المخزون - ${_getBusinessInfo().name}',
        ),
      );
    } catch (e) {
      setState(() => _errorMessage = 'تعذر مشاركة ملف CSV: $e');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(stockItemsStreamProvider(widget.filterParams));

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: BrandColors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: BrandColors.primaryContainer.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.print_outlined, color: BrandColors.primary),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تصدير وطباعة كشف المخزن',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'اختر الصيغة المناسبة لحفظ أو مشاركة أرصدة وتقييم المخزون',
                        style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),

            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BrandColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                ),
                child: Text(_errorMessage!, style: const TextStyle(color: BrandColors.error, fontSize: 13)),
              ),

            itemsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.all(16),
                child: Center(child: Text('خطأ في استرجاع أصناف المخزن: $err')),
              ),
              data: (items) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Report summary info box
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: BrandColors.paper,
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        border: Border.all(color: BrandColors.outlineVariant),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.inventory_2_outlined, size: 18, color: BrandColors.primary),
                              const SizedBox(width: 8),
                              Text(
                                'الأصناف المتضمنة: ${items.length} صنف',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                          Text(
                            _getFilterDescription(),
                            style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Valuation toggle if permitted
                    if (widget.canViewValuation) ...[
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('تضمين أسعار التكلفة والقيمة المالية', style: TextStyle(fontSize: 13)),
                          subtitle: const Text(
                            'عرض سعر الشراء وإجمالي القيمة بالجنيه لكل صنف في التقرير',
                            style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                          ),
                          value: _includeValuation,
                          activeThumbColor: BrandColors.primary,
                          onChanged: (val) => setState(() => _includeValuation = val),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Action buttons
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            text: 'معاينة وطباعة A4',
                            icon: Icons.print,
                            isLoading: _isExporting,
                            onPressed: (items.isEmpty || _isExporting)
                                ? null
                                : () => _handlePrintPdf(items),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.share, size: 18),
                            label: const Text('مشاركة PDF'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(BrandRadii.button),
                              ),
                            ),
                            onPressed: (items.isEmpty || _isExporting)
                                ? null
                                : () => _handleSharePdf(items),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.table_chart_outlined, size: 18),
                      label: const Text('تصدير كملف إكسل (CSV)'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.button),
                        ),
                      ),
                      onPressed: (items.isEmpty || _isExporting)
                          ? null
                          : () => _handleShareCsv(items),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
