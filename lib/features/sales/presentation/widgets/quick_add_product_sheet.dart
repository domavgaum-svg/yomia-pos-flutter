import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../catalog/data/catalog_providers.dart';
import '../../../catalog/domain/models/product_models.dart';
import '../../data/sales_providers.dart';

class QuickAddProductSheet extends ConsumerStatefulWidget {
  const QuickAddProductSheet({
    this.initialBarcode,
    super.key,
  });

  final String? initialBarcode;

  static Future<ProductWithDetails?> show(
    BuildContext context, {
    String? barcode,
  }) {
    return showModalBottomSheet<ProductWithDetails>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickAddProductSheet(initialBarcode: barcode),
    );
  }

  @override
  ConsumerState<QuickAddProductSheet> createState() => _QuickAddProductSheetState();
}

class _QuickAddProductSheetState extends ConsumerState<QuickAddProductSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _sellPriceController;
  late final TextEditingController _costPriceController;
  late final TextEditingController _openingStockController;
  late final TextEditingController _barcodeController;

  int? _selectedCategoryId;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _showAdvanced = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _sellPriceController = TextEditingController();
    _costPriceController = TextEditingController();
    _openingStockController = TextEditingController();
    _barcodeController = TextEditingController(text: widget.initialBarcode ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sellPriceController.dispose();
    _costPriceController.dispose();
    _openingStockController.dispose();
    _barcodeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final sellPriceVal = double.tryParse(_sellPriceController.text.trim()) ?? 0.0;
      final sellPricePiasters = (sellPriceVal * 100).round();

      int costPricePiasters = 0;
      if (_costPriceController.text.trim().isNotEmpty) {
        final costVal = double.tryParse(_costPriceController.text.trim()) ?? 0.0;
        costPricePiasters = (costVal * 100).round();
      }

      int? openingStockMilli;
      if (_openingStockController.text.trim().isNotEmpty) {
        final qtyVal = double.tryParse(_openingStockController.text.trim()) ?? 0.0;
        openingStockMilli = (qtyVal * 1000).round();
      }

      final currentUser = ref.read(currentUserProvider);
      final userId = currentUser?.id ?? 1;
      final userRole = currentUser != null
          ? UserRole.fromValue(currentUser.role)
          : UserRole.cashier;

      final settingsRepo = ref.read(settingsRepositoryProvider);
      final allowCashierQuickAdd = settingsRepo.getBool(
        SettingsKeys.allowCashierQuickAdd,
        defaultValue: true,
      );

      final productService = ref.read(productServiceProvider);
      final created = await productService.quickCreate(
        QuickProductInput(
          name: _nameController.text.trim(),
          sellPrice: sellPricePiasters,
          barcode: _barcodeController.text.trim().isNotEmpty
              ? _barcodeController.text.trim()
              : null,
          costPrice: costPricePiasters,
          openingStockMilli: openingStockMilli,
          categoryId: _selectedCategoryId,
        ),
        userId: userId,
        userRole: userRole,
        allowCashierQuickAdd: allowCashierQuickAdd,
      );

      // Add newly created product to the cart
      ref.read(cartNotifierProvider.notifier).addProduct(created);

      if (mounted) {
        Navigator.of(context).pop(created);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('تمت إضافة "${created.name}" للسلة')),
              ],
            ),
            backgroundColor: BrandColors.primary,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isSubmitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'حدث خطأ أثناء حفظ المنتج: $e';
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesWithCountStreamProvider);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.flash_on_rounded, color: BrandColors.primary, size: 24),
                      SizedBox(width: 8),
                      Text(
                        'إضافة سريعة لمنتج',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.ink,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Barcode display or edit
              if (_barcodeController.text.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: BrandColors.paper,
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                    border: Border.all(color: BrandColors.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.qr_code_scanner, color: BrandColors.primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'باركود المنتج المسحوب',
                              style: TextStyle(
                                fontSize: 11,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              _barcodeController.text,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // Name Field
              TextFormField(
                controller: _nameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'اسم المنتج *',
                  hintText: 'مثال: بسكويت شاي كبير',
                  prefixIcon: const Icon(Icons.shopping_bag_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                  filled: true,
                  fillColor: BrandColors.paper,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'يرجى كتابة اسم المنتج';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Sell Price Field
              TextFormField(
                controller: _sellPriceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: InputDecoration(
                  labelText: 'سعر البيع (ج.م) *',
                  hintText: '0.00',
                  prefixIcon: const Icon(Icons.attach_money_rounded),
                  suffixText: 'ج.م',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                  filled: true,
                  fillColor: BrandColors.paper,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'يرجى إدخال سعر البيع';
                  }
                  final parsed = double.tryParse(val.trim());
                  if (parsed == null || parsed <= 0) {
                    return 'سعر البيع يجب أن يكون أكبر من صفر';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Expandable Advanced options (Cost price, Category, Stock)
              InkWell(
                onTap: () {
                  setState(() {
                    _showAdvanced = !_showAdvanced;
                  });
                },
                borderRadius: BorderRadius.circular(BrandRadii.pill),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Row(
                    children: [
                      Icon(
                        _showAdvanced ? Icons.expand_less : Icons.expand_more,
                        color: BrandColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _showAdvanced ? 'إخفاء التفاصيل الإضافية' : 'بيانات إضافية (سعر التكلفة، التصنيف، الكمية)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: BrandColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (_showAdvanced) ...[
                const SizedBox(height: 12),

                // Cost Price Field
                TextFormField(
                  controller: _costPriceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                  ],
                  decoration: InputDecoration(
                    labelText: 'سعر الشراء / التكلفة (اختياري)',
                    hintText: '0.00',
                    prefixIcon: const Icon(Icons.receipt_long_outlined),
                    suffixText: 'ج.م',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                    ),
                    filled: true,
                    fillColor: BrandColors.paper,
                  ),
                ),
                const SizedBox(height: 12),

                // Opening Stock Field
                TextFormField(
                  controller: _openingStockController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
                  ],
                  decoration: InputDecoration(
                    labelText: 'الكمية المتوفرة (اختياري)',
                    hintText: '0',
                    prefixIcon: const Icon(Icons.inventory_2_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                    ),
                    filled: true,
                    fillColor: BrandColors.paper,
                  ),
                ),
                const SizedBox(height: 12),

                // Category selector
                categoriesAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (categories) {
                    if (categories.isEmpty) return const SizedBox.shrink();
                    return DropdownButtonFormField<int>(
                      initialValue: _selectedCategoryId,
                      decoration: InputDecoration(
                        labelText: 'التصنيف',
                        prefixIcon: const Icon(Icons.category_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.input),
                        ),
                        filled: true,
                        fillColor: BrandColors.paper,
                      ),
                      items: [
                        const DropdownMenuItem<int>(
                          value: null,
                          child: Text('التصنيف الافتراضي (عام)'),
                        ),
                        ...categories.map(
                          (c) => DropdownMenuItem<int>(
                            value: c.category.id,
                            child: Text(c.category.name),
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _selectedCategoryId = val;
                        });
                      },
                    );
                  },
                ),
              ],

              // Error display
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: BrandColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                    border: Border.all(color: BrandColors.error.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: BrandColors.error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: BrandColors.error,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // Submit Button
              SizedBox(
                height: 52,
                child: AppButton(
                  text: 'إضافة وسحب للسلة',
                  icon: Icons.add_shopping_cart,
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
