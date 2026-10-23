import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/shift_providers.dart';
import 'z_report_sheet.dart';

/// List of closed historical shifts on this device.
class PastShiftsView extends ConsumerWidget {
  const PastShiftsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final closedShiftsAsync = ref.watch(closedShiftsStreamProvider);

    return closedShiftsAsync.when(
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
      error: (e, _) => Center(child: Text('حدث خطأ أثناء تحميل السجل: $e')),
      data: (shifts) {
        if (shifts.isEmpty) {
          return const EmptyState(
            title: 'لا توجد ورديات سابقة',
            description: 'ستظهر هنا جميع الورديات المغلقة وتقارير الدرج الخاصة بها.',
            icon: Icons.history_toggle_off,
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: shifts.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final shift = shifts[index];
            final diff = shift.difference ?? 0;
            final isMatched = diff == 0;
            final isShortage = diff < 0;

            return Card(
              elevation: 0,
              color: BrandColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandRadii.card),
                side: const BorderSide(color: BrandColors.outlineVariant),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'وردية رقم #${shift.id}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isMatched
                            ? BrandColors.success.withValues(alpha: 0.1)
                            : isShortage
                                ? BrandColors.error.withValues(alpha: 0.1)
                                : BrandColors.brandAmber.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isMatched
                            ? 'متطابق'
                            : isShortage
                                ? 'عجز: ${Money(diff.abs()).format()}'
                                : 'زيادة: ${Money(diff.abs()).format()}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isMatched
                              ? BrandColors.success
                              : isShortage
                                  ? BrandColors.error
                                  : BrandColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Text(
                      'المحصي في الدرج: ${Money(shift.countedCash ?? 0).format()} (المتوقع: ${Money(shift.expectedCash ?? 0).format()})',
                      style: const TextStyle(color: BrandColors.ink, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'أُغلقت في: ${_formatDate(shift.closedAt)}',
                      style: const TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 12),
                    ),
                  ],
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: BrandColors.onSurfaceVariant),
                onTap: () => ZReportSheet.show(context, shift),
              ),
            );
          },
        );
      },
    );
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'غير محدد';
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.year}/${local.month}/${local.day} $h:$m';
  }
}
