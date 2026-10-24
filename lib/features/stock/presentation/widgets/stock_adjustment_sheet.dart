import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/error_presenter.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../catalog/data/catalog_providers.dart';
import '../../data/stock_providers.dart';

enum AdjustmentMode {
  manualAdjustment,
  damage,
}

class StockAdjustmentSheet extends ConsumerStatefulWidget {
  const StockAdjustmentSheet({
    required this.productId,
    required this.productName,
    required this.unitName,
    required this.currentStockMilli,
    this.initialMode = AdjustmentMode.manualAdjustment,
    super.key,
  });

  final int productId;
  final String productName;
  final String unitName;
  final int currentStockMilli;
  final AdjustmentMode initialMode;

  static Future<bool?> show(
    BuildContext context, {
    required int productId,
    required String productName,
    required String unitName,
    required int currentStockMilli,
    AdjustmentMode mode = AdjustmentMode.manualAdjustment,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StockAdjustmentSheet(
        productId: productId,
        productName: productName,
        unitName: unitName,
        currentStockMilli: currentStockMilli,
        initialMode: mode,
      ),
    );
  }

  @override
  ConsumerState<StockAdjustmentSheet> createState() => _StockAdjustmentSheetState();
}

class _StockAdjustmentSheetState extends ConsumerState<StockAdjustmentSheet> {
  final _formKey = GlobalKey<FormState>();
  late AdjustmentMode _mode;

  // For manual adjustment: 1 for increase (+), -1 for decrease (-)
  int _direction = 1;

  final _qtyController = TextEditingController();
  final _noteController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Qty? _tryParseQty(String text) {
    try {
      return Qty.fromInput(text);
    } catch (_) {
      return null;
    }
  }

  int get _parsedDeltaMilli {
    final text = _qtyController.text.trim();
    if (text.isEmpty) return 0;
    final qty = _tryParseQty(text);
    if (qty == null) return 0;

    if (_mode == AdjustmentMode.damage) {
      return -qty.milli;
    }
    return _direction * qty.milli;
  }

  int get _projectedStockMilli => widget.currentStockMilli + _parsedDeltaMilli;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يجب تسجيل الدخول لتنفيذ هذا الإجراء')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final stockService = ref.read(stockServiceProvider);
      final note = _noteController.text.trim();
      final userRole = UserRole.fromValue(currentUser.role);

      if (_mode == AdjustmentMode.damage) {
        final damageQty = -_parsedDeltaMilli;
        await stockService.recordDamage(
          productId: widget.productId,
          qtyMilli: damageQty,
          note: note,
          userId: currentUser.id,
          userRole: userRole,
        );
      } else {
        await stockService.recordManualAdjustment(
          productId: widget.productId,
          deltaQtyMilli: _parsedDeltaMilli,
          note: note,
          userId: currentUser.id,
          userRole: userRole,
        );
      }

      if (mounted) {
        // Refresh product stream & inventory providers
        ref.invalidate(productDetailsFamily(widget.productId));
        ref.invalidate(productsStreamProvider);
        ref.invalidate(productCurrentStockStreamProvider(widget.productId));
        ref.invalidate(productStockMovementsStreamProvider(widget.productId));
        ref.invalidate(stockSummaryStreamProvider);

        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _mode == AdjustmentMode.damage
                  ? 'تم تسجيل كمية التالف بنجاح'
                  : 'تم حفظ تسوية الرصيد بنجاح',
            ),
            backgroundColor: BrandColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final message = ErrorPresenter.toUserMessage(context, e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: BrandColors.error),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isDamage = _mode == AdjustmentMode.damage;

    return Container(
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: BrandColors.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Title and Mode Switcher
              Row(
                children: [
                  Icon(
                    isDamage ? Icons.delete_outline : Icons.tune,
                    color: isDamage ? BrandColors.error : BrandColors.primary,
                    size: 26,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isDamage ? 'تسجيل تالف / هالك' : 'تسوية رصيد المخزن',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          widget.productName,
                          style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Mode segmented selector
              SegmentedButton<AdjustmentMode>(
                segments: const [
                  ButtonSegment(
                    value: AdjustmentMode.manualAdjustment,
                    label: Text('تسوية رصيد'),
                    icon: Icon(Icons.tune),
                  ),
                  ButtonSegment(
                    value: AdjustmentMode.damage,
                    label: Text('تسجيل تالف'),
                    icon: Icon(Icons.delete_outline),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (selected) {
                  setState(() {
                    _mode = selected.first;
                    _qtyController.clear();
                  });
                },
              ),
              const SizedBox(height: 16),

              // Current Stock and Projected Stock Preview Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BrandColors.paper,
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(color: BrandColors.outlineVariant),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Text(
                          'الرصيد الحالي',
                          style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          Qty(widget.currentStockMilli).format(widget.unitName),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ],
                    ),
                    const Icon(Icons.arrow_forward, color: BrandColors.outline),
                    Column(
                      children: [
                        const Text(
                          'الرصيد المتوقع بعد التعديل',
                          style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          Qty(_projectedStockMilli).format(widget.unitName),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: _projectedStockMilli < 0
                                ? BrandColors.error
                                : BrandColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // If Manual Adjustment: Direction selector (+ or -)
              if (!isDamage) ...[
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add, size: 18),
                            SizedBox(width: 4),
                            Text('إضافة رصيد (+)'),
                          ],
                        ),
                        selected: _direction == 1,
                        selectedColor: BrandColors.brandGreen.withValues(alpha: 0.15),
                        onSelected: (val) {
                          if (val) setState(() => _direction = 1);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.remove, size: 18),
                            SizedBox(width: 4),
                            Text('خصم رصيد (-)'),
                          ],
                        ),
                        selected: _direction == -1,
                        selectedColor: BrandColors.error.withValues(alpha: 0.15),
                        onSelected: (val) {
                          if (val) setState(() => _direction = -1);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // Quantity Input
              TextFormField(
                controller: _qtyController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: isDamage ? 'كمية التالف / الهالك *' : 'كمية التسوية *',
                  hintText: '0',
                  suffixText: widget.unitName,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                ),
                onChanged: (_) => setState(() {}),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'الكمية مطلوبة';
                  }
                  final qty = _tryParseQty(val.trim());
                  if (qty == null || qty.milli <= 0) {
                    return 'أدخل كمية صحيحة أكبر من الصفر';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Mandatory Reason / Note Input
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'سبب الإجراء أو الملاحظة * (إلزامي)',
                  hintText: isDamage
                      ? 'مثال: أكياس ممزقة أثناء التفريغ'
                      : 'مثال: جرد يدوي ومطابقة الدرج',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'كتابة سبب الإجراء إلزامية لحفظ الحركة بالمخزن';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Submit Button
              AppButton(
                text: isDamage ? 'تأكيد تسجيل التالف' : 'تأكيد تسوية الرصيد',
                isLoading: _isSubmitting,
                variant: isDamage ? AppButtonVariant.danger : AppButtonVariant.primary,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
