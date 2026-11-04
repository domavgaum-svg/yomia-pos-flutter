import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/brand_tokens.dart';
import '../../../../../core/db/app_database.dart';
import '../../../../../core/money/money.dart';
import '../../../../../core/quantity/qty.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_sheet.dart';
import '../../../../../core/widgets/money_text.dart';
import '../../../../catalog/data/catalog_providers.dart';
import '../../../../catalog/domain/models/product_models.dart';
import '../../../domain/models/stock_receipt_models.dart';

class ReceiptItemInputSheet extends ConsumerStatefulWidget {
  const ReceiptItemInputSheet({
    this.initialProduct,
    super.key,
  });

  final ProductWithDetails? initialProduct;

  static Future<StockReceiptItemInput?> show(
    BuildContext context, {
    ProductWithDetails? product,
  }) {
    return showAppSheet<StockReceiptItemInput>(
      context: context,
      fullHeight: true,
      builder: (_) => ReceiptItemInputSheet(initialProduct: product),
    );
  }

  @override
  ConsumerState<ReceiptItemInputSheet> createState() => _ReceiptItemInputSheetState();
}

class _ReceiptItemInputSheetState extends ConsumerState<ReceiptItemInputSheet> {
  ProductWithDetails? _selectedProduct;
  ProductPackage? _selectedPackage;
  late final TextEditingController _qtyController;
  late final TextEditingController _costController;
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _qtyController = TextEditingController(text: '1');
    _costController = TextEditingController();

    if (widget.initialProduct != null) {
      _selectProduct(widget.initialProduct!);
    }
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _costController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _selectProduct(ProductWithDetails prod) {
    setState(() {
      _selectedProduct = prod;
      _selectedPackage = null;
      // Pre-fill cost with current master cost
      _costController.text = (prod.product.costPrice / 100.0).toStringAsFixed(2);
    });
  }

  Qty get _qty {
    try {
      return Qty.fromInput(_qtyController.text);
    } catch (_) {
      return const Qty.zero();
    }
  }

  Money get _unitCost {
    try {
      return Money.fromInput(_costController.text);
    } catch (_) {
      return const Money.zero();
    }
  }

  Money get _lineTotal => _unitCost.mulQty(_qty);

  void _handleAdd() {
    setState(() => _errorMessage = null);

    if (_selectedProduct == null) {
      setState(() => _errorMessage = 'يرجى اختيار صنف أولاً');
      return;
    }

    final qty = _qty;
    if (qty.milli <= 0) {
      setState(() => _errorMessage = 'الكمية يجب أن تكون أكبر من صفر');
      return;
    }

    final cost = _unitCost;
    if (cost.piasters < 0) {
      setState(() => _errorMessage = 'سعر التكلفة لا يمكن أن يكون سالباً');
      return;
    }

    final item = StockReceiptItemInput(
      productId: _selectedProduct!.product.id,
      packageId: _selectedPackage?.id,
      qty: qty,
      unitCost: cost,
    );

    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsStreamProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          _selectedProduct == null ? 'اختيار صنف للاستلام' : 'تفاصيل الصنف المستلم',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BrandColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                  border: Border.all(color: BrandColors.error.withValues(alpha: 0.3)),
                ),
                child: Text(_errorMessage!, style: const TextStyle(color: BrandColors.error, fontSize: 13)),
              ),
              const SizedBox(height: 12),
            ],

            if (_selectedProduct == null) ...[
              // Search Bar
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'ابحث بالاسم أو الباركود...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                  isDense: true,
                ),
                onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
              ),
              const SizedBox(height: 10),

              // Products search list
              SizedBox(
                height: 360,
                child: productsAsync.when(
                  data: (products) {
                    final filtered = _searchQuery.isEmpty
                        ? products
                        : products.where((p) {
                            final name = p.product.name.toLowerCase();
                            final barcodes = p.barcodes.map((b) => b.barcode.toLowerCase());
                            return name.contains(_searchQuery) || barcodes.any((b) => b.contains(_searchQuery));
                          }).toList();

                    if (filtered.isEmpty) {
                      return const Center(
                        child: Text('لم يتم العثور على منتجات مطابقة', style: TextStyle(color: BrandColors.onSurfaceVariant)),
                      );
                    }

                    return ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final p = filtered[index];
                        return ListTile(
                          title: Text(p.product.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                          subtitle: Text('الوحدة: ${p.unit.name} | التكلفة الحالية: ${(p.product.costPrice / 100.0).toStringAsFixed(2)} ج.م', style: const TextStyle(fontSize: 11)),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () => _selectProduct(p),
                        );
                      },
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Text('خطأ: $err'),
                ),
              ),
            ] else ...[
              // Selected Product Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(color: BrandColors.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined, color: BrandColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedProduct!.product.name,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'التكلفة الحالية في النظام: ${Money(_selectedProduct!.product.costPrice).formatPounds()} ج.م',
                            style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _selectedProduct = null),
                      child: const Text('تغيير الصنف'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Package / Unit Selector (if product has packages)
              if (_selectedProduct!.packages.isNotEmpty) ...[
                const Text('الوحدة أو العبوة المستلمة:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('${_selectedProduct!.unit.name} (أساسية)'),
                      selected: _selectedPackage == null,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedPackage = null;
                            _costController.text = (_selectedProduct!.product.costPrice / 100.0).toStringAsFixed(2);
                          });
                        }
                      },
                    ),
                    ..._selectedProduct!.packages.map((ProductPackage pkg) {
                      final isSel = _selectedPackage?.id == pkg.id;
                      return ChoiceChip(
                        label: Text('${pkg.name} (${(pkg.factorMilli / 1000).toStringAsFixed(0)} ${_selectedProduct!.unit.name})'),
                        selected: isSel,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedPackage = pkg;
                              // Derive package cost: base cost * factor
                              final pkgCost = Money.roundDiv(_selectedProduct!.product.costPrice * pkg.factorMilli, 1000);
                              _costController.text = (pkgCost / 100.0).toStringAsFixed(2);
                            });
                          }
                        },
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 12),
              ],

              // Quantity & Unit Cost Row
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _qtyController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'الكمية *',
                        suffixText: _selectedPackage?.name ?? _selectedProduct!.unit.name,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _costController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'سعر التكلفة (ج.م) *',
                        suffixText: 'ج.م',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Live Line Total Box
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: BrandColors.surface,
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                  border: Border.all(color: BrandColors.outlineVariant),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('إجمالي تكلفة البند:', style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant)),
                    MoneyText.fromMoney(_lineTotal, fontSize: 16),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              AppButton(
                text: 'إضافة لإذن الاستلام',
                icon: Icons.add,
                onPressed: _handleAdd,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
