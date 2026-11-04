import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/money_text.dart';
import '../data/report_providers.dart';
import '../domain/models/exceptions_report_models.dart';

class ExceptionsReportScreen extends ConsumerWidget {
  const ExceptionsReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(exceptionsReportProvider);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: BrandColors.paper,
        appBar: AppBar(
          title: const Text('تقرير الاستثناءات والرقابة'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'تحديث',
              onPressed: () => ref.invalidate(exceptionsReportProvider),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelStyle: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
            unselectedLabelStyle: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
            ),
            tabs: [
              Tab(icon: Icon(Icons.cancel_outlined, size: 20), text: 'الفواتير الملغاة'),
              Tab(icon: Icon(Icons.assignment_return_outlined, size: 20), text: 'المرتجعات'),
              Tab(icon: Icon(Icons.account_balance_wallet_outlined, size: 20), text: 'فروقات الخزينة'),
              Tab(icon: Icon(Icons.discount_outlined, size: 20), text: 'الخصومات'),
            ],
          ),
        ),
        body: reportAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'حدث خطأ في تحميل تقرير الاستثناءات: $err',
                textAlign: TextAlign.center,
                style: const TextStyle(color: BrandColors.error),
              ),
            ),
          ),
          data: (data) => TabBarView(
            children: [
              _VoidedInvoicesTab(invoices: data.voidedInvoices),
              _ReturnsTab(invoices: data.returnedInvoices),
              _ShiftsDifferenceTab(shifts: data.shiftsWithDifference),
              _DiscountsTab(invoices: data.discountedInvoices),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoidedInvoicesTab extends StatelessWidget {
  const _VoidedInvoicesTab({required this.invoices});

  final List<VoidedInvoiceSummary> invoices;

  @override
  Widget build(BuildContext context) {
    if (invoices.isEmpty) {
      return const EmptyState(
        icon: Icons.check_circle_outline,
        title: 'لا توجد فواتير ملغاة',
        description: 'سجل العمليات نظيف ولم يتم إلغاء أي فواتير بيع.',
      );
    }

    final dateFormat = DateFormat('yyyy/MM/dd hh:mm a');

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: invoices.length,
      itemBuilder: (context, index) {
        final item = invoices[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.card),
            side: BorderSide(color: BrandColors.error.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.number,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: BrandColors.ink,
                      ),
                    ),
                    MoneyText(
                      piasters: item.total.piasters,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: BrandColors.error,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.person_outline, size: 16, color: BrandColors.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      'الكاشير: ${item.cashierName}',
                      style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                    ),
                    const Spacer(),
                    const Icon(Icons.shield_outlined, size: 16, color: BrandColors.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      'المعتمد: ${item.voidedByName}',
                      style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'تاريخ الإلغاء: ${dateFormat.format(item.voidedAt)}',
                  style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                ),
                if (item.voidReason != null && item.voidReason!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: BrandColors.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'السبب: ${item.voidReason}',
                      style: const TextStyle(fontSize: 13, color: BrandColors.error),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ReturnsTab extends StatelessWidget {
  const _ReturnsTab({required this.invoices});

  final List<ReturnedInvoiceSummary> invoices;

  @override
  Widget build(BuildContext context) {
    if (invoices.isEmpty) {
      return const EmptyState(
        icon: Icons.check_circle_outline,
        title: 'لا توجد فواتير مرتجع',
        description: 'لم يتم تسجيل أي مرتجعات مبيعات في النظام.',
      );
    }

    final dateFormat = DateFormat('yyyy/MM/dd hh:mm a');

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: invoices.length,
      itemBuilder: (context, index) {
        final item = invoices[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.card),
            side: const BorderSide(color: BrandColors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.number,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: BrandColors.ink,
                      ),
                    ),
                    MoneyText(
                      piasters: item.totalRefund.piasters,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: BrandColors.brandAmber,
                      ),
                    ),
                  ],
                ),
                if (item.originalNumber != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'أصل الفاتورة: ${item.originalNumber}',
                    style: const TextStyle(fontSize: 13, color: BrandColors.primary, fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.person_outline, size: 16, color: BrandColors.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      'الكاشير: ${item.cashierName}',
                      style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                    ),
                    const Spacer(),
                    Text(
                      dateFormat.format(item.createdAt),
                      style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                    ),
                  ],
                ),
                if (item.note != null && item.note!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'ملاحظة: ${item.note}',
                    style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ShiftsDifferenceTab extends StatelessWidget {
  const _ShiftsDifferenceTab({required this.shifts});

  final List<ShiftDifferenceSummary> shifts;

  @override
  Widget build(BuildContext context) {
    if (shifts.isEmpty) {
      return const EmptyState(
        icon: Icons.check_circle_outline,
        title: 'الخزينة مطابقة تماماً',
        description: 'جميع الورديات المغلقة سُلمت بدون أي عجز أو زيادة.',
      );
    }

    final dateFormat = DateFormat('yyyy/MM/dd hh:mm a');

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: shifts.length,
      itemBuilder: (context, index) {
        final item = shifts[index];
        final isShortage = item.isShortage;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.card),
            side: BorderSide(
              color: isShortage ? BrandColors.error.withValues(alpha: 0.5) : BrandColors.brandAmber,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'وردية رقم #${item.id}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: BrandColors.ink,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isShortage
                            ? BrandColors.error.withValues(alpha: 0.12)
                            : BrandColors.brandAmber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(BrandRadii.pill),
                      ),
                      child: Text(
                        isShortage
                            ? 'عجز: ${item.difference.abs().format()}'
                            : 'زيادة: ${item.difference.format()}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isShortage ? BrandColors.error : BrandColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'المتوقع: ${item.expectedCash.format()}',
                      style: const TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                    ),
                    Text(
                      'المعدود: ${item.countedCash.format()}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: BrandColors.ink),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'المسؤول: ${item.openedByName}${item.closedByName != null ? ' (إغلاق: ${item.closedByName})' : ''}',
                  style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                ),
                if (item.closedAt != null)
                  Text(
                    'تاريخ الإغلاق: ${dateFormat.format(item.closedAt!)}',
                    style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DiscountsTab extends StatelessWidget {
  const _DiscountsTab({required this.invoices});

  final List<DiscountedInvoiceSummary> invoices;

  @override
  Widget build(BuildContext context) {
    if (invoices.isEmpty) {
      return const EmptyState(
        icon: Icons.check_circle_outline,
        title: 'لا توجد خصومات استثنائية',
        description: 'جميع الفواتير تمت بأسعارها المعتمدة دون تطبيق خصم.',
      );
    }

    final dateFormat = DateFormat('yyyy/MM/dd hh:mm a');

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: invoices.length,
      itemBuilder: (context, index) {
        final item = invoices[index];

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.card),
            side: const BorderSide(color: BrandColors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.number,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: BrandColors.ink,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: BrandColors.brandAmber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(BrandRadii.pill),
                      ),
                      child: Text(
                        'خصم ${item.discountAmount.format()} (${item.discountPercent.toStringAsFixed(1)}%)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.brandAmber,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'قبل الخصم: ${item.subtotal.format()}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: BrandColors.onSurfaceVariant,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                    Text(
                      'الصافي: ${item.total.format()}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الكاشير: ${item.cashierName}',
                      style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                    ),
                    Text(
                      dateFormat.format(item.createdAt),
                      style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
