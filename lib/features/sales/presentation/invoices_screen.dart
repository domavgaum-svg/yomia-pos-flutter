import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/money_text.dart';
import '../../shifts/data/shift_providers.dart';
import '../data/sales_providers.dart';
import '../domain/models/invoice_with_details.dart';
import 'widgets/invoice_detail_sheet.dart';

class InvoicesScreen extends ConsumerStatefulWidget {
  const InvoicesScreen({super.key});

  @override
  ConsumerState<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends ConsumerState<InvoicesScreen> {
  final _searchController = TextEditingController();
  String _selectedType = ''; // '' = all, 'sale', 'return'
  String _selectedStatus = ''; // '' = all, 'completed', 'voided'
  String _selectedPaymentMethod = ''; // '' = all, 'cash', 'credit'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatDayHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final invoiceDate = DateTime(date.year, date.month, date.day);

    try {
      if (invoiceDate == today) {
        return 'اليوم - ${intl.DateFormat('EEEE d MMMM', 'ar').format(date)}';
      } else if (invoiceDate == today.subtract(const Duration(days: 1))) {
        return 'أمس - ${intl.DateFormat('EEEE d MMMM', 'ar').format(date)}';
      } else {
        return intl.DateFormat('EEEE d MMMM yyyy', 'ar').format(date);
      }
    } catch (_) {
      final ymd = '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
      if (invoiceDate == today) {
        return 'اليوم - $ymd';
      } else if (invoiceDate == today.subtract(const Duration(days: 1))) {
        return 'أمس - $ymd';
      } else {
        return ymd;
      }
    }
  }

  Map<String, List<InvoiceWithDetails>> _groupByDay(List<InvoiceWithDetails> invoices) {
    final grouped = <String, List<InvoiceWithDetails>>{};
    for (final inv in invoices) {
      final header = _formatDayHeader(inv.invoice.createdAt.toLocal());
      grouped.putIfAbsent(header, () => []).add(inv);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final isCashier = currentUser?.role == 'cashier';
    final openShiftAsync = ref.watch(openShiftStreamProvider);
    final activeShiftId = openShiftAsync.value?.id;

    // Cashier sees own shift only per roadmap 4.5
    final shiftFilter = isCashier ? activeShiftId : null;

    final invoiceRepo = ref.watch(invoiceRepositoryProvider);
    final invoicesStream = invoiceRepo.watchInvoicesWithDetails(
      shiftId: shiftFilter,
      type: _selectedType.isNotEmpty ? _selectedType : null,
      status: _selectedStatus.isNotEmpty ? _selectedStatus : null,
      paymentMethod: _selectedPaymentMethod.isNotEmpty ? _selectedPaymentMethod : null,
      searchQuery: _searchController.text.trim().isNotEmpty ? _searchController.text.trim() : null,
    );

    return Scaffold(
      backgroundColor: BrandColors.paper,
      appBar: AppBar(
        title: const Text('سجل الفواتير'),
        actions: [
          if (isCashier)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: BrandColors.primaryContainer,
                    borderRadius: BorderRadius.circular(BrandRadii.pill),
                  ),
                  child: const Text(
                    'الوردية الحالية',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter header
          Container(
            color: BrandColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: [
                // Search bar
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'ابحث برقم الفاتورة أو اسم العميل...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                      borderSide: const BorderSide(color: BrandColors.outlineVariant),
                    ),
                    filled: true,
                    fillColor: BrandColors.paper,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),

                // Filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // Type & Status filters
                      _filterChip(
                        label: 'الكل',
                        isSelected: _selectedType.isEmpty && _selectedStatus.isEmpty && _selectedPaymentMethod.isEmpty,
                        onSelected: () {
                          setState(() {
                            _selectedType = '';
                            _selectedStatus = '';
                            _selectedPaymentMethod = '';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _filterChip(
                        label: 'مبيعات',
                        isSelected: _selectedType == 'sale',
                        onSelected: () {
                          setState(() {
                            _selectedType = _selectedType == 'sale' ? '' : 'sale';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _filterChip(
                        label: 'مرتجعات',
                        isSelected: _selectedType == 'return',
                        onSelected: () {
                          setState(() {
                            _selectedType = _selectedType == 'return' ? '' : 'return';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _filterChip(
                        label: 'مكتملة',
                        isSelected: _selectedStatus == 'completed',
                        onSelected: () {
                          setState(() {
                            _selectedStatus = _selectedStatus == 'completed' ? '' : 'completed';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _filterChip(
                        label: 'ملغاة',
                        isSelected: _selectedStatus == 'voided',
                        onSelected: () {
                          setState(() {
                            _selectedStatus = _selectedStatus == 'voided' ? '' : 'voided';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      const SizedBox(
                        height: 20,
                        child: VerticalDivider(width: 1, thickness: 1, color: BrandColors.outlineVariant),
                      ),
                      const SizedBox(width: 6),
                      // Payment filters
                      _filterChip(
                        label: 'نقداً',
                        isSelected: _selectedPaymentMethod == 'cash',
                        onSelected: () {
                          setState(() {
                            _selectedPaymentMethod = _selectedPaymentMethod == 'cash' ? '' : 'cash';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _filterChip(
                        label: 'آجل',
                        isSelected: _selectedPaymentMethod == 'credit',
                        onSelected: () {
                          setState(() {
                            _selectedPaymentMethod = _selectedPaymentMethod == 'credit' ? '' : 'credit';
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Invoices Stream List
          Expanded(
            child: StreamBuilder<List<InvoiceWithDetails>>(
              stream: invoicesStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final invoices = snapshot.data ?? [];
                if (invoices.isEmpty) {
                  return const Center(
                    child: EmptyState(
                      title: 'لا توجد فواتير',
                      description: 'لم يتم العثور على أي فواتير مسجلة مطابقة للبحث',
                      icon: Icons.receipt_long_outlined,
                    ),
                  );
                }

                final grouped = _groupByDay(invoices);
                final timeFormat = intl.DateFormat('hh:mm a');

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: grouped.keys.length,
                  itemBuilder: (context, groupIndex) {
                    final dayHeader = grouped.keys.elementAt(groupIndex);
                    final dayInvoices = grouped[dayHeader]!;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Day grouping header
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 6),
                          child: Text(
                            dayHeader,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          ),
                        ),

                        // Invoices in this day
                        ...dayInvoices.map((inv) {
                          final invoice = inv.invoice;
                          final isVoided = invoice.status == 'voided';
                          final isReturn = invoice.type == 'return';
                          final isCredit = invoice.creditAmount > 0;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(BrandRadii.card),
                              side: const BorderSide(color: BrandColors.outlineVariant),
                            ),
                            elevation: 0,
                            color: BrandColors.surface,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(BrandRadii.card),
                              onTap: () => InvoiceDetailSheet.show(context, inv),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    // Invoice icon & number
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isVoided
                                            ? BrandColors.error.withValues(alpha: 0.1)
                                            : isReturn
                                                ? const Color(0xFFFFF3E0)
                                                : BrandColors.primaryContainer,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isVoided
                                            ? Icons.close
                                            : isReturn
                                                ? Icons.assignment_return_outlined
                                                : Icons.receipt_outlined,
                                        color: isVoided
                                            ? BrandColors.error
                                            : isReturn
                                                ? const Color(0xFFE65100)
                                                : BrandColors.primary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),

                                    // Invoice info
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                invoice.number,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: BrandColors.ink,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              if (isReturn)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFFFF3E0),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: const Text(
                                                    'مرتجع',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                      color: Color(0xFFE65100),
                                                    ),
                                                  ),
                                                ),
                                              if (isVoided)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: BrandColors.error.withValues(alpha: 0.1),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: const Text(
                                                    'ملغاة',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                      color: BrandColors.error,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${timeFormat.format(invoice.createdAt.toLocal())} • ${isReturn ? 'إشعار مرتجع' : (inv.cashier?.name ?? 'كاشير')}${inv.customer != null ? ' • ${inv.customer!.name}' : ''}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: BrandColors.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // Amount & Payment Type
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isReturn)
                                              const Text(
                                                '- ',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFFE65100),
                                                ),
                                              ),
                                            MoneyText(
                                              piasters: invoice.total,
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: isReturn ? const Color(0xFFE65100) : null,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isCredit
                                                ? BrandColors.brandAmber.withValues(alpha: 0.15)
                                                : BrandColors.paper,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            isCredit ? 'آجل' : 'نقداً',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: isCredit ? BrandColors.brandAmber : BrandColors.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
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

  Widget _filterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelected(),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? BrandColors.onPrimaryContainer : BrandColors.ink,
      ),
      backgroundColor: BrandColors.paper,
      selectedColor: BrandColors.primaryContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.pill),
        side: BorderSide(
          color: isSelected ? BrandColors.primary : BrandColors.outlineVariant,
        ),
      ),
      showCheckmark: false,
    );
  }
}
