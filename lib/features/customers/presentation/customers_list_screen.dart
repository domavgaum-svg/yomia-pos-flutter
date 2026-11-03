import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../data/customer_providers.dart';
import '../domain/models/customer_models.dart';
import 'widgets/customer_detail_sheet.dart';
import 'widgets/customer_form_sheet.dart';
import 'widgets/customer_payment_sheet.dart';
import 'widgets/customer_tile.dart';

class CustomersListScreen extends ConsumerStatefulWidget {
  const CustomersListScreen({super.key});

  @override
  ConsumerState<CustomersListScreen> createState() => _CustomersListScreenState();
}

class _CustomersListScreenState extends ConsumerState<CustomersListScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onFilterChanged({
    bool? onlyActive,
    bool? onlyWithDebt,
    bool? onlyWithCredit,
  }) {
    ref.read(customerFilterProvider.notifier).updateFilter(
          (current) => current.copyWith(
            onlyActive: onlyActive,
            onlyWithDebt: onlyWithDebt,
            onlyWithCredit: onlyWithCredit,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersStreamProvider);
    final currentFilter = ref.watch(customerFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('العملاء وحسابات الآجل'),
        actions: [
          IconButton(
            icon: const Icon(Icons.analytics_outlined),
            tooltip: 'نظرة عامة على المديونيات والأعمار',
            onPressed: () => context.push('/customers/debts'),
          ),
          IconButton(
            icon: const Icon(Icons.person_add_outlined),
            tooltip: 'إضافة عميل',
            onPressed: () => CustomerFormSheet.show(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: BrandColors.surface,
            child: Column(
              children: [
                // Search Input
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'بحث بالاسم أو رقم الهاتف...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(customerFilterProvider.notifier)
                                  .updateFilter(
                                    (current) => current.copyWith(query: ''),
                                  );
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: BrandColors.paper,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) {
                    ref.read(customerFilterProvider.notifier).updateFilter(
                          (current) => current.copyWith(query: val),
                        );
                  },
                ),
                const SizedBox(height: 8),

                // Filter Chips Row
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('النشط فقط'),
                        selected: currentFilter.onlyActive &&
                            !currentFilter.onlyWithDebt &&
                            !currentFilter.onlyWithCredit,
                        onSelected: (_) {
                          _onFilterChanged(
                            onlyActive: true,
                            onlyWithDebt: false,
                            onlyWithCredit: false,
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('عليهم مديونية'),
                        selected: currentFilter.onlyWithDebt,
                        selectedColor: BrandColors.error.withValues(alpha: 0.15),
                        checkmarkColor: BrandColors.error,
                        onSelected: (selected) {
                          _onFilterChanged(
                            onlyWithDebt: selected,
                            onlyWithCredit: false,
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('لهم رصيد دائن'),
                        selected: currentFilter.onlyWithCredit,
                        selectedColor:
                            BrandColors.successContainer.withValues(alpha: 0.6),
                        checkmarkColor: BrandColors.success,
                        onSelected: (selected) {
                          _onFilterChanged(
                            onlyWithCredit: selected,
                            onlyWithDebt: false,
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('الكل (شامل الموقوف)'),
                        selected: !currentFilter.onlyActive &&
                            !currentFilter.onlyWithDebt &&
                            !currentFilter.onlyWithCredit,
                        onSelected: (_) {
                          _onFilterChanged(
                            onlyActive: false,
                            onlyWithDebt: false,
                            onlyWithCredit: false,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Main Customers List
          Expanded(
            child: customersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'تعذر تحميل قائمة العملاء: $err',
                    style: const TextStyle(color: BrandColors.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (customers) {
                if (customers.isEmpty) {
                  return EmptyState(
                    title: currentFilter.query.isNotEmpty ||
                            currentFilter.onlyWithDebt ||
                            currentFilter.onlyWithCredit
                        ? 'لا توجد نتائج مطابقة'
                        : 'لا يوجد عملاء مسجلين بعد',
                    description: currentFilter.query.isNotEmpty
                        ? 'جرّب البحث بكلمة أخرى أو تغيير الفلتر'
                        : 'أضف أول عميل لتسجيل حسابات الآجل والمديونيات',
                    icon: Icons.people_outline,
                    actionLabel: currentFilter.query.isEmpty &&
                            !currentFilter.onlyWithDebt &&
                            !currentFilter.onlyWithCredit
                        ? 'إضافة عميل جديد'
                        : 'عرض كل العملاء',
                    onActionPressed: () {
                      if (currentFilter.query.isEmpty &&
                          !currentFilter.onlyWithDebt &&
                          !currentFilter.onlyWithCredit) {
                        CustomerFormSheet.show(context);
                      } else {
                        _searchController.clear();
                        ref
                            .read(customerFilterProvider.notifier)
                            .setFilter(const CustomerFilter(onlyActive: true));
                      }
                    },
                  );
                }

                // Calculate summary KPIs
                var totalDebtPiasters = 0;
                var overLimitCount = 0;
                for (final c in customers) {
                  if (c.balance.isPositive) {
                    totalDebtPiasters += c.balance.piasters;
                  }
                  if (c.isOverLimit) {
                    overLimitCount++;
                  }
                }
                final totalDebt = Money(totalDebtPiasters);

                return ListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 80),
                  itemCount: customers.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      // Summary Header Banner
                      return Container(
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: BrandColors.paper,
                          borderRadius: BorderRadius.circular(BrandRadii.card),
                          border: Border.all(color: BrandColors.outlineVariant),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'إجمالي العملاء: ${customers.length}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.ink,
                              ),
                            ),
                            if (totalDebt.isPositive)
                              Text(
                                'المديونيات: ${totalDebt.format()}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: BrandColors.error,
                                ),
                              ),
                            if (overLimitCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: BrandColors.warningContainer,
                                  borderRadius:
                                      BorderRadius.circular(BrandRadii.pill),
                                ),
                                child: Text(
                                  '$overLimitCount تجاوز الحد',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: BrandColors.warning,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    }

                    final customer = customers[index - 1];
                    return CustomerTile(
                      customerWithBalance: customer,
                      onTap: () {
                        CustomerDetailSheet.show(context, customer: customer);
                      },
                      onPay: () {
                        CustomerPaymentSheet.show(context, customer: customer);
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => CustomerFormSheet.show(context),
        icon: const Icon(Icons.person_add),
        label: const Text('عميل جديد'),
      ),
    );
  }
}
