import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../reports/domain/services/report_pdf_builder.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart';
import '../../../suppliers/data/supplier_providers.dart';
import '../../../suppliers/presentation/widgets/supplier_form_sheet.dart';
import '../../data/stock_receipt_providers.dart';
import '../../domain/models/stock_receipt_models.dart';
import '../../domain/services/stock_receipt_pdf_builder.dart';
import 'widgets/receipt_item_input_sheet.dart';

class GoodsReceiptScreen extends ConsumerStatefulWidget {
  const GoodsReceiptScreen({
    this.initialSupplierId,
    super.key,
  });

  final int? initialSupplierId;

  @override
  ConsumerState<GoodsReceiptScreen> createState() => _GoodsReceiptScreenState();
}

class _GoodsReceiptScreenState extends ConsumerState<GoodsReceiptScreen> {
  int? _selectedSupplierId;
  final List<StockReceiptItemInput> _items = [];
  final _notesController = TextEditingController();
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedSupplierId = widget.initialSupplierId;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Money get _totalCost => _items.fold<Money>(
        const Money.zero(),
        (sum, item) => sum + item.lineTotal,
      );

  void _addItem(StockReceiptItemInput item) {
    setState(() {
      // If same product and same package already in list, increase quantity
      final existingIndex = _items.indexWhere(
        (i) => i.productId == item.productId && i.packageId == item.packageId,
      );

      if (existingIndex >= 0) {
        final existing = _items[existingIndex];
        _items[existingIndex] = existing.copyWith(
          qty: existing.qty + item.qty,
          unitCost: item.unitCost, // Update to latest entered cost
        );
      } else {
        _items.add(item);
      }
    });
  }

  void _adjustQty(int index, int deltaMilli) {
    setState(() {
      final current = _items[index];
      final newMilli = current.qty.milli + deltaMilli;
      if (newMilli <= 0) {
        _items.removeAt(index);
      } else {
        _items[index] = current.copyWith(qty: Qty(newMilli));
      }
    });
  }

  void _removeItem(int index) {
    setState(() => _items.removeAt(index));
  }

  Future<void> _handleSave() async {
    setState(() => _errorMessage = null);

    if (_items.isEmpty) {
      setState(() => _errorMessage = 'يجب إضافة أصناف أولاً لحفظ إذن الاستلام');
      return;
    }

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    setState(() => _isSaving = true);

    try {
      final input = StockReceiptInput(
        supplierId: _selectedSupplierId,
        note: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
        items: _items,
      );

      final service = ref.read(stockReceiptServiceProvider);
      final receiptWithDetails = await service.createReceipt(input, operator: currentUser);

      if (mounted) {
        _showSuccessDialog(receiptWithDetails);
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'حدث خطأ غير متوقع: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showSuccessDialog(StockReceiptWithDetails data) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: BrandColors.primary, size: 28),
            SizedBox(width: 8),
            Text('تم حفظ إذن الاستلام بنجاح', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('رقم الإذن: ${data.receipt.number}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 4),
            Text('المورد: ${data.supplier?.name ?? 'بدون مورد'}', style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 4),
            Text('إجمالي التكلفة: ${data.totalCost.formatPounds()} ج.م', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: BrandColors.primary)),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.print_outlined),
            label: const Text('طباعة A4'),
            onPressed: () async {
              final pdfBuilder = await StockReceiptPdfBuilder.create();
              final settings = ref.read(settingsRepositoryProvider);
              final businessInfo = ReceiptBusinessInfo(
                name: settings.getString(SettingsKeys.businessName, defaultValue: 'يومية'),
                phone: settings.getString(SettingsKeys.businessPhone),
                address: settings.getString(SettingsKeys.businessAddress),
              );
              final bytes = await pdfBuilder.build(
                data: data,
                businessInfo: businessInfo,
                layout: ReportPdfLayout.a4,
              );
              await Printing.layoutPdf(onLayout: (_) => bytes);
            },
          ),
          FilledButton(
            child: const Text('تم'),
            onPressed: () {
              Navigator.of(ctx).pop();
              // Reset form or navigate to detail
              setState(() {
                _items.clear();
                _notesController.clear();
                _selectedSupplierId = null;
              });
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final suppliersAsync = ref.watch(activeSuppliersStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.goodsReceiptTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_outlined),
            tooltip: 'سجل أذونات الاستلام',
            onPressed: () => context.push('/stock/receipts'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Supplier & Header card
          Container(
            padding: const EdgeInsets.all(14),
            color: BrandColors.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.business, size: 20, color: BrandColors.primary),
                    const SizedBox(width: 8),
                    const Text('المورد:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: suppliersAsync.when(
                        data: (suppliers) {
                          return DropdownButtonFormField<int?>(
                            initialValue: _selectedSupplierId,
                            isDense: true,
                            isExpanded: true,
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                            ),
                            hint: const Text('استلام مباشر (بدون مورد)'),
                            items: [
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Text('استلام مباشر (بدون مورد)'),
                              ),
                              ...suppliers.map(
                                (s) => DropdownMenuItem<int?>(
                                  value: s.id,
                                  child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                              ),
                            ],
                            onChanged: (val) => setState(() => _selectedSupplierId = val),
                          );
                        },
                        loading: () => const LinearProgressIndicator(),
                        error: (_, _) => const Text('خطأ في تحميل الموردين'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      icon: const Icon(Icons.person_add, size: 18),
                      tooltip: 'إضافة مورد جديد',
                      onPressed: () async {
                        final created = await SupplierFormSheet.show(context);
                        if (created != null) {
                          setState(() => _selectedSupplierId = created.id);
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Notes Field
                TextField(
                  controller: _notesController,
                  decoration: InputDecoration(
                    hintText: 'ملاحظات الإذن (رقم الفاتورة الورقية، اسم السائق، مستودع)...',
                    hintStyle: const TextStyle(fontSize: 12),
                    prefixIcon: const Icon(Icons.notes, size: 18),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                  ),
                ),
              ],
            ),
          ),

          if (_errorMessage != null)
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: BrandColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(BrandRadii.input),
                border: Border.all(color: BrandColors.error.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: BrandColors.error, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_errorMessage!, style: const TextStyle(color: BrandColors.error, fontSize: 13)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _errorMessage = null),
                  ),
                ],
              ),
            ),

          // Items List
          Expanded(
            child: _items.isEmpty
                ? EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'لم يتم إضافة أصناف للإذن بعد',
                    description: 'اضغط على زر "إضافة صنف" بالأسفل لاختيار صنف وتحديد الكمية وتكلفة الشراء',
                    actionLabel: l10n.addReceiptItem,
                    onActionPressed: () async {
                      final item = await ReceiptItemInputSheet.show(context);
                      if (item != null) _addItem(item);
                    },
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = _items[index];

                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.card),
                          side: const BorderSide(color: BrandColors.outlineVariant),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 12,
                                    backgroundColor: BrandColors.primary.withValues(alpha: 0.1),
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: BrandColors.primary),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'صنف رقم #${item.productId}',
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: BrandColors.error, size: 20),
                                    onPressed: () => _removeItem(index),
                                  ),
                                ],
                              ),
                              const Divider(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  // Quantity stepper
                                  Container(
                                    decoration: BoxDecoration(
                                      color: BrandColors.paper,
                                      borderRadius: BorderRadius.circular(BrandRadii.input),
                                      border: Border.all(color: BrandColors.outlineVariant),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.remove, size: 16),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                          onPressed: () => _adjustQty(index, -1000),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 8),
                                          child: Text(
                                            item.qty.format(),
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.add, size: 16),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                          onPressed: () => _adjustQty(index, 1000),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Cost & Total
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'سعر الوحدة: ${item.unitCost.formatPounds()} ج.م',
                                        style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                                      ),
                                      MoneyText.fromMoney(item.lineTotal, fontSize: 14),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Bottom Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: BrandColors.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  offset: const Offset(0, -2),
                  blurRadius: 8,
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('إضافة صنف'),
                        onPressed: () async {
                          final item = await ReceiptItemInputSheet.show(context);
                          if (item != null) _addItem(item);
                        },
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('إجمالي التكلفة', style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant)),
                          MoneyText.fromMoney(
                            _totalCost,
                            fontSize: 18,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: BrandColors.primary),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    text: _isSaving ? 'جاري الحفظ...' : l10n.saveGoodsReceipt,
                    icon: Icons.check,
                    isLoading: _isSaving,
                    onPressed: (_items.isEmpty || _isSaving) ? null : _handleSave,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
