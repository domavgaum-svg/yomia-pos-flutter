import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/models/cart_discount.dart';
import '../../domain/models/cart_totals.dart';

class CartDiscountSheet extends ConsumerStatefulWidget {
  const CartDiscountSheet({
    required this.totals,
    required this.currentDiscount,
    required this.onDiscountApplied,
    required this.onDiscountRemoved,
    super.key,
  });

  final CartTotals totals;
  final CartDiscount? currentDiscount;
  final ValueChanged<CartDiscount> onDiscountApplied;
  final VoidCallback onDiscountRemoved;

  @override
  ConsumerState<CartDiscountSheet> createState() => _CartDiscountSheetState();
}

class _CartDiscountSheetState extends ConsumerState<CartDiscountSheet> {
  late DiscountType _type;
  late final TextEditingController _valueController;
  late final TextEditingController _reasonController;
  late final TextEditingController _pinController;

  String? _error;
  bool _needsSupervisorPin = false;

  @override
  void initState() {
    super.initState();
    final d = widget.currentDiscount;
    if (d != null) {
      _type = d.type;
      _valueController = TextEditingController(
        text: d.isPercent
            ? d.percent.toString()
            : (d.amount!.pounds + (d.amount!.remainingPiasters / 100.0)).toString(),
      );
      _reasonController = TextEditingController(text: d.reason ?? '');
    } else {
      _type = DiscountType.percent;
      _valueController = TextEditingController();
      _reasonController = TextEditingController();
    }
    _pinController = TextEditingController();
    _checkCap();
  }

  @override
  void dispose() {
    _valueController.dispose();
    _reasonController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _checkCap() {
    final text = _valueController.text.trim();
    if (text.isEmpty) {
      setState(() => _needsSupervisorPin = false);
      return;
    }

    final val = double.tryParse(text);
    if (val == null || val <= 0) {
      setState(() => _needsSupervisorPin = false);
      return;
    }

    double pct = 0;
    if (_type == DiscountType.percent) {
      pct = val;
    } else {
      if (widget.totals.subtotal.piasters > 0) {
        final piasters = (val * 100).round();
        pct = (piasters / widget.totals.subtotal.piasters) * 100;
      }
    }

    setState(() {
      _needsSupervisorPin = pct > 5.0;
    });
  }

  Future<void> _apply() async {
    setState(() => _error = null);
    final text = _valueController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'يرجى إدخال قيمة الخصم');
      return;
    }

    final val = double.tryParse(text);
    if (val == null || val <= 0) {
      setState(() => _error = 'قيمة الخصم غير صحيحة');
      return;
    }

    int? supervisorUserId;
    if (_needsSupervisorPin) {
      final pin = _pinController.text.trim();
      if (pin.length < 4) {
        setState(() => _error = 'يرجى إدخال رمز المدير (4 أرقام على الأقل)');
        return;
      }

      final authService = ref.read(authServiceProvider);
      final supervisor = await authService.verifySupervisorPin(pin);
      if (supervisor == null) {
        setState(() => _error = 'رمز المشرف/المدير غير صحيح');
        return;
      }
      supervisorUserId = supervisor.id;
    }

    CartDiscount discount;
    if (_type == DiscountType.percent) {
      if (val > 100) {
        setState(() => _error = 'نسبة الخصم لا يمكن أن تتجاوز 100%');
        return;
      }
      discount = CartDiscount.percent(
        val,
        reason: _reasonController.text.trim().isEmpty
            ? null
            : _reasonController.text.trim(),
        managerUserId: supervisorUserId,
      );
    } else {
      final piasters = (val * 100).round();
      discount = CartDiscount.amount(
        Money(piasters),
        reason: _reasonController.text.trim().isEmpty
            ? null
            : _reasonController.text.trim(),
        managerUserId: supervisorUserId,
      );
    }

    widget.onDiscountApplied(discount);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'خصم الفاتورة',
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
            const SizedBox(height: 12),
            SegmentedButton<DiscountType>(
              segments: const [
                ButtonSegment(
                  value: DiscountType.percent,
                  label: Text('نسبة مئوية (%)'),
                  icon: Icon(Icons.percent),
                ),
                ButtonSegment(
                  value: DiscountType.amount,
                  label: Text('مبلغ بالجنيه (ج.م)'),
                  icon: Icon(Icons.attach_money),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (selected) {
                setState(() {
                  _type = selected.first;
                  _checkCap();
                });
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _valueController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: BrandColors.primary,
              ),
              decoration: InputDecoration(
                hintText: _type == DiscountType.percent ? 'مثال: 10' : 'مثال: 25.00',
                suffixText: _type == DiscountType.percent ? '%' : 'ج.م',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                ),
              ),
              onChanged: (_) => _checkCap(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonController,
              decoration: InputDecoration(
                labelText: 'سبب الخصم (اختياري)',
                hintText: 'مثال: عميل مميز، تخفيضات',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                ),
              ),
            ),
            if (_needsSupervisorPin) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandColors.brandAmber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(color: BrandColors.brandAmber),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.shield_outlined, color: BrandColors.brandAmber, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'الخصم يتجاوز صلاحية الكاشير (5%)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: BrandColors.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _pinController,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'رمز المشرف / المدير (PIN)',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.input),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(
                  color: BrandColors.error,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                if (widget.currentDiscount != null) ...[
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: BrandColors.error,
                        side: const BorderSide(color: BrandColors.error),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        widget.onDiscountRemoved();
                        Navigator.of(context).pop();
                      },
                      child: const Text('إلغاء الخصم'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: AppButton(
                    text: 'تطبيق الخصم',
                    onPressed: _apply,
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
