import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../shifts/data/shift_providers.dart';
import '../../data/customer_providers.dart';
import '../../domain/models/customer_models.dart';
import 'payment_success_dialog.dart';

/// Modal sheet for recording customer debt payments (سداد حساب عميل).
class CustomerPaymentSheet extends ConsumerStatefulWidget {
  const CustomerPaymentSheet({
    super.key,
    required this.customer,
  });

  final CustomerWithBalance customer;

  static Future<void> show(
    BuildContext context, {
    required CustomerWithBalance customer,
  }) {
    return showAppSheet<void>(
      context: context,
      builder: (_) => CustomerPaymentSheet(customer: customer),
    );
  }

  @override
  ConsumerState<CustomerPaymentSheet> createState() => _CustomerPaymentSheetState();
}

class _CustomerPaymentSheetState extends ConsumerState<CustomerPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  bool _isSubmitting = false;
  Money? _parsedAmount;

  @override
  void initState() {
    super.initState();
    _amountController.addListener(_onAmountChanged);

    // If customer has debt, pre-fill full balance or allow user to easily tap
    if (widget.customer.balance.isPositive) {
      // Don't auto-fill aggressively, but leave controller empty with quick chip available
    }
  }

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onAmountChanged() {
    final text = _amountController.text.trim();
    if (text.isEmpty) {
      if (_parsedAmount != null) setState(() => _parsedAmount = null);
      return;
    }

    try {
      final parsed = Money.fromInput(text);
      if (parsed.piasters >= 0 && parsed != _parsedAmount) {
        setState(() => _parsedAmount = parsed);
      }
    } catch (_) {
      if (_parsedAmount != null) setState(() => _parsedAmount = null);
    }
  }

  void _setAmount(Money money) {
    _amountController.text = (money.piasters / 100).toStringAsFixed(2);
  }

  void _addAmount(Money addend) {
    final current = _parsedAmount ?? const Money.zero();
    _setAmount(current + addend);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final openShift = ref.read(openShiftStreamProvider).value;
    if (openShift == null || openShift.status != 'open') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد وردية مفتوحة لتسجيل واستلام النقدية'),
          backgroundColor: BrandColors.error,
        ),
      );
      return;
    }

    final currentUser = ref.read(currentUserProvider);
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى تسجيل الدخول أولاً'),
          backgroundColor: BrandColors.error,
        ),
      );
      return;
    }

    final amount = _parsedAmount;
    if (amount == null || !amount.isPositive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إدخال مبلغ سداد صحيح أكبر من الصفر'),
          backgroundColor: BrandColors.error,
        ),
      );
      return;
    }

    final currentDebt = widget.customer.balance;

    // Over-payment confirmation
    if (currentDebt.isNegative || amount > currentDebt) {
      final excess = currentDebt.isPositive
          ? amount - currentDebt
          : amount + currentDebt.abs();

      final confirmed = await ConfirmDialog.show(
        context,
        title: 'تأكيد سداد زائد',
        message: currentDebt.isPositive
            ? 'المبلغ المدفوع (${amount.format()}) أكبر من المديونية الحالية (${currentDebt.format()}).\nسيصبح حساب العميل دائناً بمبلغ ${excess.format()} (له في ذمة المحل).\n\nهل تريد تأكيد الاستلام؟'
            : 'العميل لديه رصيد دائن حالياً (${currentDebt.abs().format()}).\nتسجيل سداد جديد (${amount.format()}) سيزيد رصيده الدائن إلى ${excess.format()}.\n\nهل تريد تأكيد الاستلام؟',
        confirmLabel: 'تأكيد واستلام',
        cancelLabel: 'تعديل المبلغ',
      );

      if (confirmed != true) return;
    }

    setState(() => _isSubmitting = true);

    try {
      final result = await ref.read(ledgerServiceProvider).recordPayment(
            customerId: widget.customer.id,
            amount: amount,
            shiftId: openShift.id,
            operator: currentUser,
            note: _noteController.text.trim().isNotEmpty
                ? _noteController.text.trim()
                : 'سداد نقدي',
          );

      // Invalidate customer providers so balances update immediately
      ref.invalidate(customerRepositoryProvider);
      ref.invalidate(customersStreamProvider);
      ref.invalidate(activeShiftSummaryProvider);

      if (mounted) {
        Navigator.of(context).pop(); // Close payment sheet
        // Show success and receipt print dialog
        await PaymentSuccessDialog.show(context, payment: result);
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: BrandColors.error),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ: $e'), backgroundColor: BrandColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final openShiftAsync = ref.watch(openShiftStreamProvider);
    final openShift = openShiftAsync.value;
    final hasOpenShift = openShift != null && openShift.status == 'open';

    final c = widget.customer;
    final balance = c.balance;
    final enteredAmount = _parsedAmount;

    // Projected balance calculation
    Money? projectedBalance;
    if (enteredAmount != null && enteredAmount.isPositive) {
      projectedBalance = balance - enteredAmount;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('سداد حساب عميل', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          children: [
            // Customer Header Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandColors.paper,
                borderRadius: BorderRadius.circular(BrandRadii.card),
                border: Border.all(color: BrandColors.outlineVariant),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: BrandColors.primaryContainer,
                    child: Text(
                      c.name.isNotEmpty ? c.name[0] : 'ع',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: BrandColors.ink,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (c.phone != null && c.phone!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            c.phone!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'الرصيد الحالي:',
                        style: TextStyle(
                          fontSize: 11,
                          color: BrandColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        balance.isPositive
                            ? 'عليه ${balance.format()}'
                            : balance.isNegative
                                ? 'له ${balance.abs().format()}'
                                : '0.00 ج.م',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: balance.isPositive
                              ? BrandColors.error
                              : balance.isNegative
                                  ? BrandColors.success
                                  : BrandColors.ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Shift Guard Warning (if closed)
            if (!hasOpenShift) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandColors.warningContainer,
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                  border: Border.all(
                    color: BrandColors.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: BrandColors.warning),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'لا توجد وردية مفتوحة لتسجيل السداد النقدية في الدرج. يرجى فتح الوردية أولاً.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Amount Input
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: hasOpenShift,
              decoration: InputDecoration(
                labelText: 'مبلغ السداد المستلم (ج.م) *',
                hintText: '0.00',
                prefixIcon: const Icon(Icons.payments_outlined),
                suffixText: 'ج.م',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'يرجى إدخال مبلغ السداد';
                }
                try {
                  final money = Money.fromInput(value.trim());
                  if (!money.isPositive) {
                    return 'المبلغ يجب أن يكون أكبر من الصفر';
                  }
                } catch (_) {
                  return 'صيغة المبلغ غير صحيحة';
                }
                return null;
              },
            ),

            const SizedBox(height: 12),

            // Quick Chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (balance.isPositive)
                  ActionChip(
                    avatar: const Icon(Icons.check, size: 14),
                    label: Text('سداد كامل الحساب (${balance.format()})'),
                    backgroundColor: BrandColors.primaryContainer.withValues(alpha: 0.4),
                    onPressed: () => _setAmount(balance),
                  ),
                if (balance.isPositive && balance.piasters >= 10000)
                  ActionChip(
                    label: const Text('نصف الحساب'),
                    onPressed: () {
                      final half = Money(balance.piasters ~/ 2);
                      _setAmount(half);
                    },
                  ),
                ActionChip(
                  label: const Text('+50 ج.م'),
                  onPressed: () => _addAmount(Money.fromPounds(50)),
                ),
                ActionChip(
                  label: const Text('+100 ج.م'),
                  onPressed: () => _addAmount(Money.fromPounds(100)),
                ),
                ActionChip(
                  label: const Text('+200 ج.م'),
                  onPressed: () => _addAmount(Money.fromPounds(200)),
                ),
                ActionChip(
                  label: const Text('+500 ج.م'),
                  onPressed: () => _addAmount(Money.fromPounds(500)),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Live Projected Balance Card
            if (projectedBalance != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: projectedBalance.isNegative
                      ? BrandColors.warningContainer.withValues(alpha: 0.3)
                      : projectedBalance.isZero
                          ? BrandColors.successContainer.withValues(alpha: 0.4)
                          : BrandColors.paper,
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                  border: Border.all(
                    color: projectedBalance.isNegative
                        ? BrandColors.warning.withValues(alpha: 0.4)
                        : projectedBalance.isZero
                            ? BrandColors.success.withValues(alpha: 0.4)
                            : BrandColors.outlineVariant,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      projectedBalance.isNegative
                          ? 'تنبيه: سيصبح العميل دائناً (له):'
                          : projectedBalance.isZero
                              ? 'الرصيد بعد السداد (مسوّى):'
                              : 'المتبقي على العميل بعد السداد:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: projectedBalance.isNegative
                            ? BrandColors.warning
                            : projectedBalance.isZero
                                ? BrandColors.success
                                : BrandColors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      projectedBalance.isPositive
                          ? 'عليه ${projectedBalance.format()}'
                          : projectedBalance.isNegative
                              ? 'له ${projectedBalance.abs().format()}'
                              : '0.00 ج.م',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: projectedBalance.isPositive
                            ? BrandColors.error
                            : projectedBalance.isNegative
                                ? BrandColors.warning
                                : BrandColors.success,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Note Input
            TextFormField(
              controller: _noteController,
              decoration: InputDecoration(
                labelText: 'ملاحظة / بيان السند (اختياري)',
                hintText: 'سداد نقدي',
                prefixIcon: const Icon(Icons.notes_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Submit Button
            AppButton(
              onPressed: hasOpenShift && !_isSubmitting ? _submit : null,
              isLoading: _isSubmitting,
              text: enteredAmount != null && enteredAmount.isPositive
                  ? 'تأكيد واستلام ${enteredAmount.format()}'
                  : 'تأكيد واستلام النقدية',
              icon: Icons.check_circle_outline,
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
