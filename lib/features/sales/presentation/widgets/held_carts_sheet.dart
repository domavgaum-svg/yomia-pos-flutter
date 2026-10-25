import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/db/app_database.dart';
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

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.72,
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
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
                  physics: const ClampingScrollPhysics(),
                  itemCount: carts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _buildCartTile(context, ref, carts[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartTile(BuildContext context, WidgetRef ref, HeldCart record) {
    final dateStr =
        '${record.createdAt.hour}:${record.createdAt.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BrandColors.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: BrandColors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.pause_circle_outline,
              color: BrandColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  record.name?.isNotEmpty == true
                      ? record.name!
                      : 'فاتورة معلقة #${record.id}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: BrandColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'وقت التعليق: $dateStr',
                  style: const TextStyle(
                    color: BrandColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: BrandColors.error),
            tooltip: 'حذف الفاتورة',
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
          const SizedBox(width: 6),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: BrandColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            onPressed: () {
              Navigator.of(context).pop();
              onResumeCart(record.uuid);
            },
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text(
              'استعادة',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
