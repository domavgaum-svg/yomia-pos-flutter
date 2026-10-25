import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../l10n/app_localizations.dart';
import '../../sales/data/sales_providers.dart';
import '../../stock/data/stock_providers.dart';
import '../data/catalog_providers.dart';
import '../domain/models/product_models.dart';
import 'widgets/barcode_scanner_widget.dart';
import 'widgets/product_detail_sheet.dart';
import 'widgets/product_form_sheet.dart';
import 'widgets/product_tile.dart';

class ProductsListScreen extends ConsumerStatefulWidget {
  const ProductsListScreen({super.key});

  @override
  ConsumerState<ProductsListScreen> createState() => _ProductsListScreenState();
}

class _ProductsListScreenState extends ConsumerState<ProductsListScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    ref.read(productFilterProvider.notifier).updateFilter(
          (state) => state.copyWith(query: value.isEmpty ? null : value),
        );
  }

  void _onCategoryChanged(int? categoryId) {
    ref.read(productFilterProvider.notifier).updateFilter(
          (state) => state.copyWith(
            categoryId: categoryId,
            clearCategory: categoryId == null,
          ),
        );
  }

  void _onStockFilterChanged(StockFilter filter) {
    ref.read(productFilterProvider.notifier).updateFilter(
          (state) => state.copyWith(stockFilter: filter),
        );
  }

  void _clearFilters() {
    _searchController.clear();
    ref.read(productFilterProvider.notifier).reset();
  }

  Future<void> _scanBarcode() async {
    ref.read(saleCameraExpandedProvider.notifier).setExpanded(false);
    final scanned = await BarcodeScannerWidget.showScanner(
      context,
      title: 'مسح باركود منتج',
    );
    if (scanned == null || scanned.trim().isEmpty || !mounted) return;

    final cleanCode = scanned.trim();
    final barcodeService = ref.read(barcodeServiceProvider);
    final result = await barcodeService.lookup(cleanCode);

    if (!mounted) return;

    final product = result.productOrNull;
    if (product != null) {
      await ProductDetailSheet.show(context, productWithDetails: product);
    } else {
      final shouldAdd = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('منتج غير مسجل'),
          content: Text(
            'الباركود ($cleanCode) غير موجود في قائمة المنتجات. هل ترغب في إضافة منتج جديد بهذا الباركود؟',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: BrandColors.brandGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text('إضافة منتج'),
            ),
          ],
        ),
      );

      if (shouldAdd == true && mounted) {
        await ProductFormSheet.show(context, initialBarcode: cleanCode);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final filter = ref.watch(productFilterProvider);
    final productsAsync = ref.watch(productsStreamProvider);
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);
    final lowStockCount = ref.watch(stockSummaryStreamProvider.select((s) => s.value?.lowStockCount ?? 0));
    final negativeStockCount = ref.watch(stockSummaryStreamProvider.select((s) => s.value?.negativeStockCount ?? 0));

    final isFiltered = (filter.query != null && filter.query!.isNotEmpty) ||
        filter.categoryId != null ||
        filter.stockFilter != StockFilter.all;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.products,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'مسح باركود بالـكاميرا',
            onPressed: _scanBarcode,
          ),
          IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: 'استيراد CSV',
            onPressed: () => context.push('/products/import'),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: l10n.addProduct,
            onPressed: () => ProductFormSheet.show(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('fab_add_product'),
        heroTag: 'fab_add_product',
        onPressed: () => ProductFormSheet.show(context),
        backgroundColor: BrandColors.brandGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(
          l10n.addProduct,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          // Search & Filters Header
          Container(
            color: BrandColors.card,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Search Bar
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: l10n.searchProductHint,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                          )
                        : IconButton(
                            icon: const Icon(Icons.qr_code_scanner, color: BrandColors.brandGreen),
                            tooltip: 'مسح باركود',
                            onPressed: _scanBarcode,
                          ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                      borderSide: const BorderSide(color: BrandColors.outlineVariant),
                    ),
                    filled: true,
                    fillColor: BrandColors.paper,
                  ),
                  onChanged: _onSearchChanged,
                ),
                const SizedBox(height: 10),

                // Category Filter Chips Row
                categoriesAsync.when(
                  loading: () => const SizedBox(height: 32),
                  error: (_, _) => const SizedBox(),
                  data: (categories) {
                    return SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ChoiceChip(
                            label: Text(l10n.filterAll),
                            selected: filter.categoryId == null,
                            onSelected: (_) => _onCategoryChanged(null),
                            selectedColor: BrandColors.primaryContainer,
                          ),
                          const SizedBox(width: 8),
                          ...categories.map((c) {
                            final isSelected = filter.categoryId == c.id;
                            return Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: ChoiceChip(
                                label: Text(c.name),
                                selected: isSelected,
                                onSelected: (_) => _onCategoryChanged(c.id),
                                selectedColor: BrandColors.primaryContainer,
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),

                // Stock Filter Chips Row
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      FilterChip(
                        label: Text(l10n.filterAll),
                        selected: filter.stockFilter == StockFilter.all,
                        onSelected: (_) => _onStockFilterChanged(StockFilter.all),
                        selectedColor: BrandColors.primaryContainer,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(
                          lowStockCount > 0
                              ? '${l10n.filterLowStock} ($lowStockCount)'
                              : l10n.filterLowStock,
                        ),
                        selected: filter.stockFilter == StockFilter.lowStock,
                        onSelected: (_) => _onStockFilterChanged(StockFilter.lowStock),
                        selectedColor: BrandColors.warningContainer,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(
                          negativeStockCount > 0
                              ? '${l10n.filterNegativeStock} ($negativeStockCount)'
                              : l10n.filterNegativeStock,
                        ),
                        selected: filter.stockFilter == StockFilter.negativeStock,
                        onSelected: (_) => _onStockFilterChanged(StockFilter.negativeStock),
                        selectedColor: BrandColors.error.withValues(alpha: 0.2),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(l10n.filterInactive),
                        selected: filter.stockFilter == StockFilter.inactive,
                        onSelected: (_) => _onStockFilterChanged(StockFilter.inactive),
                        selectedColor: Colors.grey.shade300,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Products List
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 48, color: BrandColors.error),
                      const SizedBox(height: 12),
                      Text('حدث خطأ أثناء تحميل المنتجات: $err'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => ref.refresh(productsStreamProvider),
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (products) {
                if (products.isEmpty) {
                  if (isFiltered) {
                    return EmptyState(
                      title: l10n.noProductsFound,
                      description: 'جرب البحث باسم مختلف أو قم بإلغاء الفلاتر المحددة',
                      icon: Icons.search_off,
                      actionLabel: 'مسح الفلاتر',
                      onActionPressed: _clearFilters,
                    );
                  }
                  return EmptyState(
                    title: l10n.noProductsYet,
                    description: l10n.addNewProductCta,
                    icon: Icons.inventory_2_outlined,
                    actionLabel: l10n.addProduct,
                    onActionPressed: () => ProductFormSheet.show(context),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return ProductTile(
                      productWithDetails: product,
                      onTap: () => ProductDetailSheet.show(
                        context,
                        productWithDetails: product,
                      ),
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
