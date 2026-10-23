import 'package:flutter/material.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';

/// On-screen Z-Report summary modal for a closed shift.
class ZReportSheet extends StatelessWidget {
  const ZReportSheet({
    required this.shift,
    super.key,
  });

  final Shift shift;

  static Future<void> show(BuildContext context, Shift shift) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ZReportSheet(shift: shift),
    );
  }

  @override
  Widget build(BuildContext context) {
    final difference = shift.difference ?? 0;
    final isMatched = difference == 0;
    final isShortage = difference < 0;

    return Container(
      decoration: const BoxDecoration(
        color: BrandColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: BrandColors.brandGreen.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.receipt_long, color: BrandColors.brandGreen, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تقرير الوردية (Z-Report)',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: BrandColors.ink,
                                  ),
                            ),
                            Text(
                              'وردية رقم #${shift.id} · جهاز (${shift.deviceId})',
                              style: const TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 24),

            // Timestamps card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandColors.paper,
                borderRadius: BorderRadius.circular(BrandRadii.card),
                border: Border.all(color: BrandColors.outlineVariant),
              ),
              child: Column(
                children: [
                  _buildMetaRow('تاريخ الفتح:', _formatDate(shift.openedAt)),
                  if (shift.closedAt != null) ...[
                    const SizedBox(height: 6),
                    _buildMetaRow('تاريخ الإغلاق:', _formatDate(shift.closedAt!)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Cash Breakdown Box
            const Text(
              'حركة النقدية في الدرج',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),

            _buildRow('رصيد بداية الوردية:', Money(shift.openingCash).format()),
            _buildRow('النقدية المتوقعة في الدرج:', Money(shift.expectedCash ?? 0).format(), isBold: true),
            _buildRow('النقدية الفعلية المحصاة:', Money(shift.countedCash ?? 0).format(), isBold: true),
            const Divider(),

            // Difference Banner
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isMatched
                    ? BrandColors.success.withValues(alpha: 0.1)
                    : isShortage
                        ? BrandColors.error.withValues(alpha: 0.1)
                        : BrandColors.brandAmber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(BrandRadii.card),
                border: Border.all(
                  color: isMatched
                      ? BrandColors.success
                      : isShortage
                          ? BrandColors.error
                          : BrandColors.brandAmber,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      isMatched
                          ? 'الدرج متطابق تماماً'
                          : isShortage
                              ? 'عجز في الدرج:'
                              : 'زيادة في الدرج:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isMatched
                            ? BrandColors.success
                            : isShortage
                                ? BrandColors.error
                                : BrandColors.warning,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    Money(difference.abs()).format(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: isMatched
                          ? BrandColors.success
                          : isShortage
                              ? BrandColors.error
                              : BrandColors.warning,
                    ),
                  ),
                ],
              ),
            ),

            if (shift.note != null && shift.note!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'ملاحظات الإغلاق: ${shift.note}',
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  color: BrandColors.onSurfaceVariant,
                ),
              ),
            ],

            const SizedBox(height: 24),
            AppButton(
              text: 'إغلاق التقرير',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: BrandColors.ink,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isBold ? BrandColors.brandGreen : BrandColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant)),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: BrandColors.ink)),
      ],
    );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.year}/${local.month}/${local.day} $h:$m';
  }
}
