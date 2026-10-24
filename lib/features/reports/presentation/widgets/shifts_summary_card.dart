import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/models/report_models.dart';

class ShiftsSummaryCard extends StatelessWidget {
  const ShiftsSummaryCard({
    super.key,
    required this.shifts,
  });

  final List<ShiftReportItem> shifts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: BrandSpacing.md),
      padding: const EdgeInsets.all(BrandSpacing.md),
      decoration: BoxDecoration(
        color: BrandColors.card,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(
          color: BrandColors.outlineVariant,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(BrandSpacing.xs),
                decoration: BoxDecoration(
                  color: BrandColors.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: const Icon(
                  Icons.schedule,
                  size: 20,
                  color: BrandColors.brandGreen,
                ),
              ),
              const SizedBox(width: BrandSpacing.sm),
              Text(
                l10n.periodShifts,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: BrandColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: BrandSpacing.md),
          if (shifts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: BrandSpacing.md),
              child: Center(
                child: Text(
                  l10n.noShiftsInPeriod,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    color: BrandColors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: shifts.length,
              separatorBuilder: (context, index) => const Divider(
                height: 16,
                color: BrandColors.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final shift = shifts[index];
                final isOpen = shift.status == 'open';

                // Format difference string & color
                String diffLabel = l10n.shiftDifferenceExact;
                Color diffColor = BrandColors.success;
                if (shift.difference != null && shift.difference!.piasters != 0) {
                  final diffPiasters = shift.difference!.piasters;
                  if (diffPiasters < 0) {
                    diffLabel = l10n.shiftDifferenceShortage(
                      shift.difference!.abs().formatPounds(),
                    );
                    diffColor = BrandColors.error;
                  } else {
                    diffLabel = l10n.shiftDifferenceSurplus(
                      shift.difference!.formatPounds(),
                    );
                    diffColor = BrandColors.brandAmber;
                  }
                }

                return Row(
                  children: [
                    // Shift ID chip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isOpen
                            ? BrandColors.successContainer
                            : BrandColors.outlineVariant.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(BrandRadii.pill),
                      ),
                      child: Text(
                        '#${shift.shiftId}',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isOpen
                              ? BrandColors.onSuccessContainer
                              : BrandColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: BrandSpacing.sm),
                    // Opener & status
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.shiftOpenedBy(shift.openerName),
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: BrandColors.ink,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            isOpen
                                ? l10n.shiftStatusOpen
                                : '${l10n.shiftStatusClosed} • $diffLabel',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11,
                              color: isOpen ? BrandColors.success : diffColor,
                              fontWeight: isOpen
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Total Sales
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        MoneyText(
                          piasters: shift.salesTotal.piasters,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: BrandColors.ink,
                          ),
                        ),
                        Text(
                          '${shift.openedAt.toLocal().hour.toString().padLeft(2, '0')}:${shift.openedAt.toLocal().minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 10,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
