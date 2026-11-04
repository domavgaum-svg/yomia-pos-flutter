import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/feedback/scan_feedback.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../catalog/data/catalog_providers.dart';
import '../../../catalog/domain/models/product_models.dart';
import '../../../catalog/presentation/widgets/barcode_scanner_widget.dart';
import '../../data/stock_count_providers.dart';
import '../../data/stock_providers.dart';
import '../../domain/models/stock_count_models.dart';

class StockCountingScreen extends ConsumerStatefulWidget {
  const StockCountingScreen({
    required this.countId,
    super.key,
  });

  final int countId;

  @override
  ConsumerState<StockCountingScreen> createState() => _StockCountingScreenState();
}

class _StockCountingScreenState extends ConsumerState<StockCountingScreen> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  bool? _blindModeOverride;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _scanBarcodeWithCamera() async {
    final scanned = await BarcodeScannerWidget.showScanner(
      context,
      title: 'مسح باركود للجرد',
    );
    if (scanned != null && scanned.trim().isNotEmpty) {
      _onBarcodeSubmitted(scanned.trim());
    }
  }

  void _onBarcodeSubmitted(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return;

    final catalogRepo = ref.read(productRepositoryProvider);
    final product = await catalogRepo.getProductByBarcode(trimmed);

    if (product != null) {
      unawaited(ref.read(scanFeedbackProvider).playSuccess());
      final service = ref.read(stockCountServiceProvider);
      await service.incrementItemCount(
        countId: widget.countId,
        productId: product.id,
      );
      _searchController.clear();
      _searchFocusNode.requestFocus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تمت إضافة: ${product.name} (+1)'),
            duration: const Duration(seconds: 1),
            backgroundColor: BrandColors.brandGreen,
          ),
        );
      }
    } else {
      unawaited(ref.read(scanFeedbackProvider).playError());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('الباركود غير مسجل: $trimmed'),
            backgroundColor: BrandColors.brandAmber,
          ),
        );
      }
    }
  }

  void _showEditQuantityDialog(StockCountItemDetail item) {
    final controller = TextEditingController(text: item.countedQty.format());

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تعديل كمية: ${item.productName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الوحدة: ${item.unitName}', style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant)),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'الكمية المحصاة الفعلية',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            child: const Text('إلغاء'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          FilledButton(
            child: const Text('حفظ'),
            onPressed: () async {
              final parsed = Qty.tryFromInput(controller.text.trim());
              if (parsed != null && parsed.milli >= 0) {
                Navigator.of(ctx).pop();
                await ref.read(stockCountServiceProvider).recordItemCount(
                      countId: widget.countId,
                      productId: item.productId,
                      countedQtyMilli: parsed.milli,
                    );
              }
            },
          ),
        ],
      ),
    );
  }

  void _showAddProductPicker() {
    showAppSheet<void>(
      context: context,
      builder: (ctx) => _ProductSearchPicker(
        onProductSelected: (product) async {
          Navigator.of(ctx).pop();
          await ref.read(stockCountServiceProvider).incrementItemCount(
                countId: widget.countId,
                productId: product.id,
              );
        },
      ),
    );
  }

  void _showCancelDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء مسودة الجرد'),
        content: const Text(
          'هل أنت متأكد من رغبتك في إلغاء مسودة هذا الجرد بالكامل؟ لن يتم حفظ هذه المسودة أو تطبيق أي تعديلات على رصيد المخزن.',
        ),
        actions: [
          TextButton(
            child: const Text('تراجع'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BrandColors.error),
            child: const Text('تأكيد الإلغاء'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final user = ref.read(currentUserProvider);
              if (user == null) return;

              await ref.read(stockCountServiceProvider).cancelCount(
                    countId: widget.countId,
                    userId: user.id,
                    userRole: UserRole.fromValue(user.role),
                  );

              ref.invalidate(activeDraftStockCountProvider);
              ref.invalidate(pastStockCountsProvider);
              ref.invalidate(stockCountDetailProvider(widget.countId));
              ref.invalidate(stockCountItemsProvider(widget.countId));
              ref.invalidate(stockSummaryStreamProvider);
              ref.invalidate(productsStreamProvider);

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم إلغاء مسودة الجرد بنجاح')),
                );
                context.go('/stock/counts');
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final countAsync = ref.watch(stockCountDetailProvider(widget.countId));
    final itemsAsync = ref.watch(stockCountItemsProvider(widget.countId));
    final flags = ref.watch(currentFeatureFlagsProvider);
    final isBlindMode = _blindModeOverride ?? flags.blindStockCount;

    return countAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('خطأ: $e'))),
      data: (count) {
        if (count == null) {
          return const Scaffold(body: Center(child: Text('الجرد غير موجود')));
        }

        final isDraft = count.status == StockCountStatus.draft.value;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('جرد المخزن: #${count.number}', style: const TextStyle(fontSize: 16)),
                Text(
                  StockCountScope.fromValue(count.scope).label,
                  style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.qr_code_scanner),
                tooltip: 'مسح باركود بالـكاميرا',
                onPressed: isDraft ? _scanBarcodeWithCamera : null,
              ),
              IconButton(
                icon: Icon(
                  isBlindMode ? Icons.visibility_off : Icons.visibility,
                  color: isBlindMode ? BrandColors.brandAmber : BrandColors.brandGreen,
                ),
                tooltip: isBlindMode ? 'إظهار رصيد النظام (وضع غير أعمى)' : 'إخفاء رصيد النظام (وضع أعمى)',
                onPressed: () {
                  setState(() => _blindModeOverride = !isBlindMode);
                },
              ),
              IconButton(
                icon: const Icon(Icons.playlist_add_check),
                tooltip: 'مراجعة الجرد',
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  context.push('/stock/counts/${count.id}/review');
                },
              ),
              if (isDraft)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: BrandColors.error),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('إلغاء', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: _showCancelDialog,
                ),
            ],
          ),
          body: Column(
            children: [
              // Scanner / Search Input Bar
              if (isDraft)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: 'امسح الباركود أو اكتب للبحث...',
                            prefixIcon: IconButton(
                              icon: const Icon(Icons.qr_code_scanner, color: BrandColors.brandGreen),
                              tooltip: 'مسح باركود بالكاميرا',
                              onPressed: _scanBarcodeWithCamera,
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                          onSubmitted: _onBarcodeSubmitted,
                          onChanged: (val) => setState(() => _searchQuery = val.trim()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.search),
                        tooltip: 'اختيار من قائمة الأصناف',
                        onPressed: _showAddProductPicker,
                      ),
                    ],
                  ),
                ),

              // Items Count List
              Expanded(
                child: itemsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('خطأ: $e')),
                  data: (items) {
                    final filteredItems = _searchQuery.isEmpty
                        ? items
                        : items.where((i) {
                            return i.productName.contains(_searchQuery) ||
                                (i.barcode != null && i.barcode!.contains(_searchQuery));
                          }).toList();

                    if (filteredItems.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.qr_code_scanner, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              const Text(
                                'ابدأ بمسح باركود الصنف أو ابحث بالاسم',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'كل مسحة باركود متكررة تزيد الكمية بمقدار +1 وحدة تلقائياً',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: filteredItems.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = filteredItems[index];

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          title: Text(
                            item.productName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (item.barcode != null)
                                Text('باركود: ${item.barcode}', style: const TextStyle(fontSize: 11)),
                              if (!isBlindMode)
                                Row(
                                  children: [
                                    Text('رصيد النظام: ${item.systemQty.format()}', style: const TextStyle(fontSize: 12)),
                                    const SizedBox(width: 8),
                                    Text(
                                      'الفارق: ${item.isOverage ? '+' : ''}${item.diffQty.format()}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: item.isMatched
                                            ? BrandColors.brandGreen
                                            : (item.isShortage ? BrandColors.error : BrandColors.brandGreen),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          trailing: isDraft
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline, color: BrandColors.error),
                                      onPressed: () {
                                        if (item.countedQtyMilli >= 1000) {
                                          ref.read(stockCountServiceProvider).incrementItemCount(
                                                countId: widget.countId,
                                                productId: item.productId,
                                                incrementMilli: -1000,
                                              );
                                        }
                                      },
                                    ),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                                      onTap: () => _showEditQuantityDialog(item),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: BrandColors.paper,
                                          borderRadius: BorderRadius.circular(BrandRadii.pill),
                                          border: Border.all(color: BrandColors.outlineVariant),
                                        ),
                                        child: Text(
                                          '${item.countedQty.format()} ${item.unitName}',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline, color: BrandColors.brandGreen),
                                      onPressed: () {
                                        ref.read(stockCountServiceProvider).incrementItemCount(
                                              countId: widget.countId,
                                              productId: item.productId,
                                              incrementMilli: 1000,
                                            );
                                      },
                                    ),
                                  ],
                                )
                              : Text(
                                  '${item.countedQty.format()} ${item.unitName}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                        );
                      },
                    );
                  },
                ),
              ),

              // Bottom review bar
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: BrandColors.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      offset: const Offset(0, -2),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    itemsAsync.when(
                      data: (items) => Text(
                        'تم جرد: ${items.length} صنف',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      loading: () => const Text('جاري التحميل...'),
                      error: (_, _) => const SizedBox.shrink(),
                    ),
                    const Spacer(),
                    if (isDraft) ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: BrandColors.error,
                          side: const BorderSide(color: BrandColors.error),
                        ),
                        onPressed: _showCancelDialog,
                        child: const Text('إلغاء الجرد'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    FilledButton.icon(
                      icon: const Icon(Icons.check, size: 20),
                      label: const Text('مراجعة واعتماد الجرد'),
                      onPressed: () {
                        FocusScope.of(context).unfocus();
                        context.push('/stock/counts/${count.id}/review');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProductSearchPicker extends ConsumerStatefulWidget {
  const _ProductSearchPicker({required this.onProductSelected});

  final ValueChanged<ProductWithDetails> onProductSelected;

  @override
  ConsumerState<_ProductSearchPicker> createState() => _ProductSearchPickerState();
}

class _ProductSearchPickerState extends ConsumerState<_ProductSearchPicker> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _scanBarcodeWithCamera() async {
    final scanned = await BarcodeScannerWidget.showScanner(
      context,
      title: 'مسح باركود لاختيار الصنف',
    );
    if (scanned != null && scanned.trim().isNotEmpty) {
      final code = scanned.trim();
      final catalogRepo = ref.read(productRepositoryProvider);
      final product = await catalogRepo.getProductByBarcode(code);
      if (product != null && mounted) {
        widget.onProductSelected(product);
      } else if (mounted) {
        setState(() {
          _searchController.text = code;
          _query = code;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final searchAsync = ref.watch(searchProductsProvider(_query));

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'ابحث عن صنف بالاسم أو الباركود...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.qr_code_scanner, color: BrandColors.brandGreen),
                    tooltip: 'مسح باركود بالـكاميرا',
                    onPressed: _scanBarcodeWithCamera,
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
                ],
              ),
              border: const OutlineInputBorder(),
            ),
            onChanged: (val) => setState(() => _query = val.trim()),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: searchAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('خطأ: $e')),
              data: (products) {
                if (products.isEmpty) {
                  return const Center(child: Text('لا توجد أصناف مطابقة'));
                }
                return ListView.separated(
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = products[index];
                    return ListTile(
                      title: Text(item.product.name),
                      subtitle: Text('الوحدة: ${item.unit.name} | السعر: ${Money(item.product.sellPrice).format()}'),
                      onTap: () => widget.onProductSelected(item),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
