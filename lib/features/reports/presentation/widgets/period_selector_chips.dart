import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/report_providers.dart';
import '../../domain/models/report_models.dart';

class PeriodSelectorChips extends ConsumerWidget {
  const PeriodSelectorChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedType = ref.watch(selectedReportPeriodTypeProvider);
    final l10n = AppLocalizations.of(context)!;

    final periods = [
      (ReportPeriodType.today, l10n.dashboardPeriodToday),
      (ReportPeriodType.yesterday, l10n.dashboardPeriodYesterday),
      (ReportPeriodType.thisWeek, l10n.dashboardPeriodThisWeek),
      (ReportPeriodType.thisMonth, l10n.dashboardPeriodThisMonth),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: BrandSpacing.md,
        vertical: BrandSpacing.sm,
      ),
      child: Row(
        children: periods.map((item) {
          final isSelected = selectedType == item.$1;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: BrandSpacing.sm),
            child: ChoiceChip(
              label: Text(
                item.$2,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 13,
                  color: isSelected ? Colors.white : BrandColors.ink,
                ),
              ),
              selected: isSelected,
              selectedColor: BrandColors.brandGreen,
              backgroundColor: BrandColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandRadii.pill),
                side: BorderSide(
                  color: isSelected
                      ? BrandColors.brandGreen
                      : BrandColors.outlineVariant,
                  width: 1.2,
                ),
              ),
              showCheckmark: false,
              onSelected: (selected) {
                if (selected) {
                  ref
                      .read(selectedReportPeriodTypeProvider.notifier)
                      .setType(item.$1);
                }
              },
            ),
          );
        }).toList(),
      ),
    );
  }
}
