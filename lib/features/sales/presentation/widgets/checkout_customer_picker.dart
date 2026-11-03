import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../customers/data/customer_providers.dart';
import '../../../customers/domain/models/customer_models.dart';
import '../../../customers/presentation/widgets/customer_quick_create_sheet.dart';

/// Interactive customer picker for the POS checkout sheet, showing live balances,
/// credit limits, projected debt calculations, and quick customer creation.
class CheckoutCustomerPicker extends ConsumerWidget {
  const CheckoutCustomerPicker({
    required this.selectedCustomer,
    required this.onCustomerChanged,
    required this.requestedCredit,
    super.key,
  });

  final CustomerWithBalance? selectedCustomer;
  final ValueChanged<CustomerWithBalance?> onCustomerChanged;
  final Money requestedCredit;

  void _openCustomerSelector(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CustomerSelectionSheet(
        selectedCustomer: selectedCustomer,
        onSelected: (customer) {
          onCustomerChanged(customer);
          Navigator.of(context).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (selectedCustomer == null) {
      return InkWell(
        onTap: () => _openCustomerSelector(context),
        borderRadius: BorderRadius.circular(BrandRadii.input),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: BrandColors.paper,
            borderRadius: BorderRadius.circular(BrandRadii.input),
            border: Border.all(
              color: BrandColors.primary.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.person_add_outlined, color: BrandColors.primary),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'اختر العميل (مطلوب للآجل والجزئي)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: BrandColors.primary,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('جديد', style: TextStyle(fontSize: 12)),
                onPressed: () async {
                  final newCustomer = await CustomerQuickCreateSheet.show(context);
                  if (newCustomer != null) {
                    onCustomerChanged(newCustomer);
                  }
                },
              ),
              const Icon(Icons.keyboard_arrow_left, color: BrandColors.onSurfaceVariant),
            ],
          ),
        ),
      );
    }

    final cust = selectedCustomer!.customer;
    final currentBalance = selectedCustomer!.balance;
    final creditLimitPiasters = cust.creditLimit;
    final creditLimit = creditLimitPiasters != null ? Money(creditLimitPiasters) : null;

    final newBalance = currentBalance + requestedCredit;
    final isOverLimit = creditLimit != null && newBalance > creditLimit;
    final overLimitAmount = isOverLimit ? newBalance - creditLimit : const Money.zero();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BrandColors.paper,
        borderRadius: BorderRadius.circular(BrandRadii.input),
        border: Border.all(
          color: isOverLimit ? BrandColors.error : BrandColors.outlineVariant,
          width: isOverLimit ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Customer header row
          Row(
            children: [
              const CircleAvatar(
                radius: 16,
                backgroundColor: BrandColors.primaryContainer,
                child: Icon(Icons.person, color: BrandColors.primary, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cust.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (cust.phone != null && cust.phone!.isNotEmpty)
                      Text(
                        cust.phone!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: BrandColors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _openCustomerSelector(context),
                child: const Text('تغيير', style: TextStyle(fontSize: 12)),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'إلغاء اختيار العميل',
                onPressed: () => onCustomerChanged(null),
              ),
            ],
          ),
          const Divider(height: 16),

          // Balances & Limit Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'الرصيد الحالي',
                    style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 2),
                  _buildBalanceBadge(currentBalance),
                ],
              ),
              if (creditLimit != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Text(
                      'الحد الائتماني',
                      style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      creditLimit.format(),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.ink,
                      ),
                    ),
                  ],
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'الرصيد بعد الفاتورة',
                    style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 2),
                  _buildBalanceBadge(newBalance),
                ],
              ),
            ],
          ),

          // Overlimit warning alert
          if (isOverLimit) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: BrandColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(BrandRadii.input),
                border: Border.all(color: BrandColors.error.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: BrandColors.error, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'سيتجاوز الحد الائتماني بمقدار ${overLimitAmount.format()}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBalanceBadge(Money balance) {
    final isDebt = balance.piasters > 0;
    final isCredit = balance.piasters < 0;

    final color = isDebt
        ? BrandColors.error
        : isCredit
            ? BrandColors.brandGreen
            : BrandColors.onSurfaceVariant;

    final prefix = isDebt ? 'عليه: ' : isCredit ? 'له: ' : 'رصيد: ';

    return Text(
      '$prefix${balance.abs().format()}',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        color: color,
      ),
    );
  }
}

class _CustomerSelectionSheet extends ConsumerStatefulWidget {
  const _CustomerSelectionSheet({
    required this.selectedCustomer,
    required this.onSelected,
  });

  final CustomerWithBalance? selectedCustomer;
  final ValueChanged<CustomerWithBalance> onSelected;

  @override
  ConsumerState<_CustomerSelectionSheet> createState() => _CustomerSelectionSheetState();
}

class _CustomerSelectionSheetState extends ConsumerState<_CustomerSelectionSheet> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersStreamProvider);

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.card)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: BrandColors.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'اختيار عميل الفاتورة',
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
          const SizedBox(height: 8),

          // Search + Add Button row
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'بحث بالاسم أو الهاتف...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: BrandColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                icon: const Icon(Icons.person_add_alt_1, size: 18),
                label: const Text('جديد'),
                onPressed: () async {
                  final newCustomer = await CustomerQuickCreateSheet.show(
                    context,
                    initialName: _searchQuery.isNotEmpty ? _searchQuery : null,
                  );
                  if (newCustomer != null && mounted) {
                    widget.onSelected(newCustomer);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Customer list
          Expanded(
            child: customersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('خطأ: $err')),
              data: (customers) {
                final filtered = customers.where((c) {
                  if (!c.customer.isActive) return false;
                  if (_searchQuery.isEmpty) return true;
                  final name = c.customer.name.toLowerCase();
                  final phone = c.customer.phone?.toLowerCase() ?? '';
                  return name.contains(_searchQuery) || phone.contains(_searchQuery);
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.person_off_outlined, size: 48, color: BrandColors.onSurfaceVariant),
                        const SizedBox(height: 8),
                        Text(
                          _searchQuery.isEmpty ? 'لا يوجد عملاء مضافين' : 'لا توجد نتائج بحث',
                          style: const TextStyle(color: BrandColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, index) {
                    final item = filtered[index];
                    final isSelected = widget.selectedCustomer?.customer.id == item.customer.id;

                    final balance = item.balance;
                    final isDebt = balance.piasters > 0;
                    final isCredit = balance.piasters < 0;

                    return ListTile(
                      selected: isSelected,
                      selectedTileColor: BrandColors.primaryContainer.withValues(alpha: 0.3),
                      leading: CircleAvatar(
                        backgroundColor: isSelected
                            ? BrandColors.primary
                            : BrandColors.primaryContainer,
                        foregroundColor: isSelected ? Colors.white : BrandColors.primary,
                        child: Text(
                          item.customer.name.characters.take(1).toString(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      title: Text(
                        item.customer.name,
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: BrandColors.ink,
                        ),
                      ),
                      subtitle: item.customer.phone != null
                          ? Text(item.customer.phone!)
                          : null,
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            isDebt
                                ? 'عليه: ${balance.abs().format()}'
                                : isCredit
                                    ? 'له: ${balance.abs().format()}'
                                    : '0.00 ج.م',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isDebt
                                  ? BrandColors.error
                                  : isCredit
                                      ? BrandColors.brandGreen
                                      : BrandColors.onSurfaceVariant,
                            ),
                          ),
                          if (item.customer.creditLimit != null)
                            Text(
                              'الحد: ${Money(item.customer.creditLimit!).format()}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                      onTap: () => widget.onSelected(item),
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
