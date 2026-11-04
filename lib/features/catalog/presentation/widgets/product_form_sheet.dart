import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/catalog_providers.dart';
import '../../domain/models/product_models.dart';
import '../../domain/services/barcode_normalizer.dart';
import '../../domain/services/internal_barcode_generator.dart';
import 'barcode_scanner_widget.dart';

class ProductFormSheet extends ConsumerStatefulWidget {
  const ProductFormSheet({
    super.key,
    this.productWithDetails,
    this.initialBarcode,
  });

  final ProductWithDetails? productWithDetails;
  final String? initialBarcode;

  static Future<bool?> show(
    BuildContext context, {
    ProductWithDetails? productWithDetails,
    String? initialBarcode,
  }) {
    return showAppSheet<bool>(
      context: context,
      fullHeight: true,
      builder: (context) => ProductFormSheet(
        productWithDetails: productWithDetails,
        initialBarcode: initialBarcode,
      ),
    );
  }

  @override
  ConsumerState<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _sellPriceController;
  late final TextEditingController _costPriceController;
  late final TextEditingController _wholesalePriceController;
  late final TextEditingController _minStockController;
  late final TextEditingController _openingStockController;
  late final TextEditingController _barcodeInputController;
  late final TextEditingController _notesController;

  int? _selectedCategoryId;
  late int _selectedUnitId;
  late bool _trackStock;
  late bool _isActive;
  late List<String> _barcodes;
  String? _primaryBarcode;
  late List<ProductPackageInput> _packages;

  bool _isSaving = false;
  String? _errorMessage;

  static String _formatPiastersForInput(int piasters) {
    final pounds = piasters ~/ 100;
    final rem = (piasters.abs() % 100).toString().padLeft(2, '0');
    return rem == '00' ? '$pounds' : '$pounds.$rem';
  }

  @override
  void initState() {
    super.initState();
    final p = widget.productWithDetails;

    _nameController = TextEditingController(text: p?.name ?? '');
    _sellPriceController = TextEditingController(
      text: p != null ? _formatPiastersForInput(p.sellPrice) : '',
    );
    _costPriceController = TextEditingController(
      text: p != null && p.costPrice > 0 ? _formatPiastersForInput(p.costPrice) : '',
    );
    _wholesalePriceController = TextEditingController(
      text: p?.wholesalePrice != null ? _formatPiastersForInput(p!.wholesalePrice!) : '',
    );
    _minStockController = TextEditingController(
      text: p != null && p.minStockMilli > 0 ? Qty(p.minStockMilli).format() : '0',
    );
    _openingStockController = TextEditingController(text: '');
    _barcodeInputController = TextEditingController();
    _notesController = TextEditingController(text: p?.notes ?? '');

    _selectedCategoryId = p?.categoryId;
    _selectedUnitId = p?.unitId ?? 1; // default to first unit
    _trackStock = p?.trackStock ?? true;
    _isActive = p?.isActive ?? true;

    _barcodes = p?.barcodes.map((b) => b.barcode).toList() ?? [];
    _primaryBarcode = p?.primaryBarcodeString;
    _packages = p?.packages
            .map((pkg) => ProductPackageInput(
                  id: pkg.id,
                  name: pkg.name,
                  factorMilli: pkg.factorMilli,
                  sellPrice: pkg.sellPrice,
                  wholesalePrice: pkg.wholesalePrice,
                  barcode: pkg.barcode,
                  isActive: pkg.isActive,
                ))
            .toList() ??
        [];

    if (widget.initialBarcode != null && widget.initialBarcode!.trim().isNotEmpty) {
      final cleanInit = BarcodeNormalizer.normalize(widget.initialBarcode!);
      if (cleanInit.isNotEmpty && !_barcodes.contains(cleanInit)) {
        _barcodes.add(cleanInit);
        _primaryBarcode ??= cleanInit;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sellPriceController.dispose();
    _costPriceController.dispose();
    _wholesalePriceController.dispose();
    _minStockController.dispose();
    _openingStockController.dispose();
    _barcodeInputController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _addBarcode(String code) {
    final clean = BarcodeNormalizer.normalize(code);
    if (clean.isEmpty) return;

    if (_barcodes.contains(clean)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الباركود مضاف بالفعل في القائمة')),
      );
      return;
    }

    setState(() {
      _barcodes.add(clean);
      if (_primaryBarcode == null || _barcodes.length == 1) {
        _primaryBarcode = clean;
      }
      _barcodeInputController.clear();
    });
  }

  void _generateInternalBarcode() {
    final code = const InternalBarcodeGenerator().generate();
    _addBarcode(code);
  }

  Future<void> _scanBarcodeWithCamera() async {
    final scanned = await BarcodeScannerWidget.showScanner(
      context,
      title: 'مسح باركود المنتج بالكاميرا',
    );
    if (scanned != null && scanned.trim().isNotEmpty) {
      _addBarcode(scanned.trim());
    }
  }

  void _removeBarcode(String code) {
    setState(() {
      _barcodes.remove(code);
      if (_primaryBarcode == code) {
        _primaryBarcode = _barcodes.isNotEmpty ? _barcodes.first : null;
      }
    });
  }

  void _setPrimaryBarcode(String code) {
    setState(() {
      _primaryBarcode = code;
    });
  }

  Future<void> _openPackageDialog({
    ProductPackageInput? existing,
    int? index,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final factorCtrl = TextEditingController(
      text: existing != null
          ? (existing.factorMilli / 1000).toStringAsFixed(existing.factorMilli % 1000 == 0 ? 0 : 2)
          : '12',
    );
    final sellPriceCtrl = TextEditingController(
      text: existing?.sellPrice != null ? _formatPiastersForInput(existing!.sellPrice!) : '',
    );
    final wholesalePriceCtrl = TextEditingController(
      text: existing?.wholesalePrice != null ? _formatPiastersForInput(existing!.wholesalePrice!) : '',
    );
    final barcodeCtrl = TextEditingController(text: existing?.barcode ?? '');
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(existing == null ? l10n.addPackage : l10n.editPackage),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (dialogError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: BrandColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                      ),
                      child: Text(
                        dialogError!,
                        style: const TextStyle(color: BrandColors.error, fontSize: 13),
                      ),
                    ),
                  ],
                  // Package Name
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: '${l10n.packageName} *',
                      hintText: l10n.packageNameHint,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Factor (Quantity in base units)
                  TextField(
                    controller: factorCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: '${l10n.packageFactor} *',
                      hintText: l10n.packageFactorHint,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Package Sell Price (Optional)
                  TextField(
                    controller: sellPriceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: l10n.packageSellPrice,
                      hintText: l10n.autoDerivedPrice,
                      suffixText: l10n.currencySymbol,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Package Wholesale Price (Optional)
                  TextField(
                    controller: wholesalePriceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: l10n.packageWholesalePrice,
                      hintText: l10n.autoDerivedPrice,
                      suffixText: l10n.currencySymbol,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Package Barcode (Optional)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: barcodeCtrl,
                          decoration: InputDecoration(
                            labelText: l10n.packageBarcode,
                            hintText: l10n.barcodeHint,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.qr_code_scanner, color: BrandColors.brandGreen),
                        tooltip: 'مسح الباركود بالكاميرا',
                        onPressed: () async {
                          final scanned = await BarcodeScannerWidget.showScanner(
                            context,
                            title: 'مسح باركود العبوة بالكاميرا',
                          );
                          if (scanned != null && scanned.trim().isNotEmpty) {
                            setDialogState(() {
                              barcodeCtrl.text = scanned.trim();
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) {
                    setDialogState(() => dialogError = 'اسم العبوة مطلوب');
                    return;
                  }
                  final factorNum = double.tryParse(factorCtrl.text.trim());
                  if (factorNum == null || factorNum <= 0) {
                    setDialogState(() => dialogError = 'معامل التحويل يجب أن يكون رقماً أكبر من صفر');
                    return;
                  }
                  final factorMilli = (factorNum * 1000).round();

                  final sellMoney = Money.tryFromInput(sellPriceCtrl.text.trim());
                  final wholesaleMoney = Money.tryFromInput(wholesalePriceCtrl.text.trim());
                  final cleanBarcode = barcodeCtrl.text.trim().isNotEmpty
                      ? BarcodeNormalizer.normalize(barcodeCtrl.text.trim())
                      : null;

                  final pkgInput = ProductPackageInput(
                    id: existing?.id,
                    name: name,
                    factorMilli: factorMilli,
                    sellPrice: sellMoney?.piasters,
                    wholesalePrice: wholesaleMoney?.piasters,
                    barcode: cleanBarcode,
                    isActive: existing?.isActive ?? true,
                  );

                  setState(() {
                    if (index != null && index >= 0 && index < _packages.length) {
                      _packages[index] = pkgInput;
                    } else {
                      _packages.add(pkgInput);
                    }
                  });

                  Navigator.of(ctx).pop();
                },
                child: Text(l10n.save),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final currentUser = ref.read(currentUserProvider);
      if (currentUser == null) {
        throw const ValidationException(
          field: 'auth',
          key: 'not_authenticated',
          message: 'يجب تسجيل الدخول لإجراء هذه العملية',
        );
      }

      final sellPriceMoney =
          Money.tryFromInput(_sellPriceController.text.trim()) ?? const Money.zero();
      final costPriceMoney =
          Money.tryFromInput(_costPriceController.text.trim()) ?? const Money.zero();
      final wholesalePriceMoney =
          Money.tryFromInput(_wholesalePriceController.text.trim());

      final minStockQty =
          Qty.tryFromInput(_minStockController.text.trim()) ?? const Qty.zero();
      final openingStockQty = widget.productWithDetails == null
          ? (Qty.tryFromInput(_openingStockController.text.trim()) ?? const Qty.zero())
          : null;

      final input = ProductInput(
        name: _nameController.text.trim(),
        categoryId: _selectedCategoryId,
        unitId: _selectedUnitId,
        costPrice: costPriceMoney.piasters,
        sellPrice: sellPriceMoney.piasters,
        wholesalePrice: wholesalePriceMoney?.piasters,
        minStockMilli: minStockQty.milli,
        trackStock: _trackStock,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        isActive: _isActive,
        barcodes: _barcodes,
        primaryBarcode: _primaryBarcode,
        openingStockMilli: openingStockQty?.milli,
        packages: _packages,
      );

      final service = ref.read(productServiceProvider);
      final role = UserRole.fromValue(currentUser.role);

      if (widget.productWithDetails == null) {
        await service.createProduct(
          input,
          userId: currentUser.id,
          userRole: role,
        );
      } else {
        await service.updateProduct(
          widget.productWithDetails!.id,
          input,
          userId: currentUser.id,
          userRole: role,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          if (e is AppException) {
            _errorMessage = e.message;
          } else {
            _errorMessage = e.toString();
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isEditing = widget.productWithDetails != null;

    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);
    final unitsAsync = ref.watch(allUnitsStreamProvider);
    final flags = ref.watch(currentFeatureFlagsProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEditing ? l10n.editProduct : l10n.addProduct,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: BrandColors.brandGreen,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(),

            // Error message banner if any
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BrandColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(color: BrandColors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: BrandColors.error, size: 20),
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
              const SizedBox(height: 12),
            ],

            // If editing and sell price changed warning
            if (isEditing) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: BrandColors.infoContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: BrandColors.info),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.priceChangeNotice,
                        style: const TextStyle(
                          fontSize: 12,
                          color: BrandColors.info,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Product Name
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: '${l10n.productName} *',
                        hintText: 'مثال: شاي العروسة 250 جم',
                        prefixIcon: const Icon(Icons.shopping_bag_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.input),
                        ),
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty || trimmed.length > 120) {
                          return l10n.productNameRequired;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Unit & Category Row
                    Row(
                      children: [
                        // Category Dropdown
                        Expanded(
                          child: categoriesAsync.when(
                            loading: () => const LinearProgressIndicator(),
                            error: (_, _) => const SizedBox(),
                            data: (categories) {
                              final catMatches = _selectedCategoryId == null ||
                                  categories.any((c) => c.id == _selectedCategoryId);
                              final validCatId = catMatches ? _selectedCategoryId : null;
                              if (!catMatches) {
                                _selectedCategoryId = null;
                              }
                              return DropdownButtonFormField<int?>(
                                isExpanded: true,
                                initialValue: validCatId,
                                decoration: InputDecoration(
                                  labelText: l10n.category,
                                  prefixIcon: const Icon(Icons.category_outlined),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(BrandRadii.input),
                                  ),
                                ),
                                items: [
                                  DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text(
                                      l10n.noCategory,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  ...categories.map(
                                    (c) => DropdownMenuItem<int?>(
                                      value: c.id,
                                      child: Text(
                                        c.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  setState(() => _selectedCategoryId = val);
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Unit Dropdown
                        Expanded(
                          child: unitsAsync.when(
                            loading: () => const LinearProgressIndicator(),
                            error: (_, _) => const SizedBox(),
                            data: (units) {
                              if (units.isEmpty) return const SizedBox();
                              final unitMatches = units.any((u) => u.id == _selectedUnitId);
                              final validUnitId = unitMatches ? _selectedUnitId : units.first.id;
                              if (!unitMatches) {
                                _selectedUnitId = validUnitId;
                              }
                              return DropdownButtonFormField<int?>(
                                isExpanded: true,
                                initialValue: validUnitId,
                                decoration: InputDecoration(
                                  labelText: '${l10n.unit} *',
                                  prefixIcon: const Icon(Icons.straighten),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(BrandRadii.input),
                                  ),
                                ),
                                items: units.map((u) {
                                  return DropdownMenuItem<int?>(
                                    value: u.id,
                                    child: Text(
                                      '${u.name} ${u.allowFraction ? "(كسور)" : ""}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedUnitId = val);
                                  }
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Prices Row
                    Row(
                      children: [
                        // Sell Price (Required)
                        Expanded(
                          child: TextFormField(
                            controller: _sellPriceController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: '${l10n.sellPrice} *',
                              suffixText: l10n.currencySymbol,
                              prefixIcon: const Icon(Icons.sell_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(BrandRadii.input),
                              ),
                            ),
                            validator: (value) {
                              final trimmed = value?.trim() ?? '';
                              if (trimmed.isEmpty) return l10n.sellPriceRequired;
                              final parsed = Money.tryFromInput(trimmed);
                              if (parsed == null || parsed.piasters < 0) {
                                return l10n.sellPriceRequired;
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Cost Price
                        Expanded(
                          child: TextFormField(
                            controller: _costPriceController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: l10n.costPrice,
                              suffixText: l10n.currencySymbol,
                              prefixIcon: const Icon(Icons.request_quote_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(BrandRadii.input),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Barcodes Section
                    Card(
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        side: const BorderSide(color: BrandColors.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.qr_code, size: 20, color: BrandColors.brandGreen),
                                const SizedBox(width: 8),
                                Text(
                                  l10n.barcodes,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Spacer(),
                                TextButton.icon(
                                  onPressed: _generateInternalBarcode,
                                  icon: const Icon(Icons.auto_awesome, size: 16),
                                  label: Text(
                                    l10n.generateInternalBarcode,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Barcodes Chips List
                            if (_barcodes.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  'لا توجد باركودات مسجلة بعد. يمكنك توليد باركود داخلي أو كتابة باركود المنتج.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              )
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: _barcodes.map((code) {
                                  final isPrimary = code == _primaryBarcode;
                                  return InputChip(
                                    label: Text(
                                      code,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 12,
                                        fontWeight: isPrimary ? FontWeight.bold : FontWeight.normal,
                                      ),
                                    ),
                                    avatar: isPrimary
                                        ? const Icon(Icons.star, size: 16, color: BrandColors.brandAmber)
                                        : null,
                                    selected: isPrimary,
                                    selectedColor: BrandColors.secondaryContainer.withValues(alpha: 0.6),
                                    onPressed: () => _setPrimaryBarcode(code),
                                    onDeleted: () => _removeBarcode(code),
                                    deleteIconColor: Colors.grey.shade600,
                                    tooltip: isPrimary ? l10n.primaryBarcode : l10n.setAsPrimary,
                                  );
                                }).toList(),
                              ),
                            const SizedBox(height: 8),

                            // Barcode Input Field + Add Button
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _barcodeInputController,
                                    decoration: InputDecoration(
                                      hintText: l10n.barcodeHint,
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      suffixIcon: IconButton(
                                        icon: const Icon(Icons.qr_code_scanner, size: 20, color: BrandColors.brandGreen),
                                        tooltip: 'مسح الباركود بالكاميرا',
                                        onPressed: _scanBarcodeWithCamera,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(BrandRadii.input),
                                      ),
                                    ),
                                    onSubmitted: _addBarcode,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _addBarcode(_barcodeInputController.text),
                                  icon: const Icon(Icons.add, size: 18),
                                  label: Text(l10n.addBarcode),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: BrandColors.paper,
                                    foregroundColor: BrandColors.brandGreen,
                                    elevation: 0,
                                    side: const BorderSide(color: BrandColors.outlineVariant),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Packages Section (Wholesale / Packages enabled)
                    if (flags.packagesEnabled) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.card),
                          side: const BorderSide(color: BrandColors.outlineVariant),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.inventory_2_outlined, size: 20, color: BrandColors.brandGreen),
                                  const SizedBox(width: 8),
                                  Text(
                                    l10n.packages,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton.icon(
                                    onPressed: () => _openPackageDialog(),
                                    icon: const Icon(Icons.add, size: 16),
                                    label: Text(
                                      l10n.addPackage,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (_packages.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Text(
                                    l10n.noPackages,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                )
                              else
                                ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _packages.length,
                                  separatorBuilder: (_, _) => const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final pkg = _packages[index];
                                    final factorStr = (pkg.factorMilli / 1000)
                                        .toStringAsFixed(pkg.factorMilli % 1000 == 0 ? 0 : 2);
                                    final sellPriceStr = pkg.sellPrice != null
                                        ? Money(pkg.sellPrice!).format()
                                        : l10n.autoDerivedPrice;
                                    return ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        pkg.name,
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      subtitle: Text(
                                        'التحويل: $factorStr قطعة | البيع: $sellPriceStr'
                                        '${pkg.wholesalePrice != null ? ' | جملة: ${Money(pkg.wholesalePrice!).format()}' : ''}'
                                        '${pkg.barcode != null ? ' | باركود: ${pkg.barcode}' : ''}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.edit_outlined, size: 18),
                                            tooltip: l10n.editPackage,
                                            onPressed: () => _openPackageDialog(existing: pkg, index: index),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, size: 18, color: BrandColors.error),
                                            tooltip: l10n.deletePackage,
                                            onPressed: () {
                                              setState(() => _packages.removeAt(index));
                                            },
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Inventory & Stock Controls
                    Card(
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        side: const BorderSide(color: BrandColors.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                l10n.trackStock,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                l10n.trackStockDesc,
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                              ),
                              value: _trackStock,
                              onChanged: (val) {
                                setState(() => _trackStock = val);
                              },
                            ),
                            if (_trackStock) ...[
                              const Divider(),
                              Row(
                                children: [
                                  // Min Stock (Reorder point)
                                  Expanded(
                                    child: TextFormField(
                                      controller: _minStockController,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: InputDecoration(
                                        labelText: l10n.minStock,
                                        prefixIcon: const Icon(Icons.notification_important_outlined),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(BrandRadii.input),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Opening Stock (Create only)
                                  if (!isEditing) ...[
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _openingStockController,
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        decoration: InputDecoration(
                                          labelText: l10n.openingStock,
                                          hintText: l10n.openingStockHint,
                                          prefixIcon: const Icon(Icons.inventory_outlined),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(BrandRadii.input),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Notes
                    TextFormField(
                      controller: _notesController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: l10n.notes,
                        prefixIcon: const Icon(Icons.notes),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.input),
                        ),
                      ),
                    ),

                    // Active switch if editing
                    if (isEditing) ...[
                      const SizedBox(height: 12),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          _isActive ? l10n.active : l10n.inactive,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _isActive ? BrandColors.brandGreen : BrandColors.error,
                          ),
                        ),
                        value: _isActive,
                        onChanged: (val) => setState(() => _isActive = val),
                      ),
                    ],
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // Submit Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    text: l10n.save,
                    isLoading: _isSaving,
                    onPressed: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
