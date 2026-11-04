import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;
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
import '../../../reports/domain/services/report_pdf_builder.dart';
import '../../../sales/domain/services/receipt_pdf_builder.dart';
import '../../data/stock_receipt_providers.dart';
import '../../domain/models/stock_receipt_models.dart';
import '../../domain/services/stock_receipt_pdf_builder.dart';

class ReceiptDetailScreen extends ConsumerStatefulWidget {
  const ReceiptDetailScreen({
    required this.receiptId,
    super.key,
  });

  final int receiptId;

  @override
  ConsumerState<ReceiptDetailScreen> createState() => _ReceiptDetailScreenState();
}

class _ReceiptDetailScreenState extends ConsumerState<ReceiptDetailScreen> {
  bool _isPrinting = false;

  Future<void> _handlePrintOrShare(StockReceiptWithDetails data, {required bool isShare}) async {
    setState(() => _isPrinting = true);
    try {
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

      if (isShare) {
        await Printing.sharePdf(bytes: bytes, filename: 'receipt_${data.receipt.number}.pdf');
      } else {
        await Printing.layoutPdf(onLayout: (_) => bytes);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ في إعداد التقرير: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  void _showPurchaseReturnDialog(StockReceiptWithDetails data) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _PurchaseReturnDialog(data: data),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(receiptDetailFutureProvider(widget.receiptId));
    final dateFormat = intl.DateFormat('yyyy/MM/dd hh:mm a');

    return Scaffold(
      appBar: AppBar(
        title: Text('إذن استلام #${widget.receiptId}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'مشاركة A4',
            onPressed: detailAsync.value == null || _isPrinting
                ? null
                : () => _handlePrintOrShare(detailAsync.value!, isShare: true),
          ),
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: 'طباعة A4',
            onPressed: detailAsync.value == null || _isPrinting
                ? null
                : () => _handlePrintOrShare(detailAsync.value!, isShare: false),
          ),
        ],
      ),
      body: detailAsync.when(
        data: (data) {
          if (data == null) {
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'إذن الاستلام غير موجود',
              description: 'لم يتم العثور على الإذن المطلوب في قاعدة البيانات',
            );
          }

          final r = data.receipt;

          return Column(
            children: [
              // Header Card
              Container(
                padding: const EdgeInsets.all(16),
                color: BrandColors.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(r.number, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: BrandColors.primary)),
                        MoneyText.fromMoney(
                          data.totalCost,
                          fontSize: 18,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('المورد: ${data.supplier?.name ?? 'بدون مورد'}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        Text('المستلم: ${data.user.name}', style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('التاريخ: ${dateFormat.format(r.createdAt)}', style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant)),
                    if (r.note != null && r.note!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('ملاحظات: ${r.note!}', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),

              // Items table
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('الأصناف المستلمة (${data.items.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    TextButton.icon(
                      icon: const Icon(Icons.assignment_return_outlined, size: 16, color: BrandColors.warning),
                      label: const Text('إرجاع للمورد', style: TextStyle(fontSize: 12, color: BrandColors.warning)),
                      onPressed: () => _showPurchaseReturnDialog(data),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: data.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = data.items[index];

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        side: const BorderSide(color: BrandColors.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: BrandColors.paper,
                              child: Text('${index + 1}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.product.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${item.qty.format()} ${item.displayUnitName} × ${item.unitCost.formatPounds()} ج.م',
                                    style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            MoneyText.fromMoney(item.lineTotal, fontSize: 13),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Bottom Actions
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: BrandColors.surface,
                  border: Border(top: BorderSide(color: BrandColors.outlineVariant)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('مشاركة A4'),
                          onPressed: () => _handlePrintOrShare(data, isShare: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppButton(
                          text: 'طباعة A4',
                          icon: Icons.print_outlined,
                          onPressed: () => _handlePrintOrShare(data, isShare: false),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    );
  }
}

class _PurchaseReturnDialog extends ConsumerStatefulWidget {
  const _PurchaseReturnDialog({required this.data});

  final StockReceiptWithDetails data;

  @override
  ConsumerState<_PurchaseReturnDialog> createState() => _PurchaseReturnDialogState();
}

class _PurchaseReturnDialogState extends ConsumerState<_PurchaseReturnDialog> {
  late StockReceiptItemWithDetails _selectedItem;
  final _qtyController = TextEditingController(text: '1');
  final _reasonController = TextEditingController();
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedItem = widget.data.items.first;
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final qty = Qty.tryFromInput(_qtyController.text);
    if (qty == null || qty.milli <= 0) {
      setState(() => _errorMessage = 'يرجى إدخال كمية صحيحة للمرتجع');
      return;
    }

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final service = ref.read(stockReceiptServiceProvider);
      // In base units
      final returnBaseQty = _selectedItem.package != null
          ? Qty(Money.roundDiv(qty.milli * _selectedItem.package!.factorMilli, 1000))
          : qty;

      await service.createPurchaseReturn(
        receiptId: widget.data.receipt.id,
        productId: _selectedItem.product.id,
        returnBaseQty: returnBaseQty,
        unitCost: _selectedItem.unitCost,
        reason: _reasonController.text.trim().isNotEmpty ? _reasonController.text.trim() : null,
        operator: currentUser,
      );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل المرتجع للمورد وخصم الكمية من المخزن بنجاح')),
        );
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'حدث خطأ: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تسجيل مرتجع للمورد', style: TextStyle(fontSize: 16)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              Text(_errorMessage!, style: const TextStyle(color: BrandColors.error, fontSize: 12)),
              const SizedBox(height: 8),
            ],
            const Text('اختر الصنف المراد إرجاعه:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            DropdownButtonFormField<StockReceiptItemWithDetails>(
              initialValue: _selectedItem,
              isDense: true,
              items: widget.data.items
                  .map((item) => DropdownMenuItem(
                        value: item,
                        child: Text(item.product.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedItem = val);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _qtyController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'الكمية المرتجعة (${_selectedItem.displayUnitName})',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonController,
              decoration: const InputDecoration(
                labelText: 'سبب الإرجاع (تالف، خطأ بالطلب...)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _isProcessing ? null : _handleSubmit,
          child: Text(_isProcessing ? 'جاري التسجيل...' : 'تأكيد الإرجاع'),
        ),
      ],
    );
  }
}
