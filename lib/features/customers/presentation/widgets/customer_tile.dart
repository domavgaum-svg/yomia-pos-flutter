import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../domain/models/customer_models.dart';

class CustomerTile extends StatelessWidget {
  const CustomerTile({
    super.key,
    required this.customerWithBalance,
    required this.onTap,
    this.onPay,
  });

  final CustomerWithBalance customerWithBalance;
  final VoidCallback onTap;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final customer = customerWithBalance.customer;
    final balance = customerWithBalance.balance;
    final limit = customerWithBalance.creditLimit;
    final isOverLimit = customerWithBalance.isOverLimit;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: BorderSide(
          color: customer.isActive
              ? BrandColors.outlineVariant.withValues(alpha: 0.6)
              : BrandColors.outline.withValues(alpha: 0.3),
        ),
      ),
      color: customer.isActive ? BrandColors.surface : BrandColors.paper,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar with initial
              CircleAvatar(
                radius: 22,
                backgroundColor: customer.isActive
                    ? BrandColors.primaryContainer
                    : BrandColors.outlineVariant,
                child: Text(
                  customer.name.trim().isNotEmpty
                      ? customer.name.trim().characters.first
                      : 'ع',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: customer.isActive
                        ? BrandColors.onPrimaryContainer
                        : BrandColors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Customer details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            customer.name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: customer.isActive
                                  ? BrandColors.ink
                                  : BrandColors.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!customer.isActive) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: BrandColors.outlineVariant,
                              borderRadius: BorderRadius.circular(BrandRadii.pill),
                            ),
                            child: const Text(
                              'غير نشط',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (customer.phone != null && customer.phone!.isNotEmpty) ...[
                          const Icon(
                            Icons.phone_outlined,
                            size: 13,
                            color: BrandColors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            customer.phone!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        if (limit != null) ...[
                          Text(
                            'الحد: ${limit.format()}',
                            style: TextStyle(
                              fontSize: 11,
                              color: isOverLimit
                                  ? BrandColors.warning
                                  : BrandColors.onSurfaceVariant,
                              fontWeight:
                                  isOverLimit ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Balance badge
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _BalanceBadge(balance: balance),
                  if (isOverLimit) ...[
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: BrandColors.warningContainer,
                        borderRadius: BorderRadius.circular(BrandRadii.pill),
                        border: Border.all(
                          color: BrandColors.warning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Text(
                        'تجاوز الحد',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.warning,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (onPay != null && balance.isPositive) ...[
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.payments_outlined, color: BrandColors.primary),
                  tooltip: 'سداد مديونية',
                  visualDensity: VisualDensity.compact,
                  onPressed: onPay,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BalanceBadge extends StatelessWidget {
  const _BalanceBadge({required this.balance});

  final Money balance;

  @override
  Widget build(BuildContext context) {
    if (balance.isZero) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: BrandColors.paper,
          borderRadius: BorderRadius.circular(BrandRadii.pill),
          border: Border.all(color: BrandColors.outlineVariant),
        ),
        child: const Text(
          'خالص (0.00)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: BrandColors.onSurfaceVariant,
          ),
        ),
      );
    }

    if (balance.isPositive) {
      // Customer owes money (عليه)
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: BrandColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(BrandRadii.pill),
          border: Border.all(
            color: BrandColors.error.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          'عليه ${balance.format()}',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: BrandColors.error,
          ),
        ),
      );
    }

    // Customer has credit / overpaid (له)
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: BrandColors.successContainer,
        borderRadius: BorderRadius.circular(BrandRadii.pill),
        border: Border.all(
          color: BrandColors.success.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        'له ${balance.abs().format()}',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: BrandColors.success,
        ),
      ),
    );
  }
}
