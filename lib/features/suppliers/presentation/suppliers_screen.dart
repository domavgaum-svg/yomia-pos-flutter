import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/money_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../data/supplier_providers.dart';
import 'widgets/supplier_detail_sheet.dart';
import 'widgets/supplier_form_sheet.dart';

class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  bool _activeOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final suppliersAsync = ref.watch(suppliersWithStatsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.suppliersTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: l10n.receiptsListTitle,
            onPressed: () => context.push('/stock/receipts'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_add_supplier',
        icon: const Icon(Icons.person_add_outlined),
        label: Text(l10n.addSupplier),
        onPressed: () => SupplierFormSheet.show(context),
      ),
      body: Column(
        children: [
          // Search & Filter header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: BrandColors.surface,
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'ابحث عن مورد بالاسم أو الهاتف...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(BrandRadii.input)),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilterChip(
                      label: const Text('الكل', style: TextStyle(fontSize: 12)),
                      selected: !_activeOnly,
                      onSelected: (_) => setState(() => _activeOnly = false),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('النشطين فقط', style: TextStyle(fontSize: 12)),
                      selected: _activeOnly,
                      onSelected: (_) => setState(() => _activeOnly = true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Suppliers List
          Expanded(
            child: suppliersAsync.when(
              data: (suppliersWithStats) {
                var filtered = suppliersWithStats;

                if (_activeOnly) {
                  filtered = filtered.where((s) => s.supplier.isActive).toList();
                }

                if (_searchQuery.isNotEmpty) {
                  filtered = filtered.where((s) {
                    final name = s.supplier.name.toLowerCase();
                    final phone = s.supplier.phone?.toLowerCase() ?? '';
                    return name.contains(_searchQuery) || phone.contains(_searchQuery);
                  }).toList();
                }

                if (filtered.isEmpty) {
                  return EmptyState(
                    icon: Icons.business_outlined,
                    title: l10n.noSuppliers,
                    description: l10n.noSuppliersDesc,
                    actionLabel: l10n.addSupplier,
                    onActionPressed: () => SupplierFormSheet.show(context),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final stats = filtered[index];
                    final s = stats.supplier;
                    final totalPurchases = Money(stats.totalPurchasesPiasters);

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        side: const BorderSide(color: BrandColors.outlineVariant),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(BrandRadii.card),
                        onTap: () => SupplierDetailSheet.show(context, stats: stats),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: BrandColors.primary.withValues(alpha: 0.1),
                                    child: const Icon(Icons.business, size: 20, color: BrandColors.primary),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.name,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: BrandColors.ink,
                                          ),
                                        ),
                                        if (s.phone != null && s.phone!.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            s.phone!,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: BrandColors.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (!s.isActive)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: BrandColors.error.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'غير نشط',
                                        style: TextStyle(fontSize: 11, color: BrandColors.error),
                                      ),
                                    ),
                                ],
                              ),
                              const Divider(height: 16),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                runSpacing: 6,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'أذونات استلام: ',
                                        style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                                      ),
                                      Text(
                                        '${stats.receiptsCount}',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'إجمالي المشتريات: ',
                                        style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                                      ),
                                      MoneyText.fromMoney(totalPurchases, fontSize: 13),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('خطأ: $err')),
            ),
          ),
        ],
      ),
    );
  }
}
