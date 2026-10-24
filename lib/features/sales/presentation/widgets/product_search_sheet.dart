import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../catalog/data/catalog_providers.dart';
import '../../../catalog/domain/models/product_models.dart';

class ProductSearchSheet extends ConsumerStatefulWidget {
  const ProductSearchSheet({
    required this.onProductSelected,
    super.key,
  });

  final ValueChanged<ProductWithDetails> onProductSelected;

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
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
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
                                widget.onProductSelected(p);
                                Navigator.of(context).pop();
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
}
