import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../l10n/app_localizations.dart';

class BackupReminderBanner extends StatelessWidget {
  const BackupReminderBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: BrandSpacing.md,
        vertical: BrandSpacing.xs,
      ),
      padding: const EdgeInsets.all(BrandSpacing.md),
      decoration: BoxDecoration(
        color: BrandColors.warningContainer,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(
          color: BrandColors.warning.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(BrandSpacing.xs),
            decoration: BoxDecoration(
              color: BrandColors.warning.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.backup_outlined,
              size: 22,
              color: BrandColors.warning,
            ),
          ),
          const SizedBox(width: BrandSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.backupReminderBanner,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: BrandColors.onWarningContainer,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: BrandSpacing.xs),
          TextButton(
            onPressed: () {
              // Navigate to more/settings screen
              context.go('/more');
            },
            style: TextButton.styleFrom(
              backgroundColor: BrandColors.brandAmber,
              foregroundColor: BrandColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandRadii.pill),
              ),
              textStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.backupNowCta),
          ),
        ],
      ),
    );
  }
}
