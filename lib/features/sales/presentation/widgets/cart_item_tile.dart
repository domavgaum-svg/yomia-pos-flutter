import 'package:flutter/material.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/widgets/money_text.dart';
import '../../domain/models/cart_line.dart';
import 'quantity_edit_sheet.dart';

/// Renders a single line item in the sale cart list with a quantity stepper,
/// unit badge, price, and swipe-to-delete.
class CartItemTile extends StatelessWidget {
  const CartItemTile({
    required this.line,
    required this.onIncrement,
    required this.onDecrement,
    required this.onQuantitySet,
    required this.onDelete,
    this.stockMilli,
    this.allowNegativeStock = true,
    super.key,
  });

  final CartLine line;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final ValueChanged<Qty> onQuantitySet;
  final VoidCallback onDelete;
  final int? stockMilli;
  final bool allowNegativeStock;

  bool get _isLowStock {
    if (stockMilli == null) return false;
    return line.baseQty.milli > stockMilli!;
  }

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(line.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        color: BrandColors.error,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: BrandColors.surface,
          border: Border(
            bottom: BorderSide(
              color: BrandColors.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.productName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: BrandColors.paper,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              line.unitName,
                              style: const TextStyle(
                                fontSize: 11,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          MoneyText(
                            piasters: line.unitPrice.piasters,
                            style: const TextStyle(
                              fontSize: 13,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          ),
                          if (line.lineDiscount > const Money.zero()) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: BrandColors.brandAmber.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.discount,
                                    size: 11,
                                    color: BrandColors.brandAmber,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    'خصم: ${line.lineDiscount.pounds}.${line.lineDiscount.remainingPiasters.toString().padLeft(2, '0')}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: BrandColors.brandAmber,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      piasters: line.lineTotal.piasters,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildStepper(context),
                  ],
                ),
              ],
            ),
            if (_isLowStock) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 14,
                    color: BrandColors.brandAmber,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'المتاح بالمخزن ${(stockMilli! / 1000).toStringAsFixed(1)} ${line.unitName}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: BrandColors.brandAmber,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStepper(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: BrandColors.paper,
        borderRadius: BorderRadius.circular(BrandRadii.button),
        border: Border.all(color: BrandColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepperButton(
            icon: Icons.remove,
            onPressed: onDecrement,
          ),
          InkWell(
            onTap: () => _openQuantityDialog(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              constraints: const BoxConstraints(minWidth: 38),
              alignment: Alignment.center,
              child: Text(
                line.qty.isWhole
                    ? line.qty.units.toString()
                    : (line.qty.milli / 1000).toStringAsFixed(3).replaceAll(RegExp(r'0+$'), ''),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: BrandColors.ink,
                ),
              ),
            ),
          ),
          _stepperButton(
            icon: Icons.add,
            onPressed: onIncrement,
          ),
        ],
      ),
    );
  }

  Widget _stepperButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(BrandRadii.button),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(icon, size: 16, color: BrandColors.ink),
      ),
    );
  }

  void _openQuantityDialog(BuildContext context) {
    showModalBottomSheet<Qty>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuantityEditSheet(
        initialQty: line.qty,
        unitName: line.unitName,
        onSubmitted: (qty) {
          Navigator.of(context).pop();
          onQuantitySet(qty);
        },
      ),
    );
  }
}
