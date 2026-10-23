import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/shift_providers.dart';

/// Wraps any screen or view that strictly requires an open shift (e.g. Sale screen).
///
/// Implements Golden Rule 7: "No sale without an open shift".
/// - If a shift is currently open, displays [child].
/// - If no shift is open, intercepts the view and displays an informative CTA card
///   prompting the cashier to open a shift.
class ShiftGuardWidget extends ConsumerWidget {
  const ShiftGuardWidget({
    required this.child,
    this.customMessage,
    super.key,
  });

  final Widget child;
  final String? customMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final openShiftAsync = ref.watch(openShiftStreamProvider);

    return openShiftAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('حدث خطأ أثناء فحص حالة الوردية: $e')),
      data: (shift) {
        if (shift != null && shift.status == 'open') {
          return child;
        }

        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              elevation: 0,
              color: BrandColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandRadii.card),
                side: const BorderSide(color: BrandColors.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: BrandColors.brandAmber.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lock_clock,
                        color: BrandColors.brandAmber,
                        size: 44,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'الوردية مغلقة',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      customMessage ??
                          'لا يمكن إجراء عمليات البيع أو إدخال حركات نقدية بدون فتح وردية في النظام أولاً.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: BrandColors.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      text: 'فتح وردية الآن',
                      onPressed: () => context.push('/shift'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
