import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/sales_providers.dart';

class HeldCartsSheet extends ConsumerWidget {
  const HeldCartsSheet({
    required this.onResumeCart,
    super.key,
  });

  final ValueChanged<String> onResumeCart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heldCartsAsync = ref.watch(heldCartsStreamProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'الفواتير المعلقة',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: BrandColors.ink,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Flexible(
            child: heldCartsAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('خطأ في تحميل الفواتير: $e'),
                ),
              ),
              data: (carts) {
                if (carts.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: EmptyState(
                      icon: Icons.pause_circle_outline,
                      title: 'لا توجد فواتير معلقة',
                      description: 'يمكنك تعليق الفاتورة الحالية لاستئنافها لاحقاً',
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: carts.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final record = carts[index];
                    final dateStr =
                        '${record.createdAt.hour}:${record.createdAt.minute.toString().padLeft(2, '0')}';

                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        title: Text(
                          record.name?.isNotEmpty == true
                              ? record.name!
                              : 'فاتورة معلقة #${record.id}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: BrandColors.ink,
                          ),
                        ),
                        subtitle: Text(
                          'وقت التعليق: $dateStr',
                          style: const TextStyle(
                            color: BrandColors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: BrandColors.error),
                              onPressed: () async {
                                final confirm = await ConfirmDialog.show(
                                  context,
                                  title: 'حذف الفاتورة المعلقة',
                                  message: 'هل أنت متأكد من حذف هذه الفاتورة نهائياً؟',
                                  confirmLabel: 'حذف',
                                  isDestructive: true,
                                );
                                if (confirm == true) {
                                  await ref
                                      .read(heldCartsRepositoryProvider)
                                      .deleteHeldCart(record.uuid);
                                }
                              },
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: BrandColors.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(BrandRadii.button),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              onPressed: () {
                                Navigator.of(context).pop();
                                onResumeCart(record.uuid);
                              },
                              child: const Text('استعادة'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
