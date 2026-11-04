import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../catalog/data/catalog_providers.dart';
import '../../../catalog/domain/models/product_models.dart';
import '../../domain/services/cart_calculator.dart';

typedef ProductSelectionCallback = void Function(
  ProductWithDetails product, {
  ProductPackage? package,
});

class ProductSearchSheet extends ConsumerStatefulWidget {
  const ProductSearchSheet({
    required this.onProductSelected,
    super.key,
  });

  final ProductSelectionCallback onProductSelected;

  @override
  ConsumerState<ProductSearchSheet> createState() => _ProductSearchSheetState();
}

class _ProductSearchSheetState extends ConsumerState<ProductSearchSheet> {
  final _searchController = TextEditingController();
  List<ProductWithDetails> _results = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    setState(() => _isLoading = true);
    final repo = ref.read(productRepositoryProvider);
    final products = await repo.queryProducts(
      ProductFilter(
        query: query.trim().isEmpty ? null : query.trim(),
        limit: 30,
      ),
    );
    if (mounted) {
      setState(() {
        _results = products;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'ابحث باسم المنتج أو الباركود...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  onChanged: (val) => _search(val),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _results.isEmpty
                    ? const EmptyState(
                        icon: Icons.search_off,
                        title: 'لم يتم العثور على منتجات',
                        description: 'جرب البحث بكلمات أخرى',
                      )
                    : ListView.separated(
                        itemCount: _results.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final p = _results[index];
                          return Material(
                            color: Colors.transparent,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(vertical: 4),
                              title: Text(
                                p.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: BrandColors.ink,
                                ),
                              ),
                              subtitle: Row(
                                children: [
                                  Text(
                                    p.unit.name,
                                    style: const TextStyle(
                                      color: BrandColors.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (p.activePackages.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: BrandColors.paper,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: BrandColors.outlineVariant),
                                      ),
                                      child: Text(
                                        '${p.activePackages.length} عبوة',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: BrandColors.brandGreen,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(width: 10),
                                  Text(
                                    'المخزون: ${(p.stockMilli / 1000).toStringAsFixed(1)}',
                                    style: TextStyle(
                                      color: p.isNegativeStock
                                          ? BrandColors.error
                                          : p.isLowStock
                                              ? BrandColors.brandAmber
                                              : BrandColors.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: MoneyText(
                                piasters: p.sellPrice,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: BrandColors.primary,
                                ),
                              ),
                              onTap: () {
                                if (p.activePackages.isNotEmpty) {
                                  _showPackageSelection(p);
                                } else {
                                  widget.onProductSelected(p);
                                  Navigator.of(context).pop();
                                }
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPackageSelection(ProductWithDetails p) async {
    final l10n = AppLocalizations.of(context)!;
    final flags = ref.read(currentFeatureFlagsProvider);
    const calc = CartCalculator();
    final priceTier = flags.defaultPriceTier;

    final result = await showModalBottomSheet<({bool selected, ProductPackage? package})>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'اختر الوحدة لـ ${p.name}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 12),
              // Base Unit option
              ListTile(
                leading: const Icon(Icons.straighten, color: BrandColors.brandGreen),
                title: Text('${l10n.baseUnit} (${p.unit.name})'),
                trailing: MoneyText(
                  piasters: calc.resolveUnitPrice(product: p.product, defaultPriceTier: priceTier).piasters,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                onTap: () => Navigator.of(ctx).pop((selected: true, package: null)),
              ),
              const Divider(),
              // Package options
              ...p.activePackages.map((pkg) {
                final effectivePrice = calc.resolveUnitPrice(
                  product: p.product,
                  package: pkg,
                  defaultPriceTier: priceTier,
                );
                final factorStr = (pkg.factorMilli / 1000)
                    .toStringAsFixed(pkg.factorMilli % 1000 == 0 ? 0 : 2);
                return ListTile(
                  leading: const Icon(Icons.inventory_2_outlined, color: BrandColors.brandAmber),
                  title: Text(pkg.name),
                  subtitle: Text('تحتوي على $factorStr ${p.unit.name}'),
                  trailing: MoneyText(
                    piasters: effectivePrice.piasters,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  onTap: () => Navigator.of(ctx).pop((selected: true, package: pkg)),
                );
              }),
            ],
          ),
        ),
      ),
    );

    if (result?.selected == true && mounted) {
      widget.onProductSelected(p, package: result!.package);
      Navigator.of(context).pop();
    }
  }
}
