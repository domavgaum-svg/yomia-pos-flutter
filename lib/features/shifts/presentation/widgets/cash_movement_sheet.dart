import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/shift_providers.dart';
import '../../domain/models/shift_models.dart';

/// Bottom sheet for recording cash movements (expense, withdrawal, deposit, supplier payment).
class CashMovementSheet extends ConsumerStatefulWidget {
  const CashMovementSheet({
    required this.shiftId,
    super.key,
  });

  final int shiftId;

  static Future<void> show(BuildContext context, int shiftId) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: CashMovementSheet(shiftId: shiftId),
      ),
    );
  }

  @override
  ConsumerState<CashMovementSheet> createState() => _CashMovementSheetState();
}

class _CashMovementSheetState extends ConsumerState<CashMovementSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();

  CashMovementType _selectedType = CashMovementType.expense;
  bool _isSaving = false;
  String? _error;

  static const _quickReasons = [
    'نظافة',
    'شاي وضيافة',
    'فاتورة كهرباء / إنترنت',
    'إيداع فكة للدرج',
    'سداد مورد نقدي',
    'مسحوبات شخصية',
  ];

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      setState(() => _error = 'يجب تسجيل الدخول أولاً');
      return;
    }

    Money money;
    try {
      money = Money.fromInput(_amountController.text.trim());
      if (money.piasters <= 0) {
        setState(() => _error = 'المبلغ يجب أن يكون أكبر من صفر');
        return;
      }
    } catch (_) {
      setState(() => _error = 'صيغة المبلغ غير صحيحة');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      final shiftService = ref.read(shiftServiceProvider);
      await shiftService.recordCashMovement(
        shiftId: widget.shiftId,
        userId: currentUser.id,
        userRole: UserRole.fromValue(currentUser.role),
        type: _selectedType,
        amount: money.piasters,
        reason: _reasonController.text.trim(),
      );

      // Invalidate active movements and summary providers
      ref.invalidate(activeShiftMovementsProvider);
      ref.invalidate(activeShiftSummaryProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تسجيل الحركة النقدية بنجاح'),
            backgroundColor: BrandColors.success,
          ),
        );
      }
    } on AppException catch (e) {
      setState(() {
        _error = e.message;
        _isSaving = false;
      });
    } catch (e) {
      setState(() {
        _error = 'حدث خطأ: $e';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BrandColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'تسجيل حركة نقدية في الدرج',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.ink,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Movement Type Selector
              SegmentedButton<CashMovementType>(
                segments: const [
                  ButtonSegment(
                    value: CashMovementType.expense,
                    label: Text('مصروف'),
                    icon: Icon(Icons.arrow_upward, size: 16, color: BrandColors.error),
                  ),
                  ButtonSegment(
                    value: CashMovementType.deposit,
                    label: Text('إيداع فكة'),
                    icon: Icon(Icons.arrow_downward, size: 16, color: BrandColors.success),
                  ),
                  ButtonSegment(
                    value: CashMovementType.withdrawal,
                    label: Text('مسحوبات'),
                    icon: Icon(Icons.money_off, size: 16),
                  ),
                  ButtonSegment(
                    value: CashMovementType.supplierPayment,
                    label: Text('سداد مورد'),
                    icon: Icon(Icons.local_shipping_outlined, size: 16),
                  ),
                ],
                selected: {_selectedType},
                onSelectionChanged: (set) {
                  setState(() => _selectedType = set.first);
                },
              ),
              const SizedBox(height: 16),

              // Amount field
              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'المبلغ (جنيه مصري) *',
                  hintText: '0.00',
                  suffixText: 'ج.م',
                  prefixIcon: Icon(
                    _selectedType.isOut ? Icons.remove_circle_outline : Icons.add_circle_outline,
                    color: _selectedType.isOut ? BrandColors.error : BrandColors.success,
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'المبلغ مطلوب';
                  try {
                    final m = Money.fromInput(val.trim());
                    if (m.piasters <= 0) return 'المبلغ يجب أن يكون أكبر من صفر';
                  } catch (_) {
                    return 'صيغة المبلغ غير صحيحة';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Reason field
              TextFormField(
                controller: _reasonController,
                decoration: InputDecoration(
                  labelText: 'السبب أو البيان *',
                  hintText: 'اكتب سبب الحركة...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.card)),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'سبب الحركة مطلوب';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Quick reason suggestions
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: _quickReasons.map((r) {
                  return ActionChip(
                    label: Text(r, style: const TextStyle(fontSize: 12)),
                    onPressed: () {
                      _reasonController.text = r;
                    },
                  );
                }).toList(),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: BrandColors.error, fontWeight: FontWeight.bold),
                ),
              ],

              const SizedBox(height: 24),
              AppButton(
                text: _isSaving ? 'جاري التسجيل...' : 'تسجيل الحركة الآن',
                onPressed: _isSaving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
