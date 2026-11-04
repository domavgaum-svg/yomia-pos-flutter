import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/stock_receipt_providers.dart';

class ReceiptsListScreen extends ConsumerWidget {
  const ReceiptsListScreen({
    this.supplierId,
    super.key,
  });

  final int? supplierId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final receiptsAsync = ref.watch(receiptsStreamProvider(supplierId));
    final dateFormat = intl.DateFormat('yyyy/MM/dd hh:mm a');

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.receiptsListTitle),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_new_receipt',
        icon: const Icon(Icons.add_shopping_cart),
        label: Text(l10n.newGoodsReceipt),
        onPressed: () => context.push('/stock/receipts/new'),
      ),
      body: receiptsAsync.when(
        data: (receipts) {
          if (receipts.isEmpty) {
            return EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'لا توجد أذونات استلام سابقة',
              description: 'سجّل استلامات البضاعة من الموردين لزيادة رصيد المخزن وتحديث التكاليف',
              actionLabel: l10n.newGoodsReceipt,
              onActionPressed: () => context.push('/stock/receipts/new'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: receipts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final r = receipts[index];
              final total = Money(r.totalCost);

              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BrandRadii.card),
                  side: const BorderSide(color: BrandColors.outlineVariant),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  leading: CircleAvatar(
                    radius: 20,
                    backgroundColor: BrandColors.primary.withValues(alpha: 0.1),
                    child: const Icon(Icons.inventory_2, color: BrandColors.primary, size: 20),
                  ),
                  title: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(r.number, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      MoneyText.fromMoney(total, fontSize: 14),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(dateFormat.format(r.createdAt), style: const TextStyle(fontSize: 11)),
                        if (r.note != null && r.note!.isNotEmpty)
                          Flexible(
                            child: Text(
                              r.note!,
                              style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_left, color: BrandColors.onSurfaceVariant),
                  onTap: () => context.push('/stock/receipts/${r.id}'),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    );
  }
}
