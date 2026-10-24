import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../shifts/data/shift_providers.dart';
import 'kpi_card.dart';

class CashierShiftView extends ConsumerWidget {
  const CashierShiftView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final openShiftAsync = ref.watch(openShiftStreamProvider);
    final summaryAsync = ref.watch(activeShiftSummaryProvider);

    return openShiftAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(BrandSpacing.xl),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (err, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(BrandSpacing.md),
          child: Text(
            'حدث خطأ: $err',
            style: const TextStyle(
              fontFamily: 'Cairo',
              color: BrandColors.error,
            ),
          ),
        ),
      ),
      data: (shift) {
        if (shift == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: BrandSpacing.md,
              vertical: BrandSpacing.xl,
            ),
            child: EmptyState(
              icon: Icons.lock_clock_outlined,
              title: l10n.myShiftNoActive,
              description: 'يمكنك فتح وردية جديدة لبدء تسجيل المبيعات وحركة الدرج',
              actionLabel: l10n.myShiftOpenCta,
              onActionPressed: () => context.go('/shift'),
            ),
          );
        }

        final summary = summaryAsync.value;
        final expectedCash = summary != null
            ? Money(summary.expectedCash)
            : Money(shift.openingCash);
        final salesCash = summary != null
            ? Money(summary.cashSalesTotal)
            : const Money(0);
        final outgoing = summary != null
            ? Money(summary.outgoingTotal)
            : const Money(0);
        final opening = Money(shift.openingCash);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: BrandSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Shift active banner
              Container(
                padding: const EdgeInsets.all(BrandSpacing.md),
                decoration: BoxDecoration(
                  color: BrandColors.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  border: Border.all(
                    color: BrandColors.brandGreen.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: BrandColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: BrandSpacing.xs),
                            Text(
                              'وردية #${shift.id} نشطة',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: BrandColors.brandGreen,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'بدأت: ${shift.openedAt.toLocal().hour.toString().padLeft(2, '0')}:${shift.openedAt.toLocal().minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: BrandSpacing.md),
                    Text(
                      l10n.myShiftExpectedCash,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        color: BrandColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: BrandSpacing.xs),
                    MoneyText(
                      piasters: expectedCash.piasters,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: BrandColors.brandGreen,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BrandSpacing.md),
              // Cashier shift KPIs
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: BrandSpacing.sm,
                crossAxisSpacing: BrandSpacing.sm,
                childAspectRatio: 1.55,
                children: [
                  KpiCard(
                    title: l10n.myShiftSales,
                    icon: Icons.point_of_sale,
                    moneyValue: salesCash,
                    accentColor: BrandColors.brandGreen,
                  ),
                  KpiCard(
                    title: 'العهدة الافتتاحية',
                    icon: Icons.wallet,
                    moneyValue: opening,
                    accentColor: BrandColors.ink,
                  ),
                  KpiCard(
                    title: 'الحركات الخارجة',
                    icon: Icons.money_off,
                    moneyValue: outgoing,
                    accentColor: BrandColors.warning,
                  ),
                  KpiCard(
                    title: 'الإيداعات بالدرج',
                    icon: Icons.add_circle_outline,
                    moneyValue: summary != null
                        ? Money(summary.depositsTotal)
                        : const Money(0),
                    accentColor: BrandColors.info,
                  ),
                ],
              ),
              const SizedBox(height: BrandSpacing.lg),
              // Shift action button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => context.go('/shift'),
                  icon: const Icon(Icons.settings_suggest_outlined),
                  label: const Text(
                    'تفاصيل الوردية والحركات النقدية',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BrandColors.brandGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.button),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
