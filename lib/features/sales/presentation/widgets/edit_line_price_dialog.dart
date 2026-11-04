import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/permission.dart';
import '../../../../core/auth/permission_service.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/settings/settings_keys.dart';
import '../../../../core/settings/settings_providers.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/supervisor_pin_dialog.dart';
import '../../data/sales_providers.dart';
import '../../domain/models/cart_line.dart';

/// Dialog allowing cashiers/managers/owners to edit unit price, line discount, quantity,
/// and note for an invoice item line.
///
/// If a cashier edits unit price or exceeds their cashier discount cap,
/// a supervisor PIN verification dialog is triggered before changes are applied.
class EditLinePriceDialog extends ConsumerStatefulWidget {
  const EditLinePriceDialog({
    required this.line,
    super.key,
  });

  final CartLine line;

  static Future<void> show(BuildContext context, {required CartLine line}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => EditLinePriceDialog(line: line),
    );
  }

  @override
  ConsumerState<EditLinePriceDialog> createState() => _EditLinePriceDialogState();
}

class _EditLinePriceDialogState extends ConsumerState<EditLinePriceDialog> {
  late final TextEditingController _priceController;
  late final TextEditingController _discountController;
  late final TextEditingController _qtyController;
  late final TextEditingController _noteController;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _priceController = TextEditingController(text: widget.line.unitPrice.formatPounds());
    _discountController = TextEditingController(
      text: widget.line.lineDiscount.piasters > 0
          ? widget.line.lineDiscount.formatPounds()
          : '0',
    );
    _qtyController = TextEditingController(text: widget.line.qty.format());
    _noteController = TextEditingController(text: widget.line.note ?? '');
  }

  @override
  void dispose() {
    _priceController.dispose();
    _discountController.dispose();
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Money? _parseMoney(String text) {
    try {
      return Money.fromInput(text);
    } catch (_) {
      return null;
    }
  }

  Qty? _parseQty(String text) {
    try {
      return Qty.fromInput(text);
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleSave() async {
    setState(() => _errorMessage = null);

    final newPrice = _parseMoney(_priceController.text);
    if (newPrice == null) {
      setState(() => _errorMessage = 'يرجى إدخال سعر صحيح');
      return;
    }

    final newDiscount = _parseMoney(_discountController.text) ?? const Money.zero();
    final newQty = _parseQty(_qtyController.text);
    if (newQty == null || newQty.milli <= 0) {
      setState(() => _errorMessage = 'يرجى إدخال كمية صحيحة أكبر من الصفر');
      return;
    }

    final rawTotal = newPrice.mulQty(newQty);
    if (newDiscount > rawTotal) {
      setState(() => _errorMessage = 'الخصم لا يمكن أن يتجاوز إجمالي الصنف');
      return;
    }

    final currentUser = ref.read(currentUserProvider);
    final role = currentUser != null ? UserRole.fromValue(currentUser.role) : UserRole.cashier;
    final permissionService = const PermissionService();

    // 1. Check unit price override permission
    final priceChanged = newPrice != widget.line.unitPrice;
    if (priceChanged) {
      final canEditPrice = permissionService.hasPermission(
        role: role,
        permission: Permission.editUnitPriceSale,
      );

      if (!canEditPrice) {
        if (!mounted) return;
        final approver = await SupervisorPinDialog.show(
          context,
          title: 'موافقة المشرف مطلوبة',
          message: 'تعديل سعر الصنف يتطلب موافقة المشرف أو المدير. يرجى إدخال الرقم السري.',
        );

        if (approver == null) {
          setState(() => _errorMessage = 'يلزم موافقة المشرف لتعديل سعر الصنف');
          return;
        }
      }
    }

    // 2. Check cashier discount cap if cashier
    final discountChanged = newDiscount != widget.line.lineDiscount;
    if (discountChanged && newDiscount.piasters > 0) {
      final settingsRepo = ref.read(settingsRepositoryProvider);
      final maxCashierDiscountPct = settingsRepo.getInt(
        SettingsKeys.maxCashierDiscountPct,
        defaultValue: 5,
      );

      final canUnlimitedDiscount = permissionService.hasPermission(
        role: role,
        permission: Permission.applyDiscountUnlimited,
      );

      if (!canUnlimitedDiscount) {
        final maxAllowedPiasters = Money.roundDiv(rawTotal.piasters * maxCashierDiscountPct, 100);
        if (newDiscount.piasters > maxAllowedPiasters) {
          if (!mounted) return;
          final approver = await SupervisorPinDialog.show(
            context,
            title: 'تجاوز حد الخصم',
            message: 'الخصم المطلوب يتجاوز حد الكاشير المسموح ($maxCashierDiscountPct%). يرجى إدخال الرقم السري للمشرف للموافقة.',
          );

          if (approver == null) {
            setState(() => _errorMessage = 'يلزم موافقة المشرف لتجاوز حد الخصم المسموح');
            return;
          }
        }
      }
    }

    // Apply updates to cart notifier
    final cartNotifier = ref.read(cartNotifierProvider.notifier);
    final noteText = _noteController.text.trim();
    cartNotifier.updateLineDetails(
      lineId: widget.line.id,
      unitPrice: newPrice,
      lineDiscount: newDiscount,
      qty: newQty,
      note: noteText.isNotEmpty ? noteText : null,
    );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: BrandColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  const Icon(Icons.edit_note, color: BrandColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.line.productName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                'الوحدة الحالية: ${widget.line.unitName}',
                style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
              ),
              const Divider(height: 20),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: BrandColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: BrandColors.error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: BrandColors.error, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Unit price
              const Text(
                'سعر بيع الوحدة (ج.م)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.price_change_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                  hintText: '0.00',
                ),
              ),
              const SizedBox(height: 14),

              // Quantity
              const Text(
                'الكمية',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _qtyController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.numbers),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                  hintText: '1',
                ),
              ),
              const SizedBox(height: 14),

              // Line discount
              const Text(
                'خصم على الصنف (ج.م)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _discountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.discount_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                  hintText: '0.00',
                ),
              ),
              const SizedBox(height: 14),

              // Note
              const Text(
                'ملاحظات الصنف (اختياري)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _noteController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.comment_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                  hintText: 'مثال: خصم خاص لدفعة كميات',
                ),
              ),
              const SizedBox(height: 20),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.button),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('إلغاء'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      text: 'تطبيق',
                      onPressed: _handleSave,
                    ),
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
