import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../stock/data/stock_receipt_providers.dart';
import '../../domain/models/supplier_models.dart';
import 'supplier_form_sheet.dart';

class SupplierDetailSheet extends ConsumerWidget {
  const SupplierDetailSheet({
    required this.supplierStats,
    super.key,
  });

  final SupplierWithStats supplierStats;

  static Future<void> show(BuildContext context, {required SupplierWithStats stats}) {
    return showAppSheet<void>(
      context: context,
      fullHeight: true,
      builder: (_) => SupplierDetailSheet(supplierStats: stats),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supplier = supplierStats.supplier;
    final totalMoney = Money(supplierStats.totalPurchasesPiasters);
    final receiptsAsync = ref.watch(receiptsStreamProvider(supplier.id));
    final dateFormat = intl.DateFormat('yyyy/MM/dd hh:mm a');

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          supplier.name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Info Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandColors.surface,
                borderRadius: BorderRadius.circular(BrandRadii.card),
                border: Border.all(color: BrandColors.outlineVariant),
              ),
              child: Column(
                children: [
                  if (supplier.phone != null && supplier.phone!.isNotEmpty) ...[
                    Row(
                      children: [
                        const Icon(Icons.phone_outlined, size: 16, color: BrandColors.primary),
                        const SizedBox(width: 8),
                        Text(supplier.phone!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (supplier.address != null && supplier.address!.isNotEmpty) ...[
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 16, color: BrandColors.onSurfaceVariant),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(supplier.address!, style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (supplier.notes != null && supplier.notes!.isNotEmpty) ...[
                    Row(
                      children: [
                        const Icon(Icons.notes_outlined, size: 16, color: BrandColors.onSurfaceVariant),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(supplier.notes!, style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Stats row
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: BrandColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                    ),
                    child: Column(
                      children: [
                        const Text('إجمالي المشتريات', style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        MoneyText.fromMoney(totalMoney, fontSize: 15),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: BrandColors.paper,
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                      border: Border.all(color: BrandColors.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        const Text('عدد الأذونات', style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Text(
                          '${supplierStats.receiptsCount}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('تعديل البيانات'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      SupplierFormSheet.show(context, supplier: supplier);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    text: 'إذن استلام جديد',
                    icon: Icons.add_shopping_cart,
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.push('/stock/receipts/new?supplierId=${supplier.id}');
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Recent Receipts List
            const Text(
              'سجل أذونات الاستلام السابقة',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: BrandColors.ink),
            ),
            const SizedBox(height: 8),

            receiptsAsync.when(
              data: (receipts) {
                if (receipts.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'لا توجد أذونات استلام سابقة لهذا المورد',
                        style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: receipts.take(5).length,
                  separatorBuilder: (_, _) => const Divider(height: 8),
                  itemBuilder: (context, index) {
                    final r = receipts[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        radius: 16,
                        backgroundColor: BrandColors.paper,
                        child: Icon(Icons.receipt_long, size: 16, color: BrandColors.primary),
                      ),
                      title: Text(r.number, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text(dateFormat.format(r.createdAt), style: const TextStyle(fontSize: 11)),
                      trailing: MoneyText.fromMoney(Money(r.totalCost), fontSize: 13),
                      onTap: () {
                        Navigator.of(context).pop();
                        context.push('/stock/receipts/${r.id}');
                      },
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Text('خطأ: $err', style: const TextStyle(color: BrandColors.error)),
            ),
          ],
        ),
      ),
    );
  }
}
