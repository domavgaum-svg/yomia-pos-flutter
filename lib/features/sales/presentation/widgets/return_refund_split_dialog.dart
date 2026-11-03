import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/money_text.dart';

enum ReturnRefundOption {
  debtReductionFirst,
  fullCash,
  custom,
}

/// Dialog allowing the cashier/manager to choose the refund split between reducing
/// customer debt and paying cash refund per docs/03 §7.
class ReturnRefundSplitDialog extends StatefulWidget {
  const ReturnRefundSplitDialog({
    required this.customer,
    required this.currentDebt,
    required this.totalRefund,
    super.key,
  });

  final Customer customer;
  final Money currentDebt;
  final Money totalRefund;

  /// Shows the dialog and returns the chosen cash refund in piasters, or `null` if cancelled.
  static Future<int?> show(
    BuildContext context, {
    required Customer customer,
    required Money currentDebt,
    required Money totalRefund,
  }) {
    return showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ReturnRefundSplitDialog(
        customer: customer,
        currentDebt: currentDebt,
        totalRefund: totalRefund,
      ),
    );
  }

  @override
  State<ReturnRefundSplitDialog> createState() => _ReturnRefundSplitDialogState();
}

class _ReturnRefundSplitDialogState extends State<ReturnRefundSplitDialog> {
  ReturnRefundOption _option = ReturnRefundOption.debtReductionFirst;
  final _customCashController = TextEditingController();
  String? _customError;

  @override
  void initState() {
    super.initState();
    final defaultDebtReduction = widget.totalRefund < widget.currentDebt
        ? widget.totalRefund
        : widget.currentDebt;
    final defaultCash = widget.totalRefund - defaultDebtReduction;
    _customCashController.text = (defaultCash.piasters / 100).toStringAsFixed(2);
  }

  @override
  void dispose() {
    _customCashController.dispose();
    super.dispose();
  }

  int get _maxDebtReductionPiasters {
    return widget.totalRefund.piasters < widget.currentDebt.piasters
        ? widget.totalRefund.piasters
        : widget.currentDebt.piasters;
  }

  int _calculateCashRefund() {
    switch (_option) {
      case ReturnRefundOption.debtReductionFirst:
        return widget.totalRefund.piasters - _maxDebtReductionPiasters;
      case ReturnRefundOption.fullCash:
        return widget.totalRefund.piasters;
      case ReturnRefundOption.custom:
        final text = _customCashController.text.trim();
        final pounds = double.tryParse(text) ?? 0.0;
        return (pounds * 100).round();
    }
  }

  void _onConfirm() {
    final cashRefund = _calculateCashRefund();
    final debtReduction = widget.totalRefund.piasters - cashRefund;

    if (cashRefund < 0 || cashRefund > widget.totalRefund.piasters) {
      setState(() => _customError = 'المبلغ النقدي يجب أن يكون بين 0 وإجمالي المرتجع');
      return;
    }

    if (debtReduction > _maxDebtReductionPiasters) {
      setState(() => _customError =
          'تخفيض المديونية لا يمكن أن يتجاوز دين العميل (${widget.currentDebt.format()})');
      return;
    }

    Navigator.of(context).pop(cashRefund);
  }

  @override
  Widget build(BuildContext context) {
    final cashRefundPiasters = _calculateCashRefund();
    final debtReductionPiasters = widget.totalRefund.piasters - cashRefundPiasters;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
      ),
      title: const Row(
        children: [
          Icon(Icons.call_split_outlined, color: BrandColors.primary, size: 24),
          SizedBox(width: 8),
          Text(
            'توزيع مستحقات المرتجع',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: BrandColors.ink,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Customer & Debt Info Box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandColors.paper,
                borderRadius: BorderRadius.circular(BrandRadii.input),
                border: Border.all(color: BrandColors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('العميل:', style: TextStyle(color: BrandColors.onSurfaceVariant)),
                      Text(
                        widget.customer.name,
                        style: const TextStyle(fontWeight: FontWeight.bold, color: BrandColors.ink),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('المديونية الحالية (عليه):',
                          style: TextStyle(color: BrandColors.onSurfaceVariant)),
                      Text(
                        widget.currentDebt.format(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: BrandColors.error,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('إجمالي قيمة المرتجع:',
                          style: TextStyle(fontWeight: FontWeight.bold, color: BrandColors.ink)),
                      MoneyText(
                        piasters: widget.totalRefund.piasters,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: BrandColors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Options List
            const Text(
              'طريقة الاسترداد للعميل:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: BrandColors.ink),
            ),
            const SizedBox(height: 8),

            _buildOptionTile(
              option: ReturnRefundOption.debtReductionFirst,
              title: 'تخفيض المديونية أولاً (الموصى به)',
              subtitle:
                  'خصم ${Money(_maxDebtReductionPiasters).format()} من الدين، واسترداد ${Money(widget.totalRefund.piasters - _maxDebtReductionPiasters).format()} نقدًا',
              icon: Icons.account_balance_wallet_outlined,
            ),
            const SizedBox(height: 8),

            _buildOptionTile(
              option: ReturnRefundOption.fullCash,
              title: 'استرداد نقدي كامل',
              subtitle:
                  'رد كامل المبلغ (${widget.totalRefund.format()}) كاش للعميل دون تعديل مديونيته',
              icon: Icons.payments_outlined,
            ),
            const SizedBox(height: 8),

            _buildOptionTile(
              option: ReturnRefundOption.custom,
              title: 'تخصيص يدوي',
              subtitle: 'تحديد المبلغ النقدي المسترد يدوياً وباقي القيمة يُخصم من الدين',
              icon: Icons.tune_outlined,
            ),

            if (_option == ReturnRefundOption.custom) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: TextField(
                  controller: _customCashController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'المبلغ النقدي المسترد (ج.م)',
                    suffixText: 'ج.م',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onChanged: (_) => setState(() => _customError = null),
                ),
              ),
            ],

            if (_customError != null) ...[
              const SizedBox(height: 6),
              Text(
                _customError!,
                style: const TextStyle(color: BrandColors.error, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],

            const SizedBox(height: 12),

            // Summary calculation box
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: BrandColors.primaryContainer.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(BrandRadii.input),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('تخفيض من دين العميل:', style: TextStyle(fontSize: 12)),
                      Text(
                        Money(debtReductionPiasters).format(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.brandGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('استرداد نقدي مسلّم للعميل:', style: TextStyle(fontSize: 12)),
                      Text(
                        Money(cashRefundPiasters).format(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('إلغاء'),
        ),
        SizedBox(
          width: 140,
          child: AppButton(
            text: 'تأكيد المرتجع',
            onPressed: _onConfirm,
          ),
        ),
      ],
    );
  }

  Widget _buildOptionTile({
    required ReturnRefundOption option,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _option == option;
    return InkWell(
      onTap: () => setState(() {
        _option = option;
        _customError = null;
      }),
      borderRadius: BorderRadius.circular(BrandRadii.input),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? BrandColors.primaryContainer.withValues(alpha: 0.3)
              : BrandColors.paper,
          borderRadius: BorderRadius.circular(BrandRadii.input),
          border: Border.all(
            color: isSelected ? BrandColors.primary : BrandColors.outlineVariant,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? BrandColors.primary : BrandColors.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? BrandColors.primary : BrandColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: BrandColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle, size: 18, color: BrandColors.primary),
          ],
        ),
      ),
    );
  }
}
