import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/money_text.dart';
import '../../catalog/data/catalog_providers.dart';
import '../../catalog/presentation/widgets/barcode_scanner_widget.dart';
import '../data/stock_providers.dart';
import '../domain/models/stock_models.dart';
import 'widgets/category_valuation_sheet.dart';
import 'widgets/product_movements_sheet.dart';
import 'widgets/stock_adjustment_sheet.dart';
import 'widgets/stock_export_sheet.dart';

class StockOverviewScreen extends ConsumerStatefulWidget {
  const StockOverviewScreen({super.key});

  @override
  ConsumerState<StockOverviewScreen> createState() => _StockOverviewScreenState();
}

class _StockOverviewScreenState extends ConsumerState<StockOverviewScreen> {
  final TextEditingController _searchController = TextEditingController();
  StockOverviewFilter _activeFilter = StockOverviewFilter.all;
  int? _selectedCategoryId;

  Future<void> _scanBarcodeWithCamera() async {
    final scanned = await BarcodeScannerWidget.showScanner(
      context,
      title: 'مسح باركود لفحص المخزون',
    );
    if (scanned != null && scanned.trim().isNotEmpty && mounted) {
      setState(() {
        _searchController.text = scanned.trim();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final flags = ref.watch(currentFeatureFlagsProvider);
    const permService = PermissionService();

    final canViewValuation = currentUser != null &&
        permService.hasPermission(
          role: UserRole.fromValue(currentUser.role),
          permission: Permission.viewCostPricesProfit,
          flags: flags,
        );

    final summaryAsync = ref.watch(stockSummaryStreamProvider);

    final filterParams = StockFilterParams(
      searchQuery: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
      categoryId: _selectedCategoryId,
      filter: _activeFilter,
    );

    final itemsAsync = ref.watch(stockItemsStreamProvider(filterParams));
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('المخزن وحركة البضاعة'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: 'تصدير وطباعة كشف المخزن',
            onPressed: () => StockExportSheet.show(
              context,
              filterParams: filterParams,
              canViewValuation: canViewValuation,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'مسح باركود بالـكاميرا',
            onPressed: _scanBarcodeWithCamera,
          ),
          if (flags.stockReceiptsEnabled)
            IconButton(
              icon: const Icon(Icons.add_shopping_cart),
              tooltip: 'استلام بضاعة',
              onPressed: () => context.push('/stock/receipts'),
            ),
          IconButton(
            icon: const Icon(Icons.inventory_2_outlined),
            tooltip: 'جرد المخزن',
            onPressed: () => context.push('/stock/counts'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Summary KPI Cards
          summaryAsync.when(
            loading: () => const SizedBox(height: 90, child: Center(child: CircularProgressIndicator())),
            error: (err, _) => const SizedBox.shrink(),
            data: (summary) => _StockSummaryCards(
              summary: summary,
              canViewValuation: canViewValuation,
              activeFilter: _activeFilter,
              onSelectFilter: (filter) => setState(() => _activeFilter = filter),
              onOpenValuationBreakdown: () => CategoryValuationSheet.show(
                context,
                onSelectCategory: (catId) => setState(() => _selectedCategoryId = catId),
              ),
            ),
          ),

          // Search and Filter Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            color: BrandColors.surface,
            child: Column(
              children: [
                // Search TextField
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'ابحث عن منتج بالمخزن...',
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
                              setState(() {});
                            },
                          ),
                      ],
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                      borderSide: const BorderSide(color: BrandColors.outlineVariant),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),

                // Category Chips Selector
                categoriesAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (categories) {
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('جميع الأقسام'),
                            selected: _selectedCategoryId == null,
                            onSelected: (val) {
                              if (val) setState(() => _selectedCategoryId = null);
                            },
                          ),
                          const SizedBox(width: 8),
                          ...categories.map((cat) {
                            final isSelected = _selectedCategoryId == cat.id;
                            return Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: ChoiceChip(
                                label: Text(cat.name),
                                selected: isSelected,
                                onSelected: (val) {
                                  setState(() => _selectedCategoryId = val ? cat.id : null);
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // Filter Chips (الكل / نواقص / سالب / متوفر)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            color: BrandColors.surface,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: StockOverviewFilter.values.map((f) {
                  final isSelected = _activeFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: FilterChip(
                      label: Text(f.label),
                      selected: isSelected,
                      onSelected: (val) {
                        setState(() => _activeFilter = f);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          // Products List
          Expanded(
            child: itemsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('خطأ في تحميل المخزن: $err')),
              data: (items) {
                if (items.isEmpty) {
                  return EmptyState(
                    title: _searchController.text.isNotEmpty
                        ? 'لا توجد نتائج بحث'
                        : (_activeFilter == StockOverviewFilter.lowStock
                            ? 'لا توجد نواقص بالمخزن'
                            : 'لا توجد منتجات تطابق التصفية'),
                    description: 'جرّب تغيير كلمات البحث أو إزالة الفلاتر المحددة.',
                    icon: Icons.inventory_2_outlined,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _StockProductCard(
                      item: item,
                      canViewValuation: canViewValuation,
                      onTap: () {
                        ProductMovementsSheet.show(
                          context,
                          productId: item.product.id,
                          productName: item.product.name,
                          unitName: item.unit.name,
                          currentStockMilli: item.stockMilli,
                        );
                      },
                      onAdjust: () {
                        StockAdjustmentSheet.show(
                          context,
                          productId: item.product.id,
                          productName: item.product.name,
                          unitName: item.unit.name,
                          currentStockMilli: item.stockMilli,
                          mode: AdjustmentMode.manualAdjustment,
                        );
                      },
                      onDamage: () {
                        StockAdjustmentSheet.show(
                          context,
                          productId: item.product.id,
                          productName: item.product.name,
                          unitName: item.unit.name,
                          currentStockMilli: item.stockMilli,
                          mode: AdjustmentMode.damage,
                        );
                      },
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

class _StockSummaryCards extends StatelessWidget {
  const _StockSummaryCards({
    required this.summary,
    required this.canViewValuation,
    required this.activeFilter,
    required this.onSelectFilter,
    this.onOpenValuationBreakdown,
  });

  final StockOverviewSummary summary;
  final bool canViewValuation;
  final StockOverviewFilter activeFilter;
  final ValueChanged<StockOverviewFilter> onSelectFilter;
  final VoidCallback? onOpenValuationBreakdown;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      color: BrandColors.paper,
      child: Row(
        children: [
          // Total Valuation Card (if permitted) or Total items card
          Expanded(
            flex: 4,
            child: InkWell(
              onTap: canViewValuation ? onOpenValuationBreakdown : null,
              borderRadius: BorderRadius.circular(BrandRadii.card),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BrandColors.card,
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(color: BrandColors.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            canViewValuation ? 'إجمالي قيمة المخزن' : 'المنتجات المتبعة',
                            style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (canViewValuation)
                          const Icon(Icons.chevron_left, size: 14, color: BrandColors.primary),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (canViewValuation)
                      MoneyText(
                        piasters: summary.totalValuationPiasters,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.primary,
                        ),
                      )
                    else
                      Text(
                        '${summary.totalTrackedProducts} صنف',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Low Stock Card
          Expanded(
            flex: 3,
            child: InkWell(
              onTap: () => onSelectFilter(
                activeFilter == StockOverviewFilter.lowStock
                    ? StockOverviewFilter.all
                    : StockOverviewFilter.lowStock,
              ),
              borderRadius: BorderRadius.circular(BrandRadii.card),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: activeFilter == StockOverviewFilter.lowStock
                      ? BrandColors.warning.withValues(alpha: 0.15)
                      : BrandColors.card,
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(
                    color: activeFilter == StockOverviewFilter.lowStock
                        ? BrandColors.warning
                        : BrandColors.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'النواقص',
                      style: TextStyle(fontSize: 11, color: BrandColors.warning),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${summary.lowStockCount}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.warning,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Negative Stock Card
          Expanded(
            flex: 3,
            child: InkWell(
              onTap: () => onSelectFilter(
                activeFilter == StockOverviewFilter.negativeStock
                    ? StockOverviewFilter.all
                    : StockOverviewFilter.negativeStock,
              ),
              borderRadius: BorderRadius.circular(BrandRadii.card),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: activeFilter == StockOverviewFilter.negativeStock
                      ? BrandColors.error.withValues(alpha: 0.15)
                      : BrandColors.card,
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(
                    color: activeFilter == StockOverviewFilter.negativeStock
                        ? BrandColors.error
                        : BrandColors.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'رصيد بالسالب',
                      style: TextStyle(fontSize: 11, color: BrandColors.error),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${summary.negativeStockCount}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.error,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StockProductCard extends StatelessWidget {
  const _StockProductCard({
    required this.item,
    required this.canViewValuation,
    required this.onTap,
    required this.onAdjust,
    required this.onDamage,
  });

  final StockItemDetail item;
  final bool canViewValuation;
  final VoidCallback onTap;
  final VoidCallback onAdjust;
  final VoidCallback onDamage;

  @override
  Widget build(BuildContext context) {
    Color stockBadgeColor;
    String? stockTag;

    if (item.isNegativeStock) {
      stockBadgeColor = BrandColors.error;
      stockTag = 'رصيد سالب';
    } else if (item.isLowStock) {
      stockBadgeColor = BrandColors.warning;
      stockTag = 'ناقص بالمخزن';
    } else {
      stockBadgeColor = BrandColors.brandGreen;
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: BorderSide(
          color: item.isNegativeStock
              ? BrandColors.error.withValues(alpha: 0.5)
              : (item.isLowStock
                  ? BrandColors.warning.withValues(alpha: 0.5)
                  : BrandColors.outlineVariant),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top row: Product Name & Category tag
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.product.name,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        if (item.category != null)
                          Text(
                            item.category!.name,
                            style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),

                  // Stock Quantity Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: stockBadgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(BrandRadii.pill),
                      border: Border.all(color: stockBadgeColor.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          Qty(item.stockMilli).format(item.unit.name),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: stockBadgeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Bottom details & action buttons
              Row(
                children: [
                  if (stockTag != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: stockBadgeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        stockTag,
                        style: TextStyle(fontSize: 11, color: stockBadgeColor, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],

                  if (canViewValuation && item.valuationPiasters > 0) ...[
                    const Text('القيمة: ', style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant)),
                    MoneyText(
                      piasters: item.valuationPiasters,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],

                  const Spacer(),

                  // Quick Action Buttons
                  IconButton(
                    tooltip: 'تسوية رصيد',
                    icon: const Icon(Icons.tune, size: 20),
                    onPressed: onAdjust,
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: 'تسجيل تالف',
                    icon: const Icon(Icons.delete_outline, size: 20, color: BrandColors.error),
                    onPressed: onDamage,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
