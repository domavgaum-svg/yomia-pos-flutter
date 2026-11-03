import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../../../app/theme/brand_tokens.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/app_error_view.dart';
import '../data/customer_providers.dart';
import '../domain/models/customer_models.dart';
import '../domain/models/ledger_models.dart';
import 'widgets/customer_payment_sheet.dart';

enum StatementPeriodFilter {
  all,
  today,
  thisWeek,
  thisMonth,
  custom,
}

class CustomerStatementScreen extends ConsumerStatefulWidget {
  const CustomerStatementScreen({
    super.key,
    required this.customerId,
  });

  final int customerId;

  static Route<void> route(int customerId) {
    return MaterialPageRoute(
      builder: (_) => CustomerStatementScreen(customerId: customerId),
    );
  }

  @override
  ConsumerState<CustomerStatementScreen> createState() =>
      _CustomerStatementScreenState();
}

class _CustomerStatementScreenState
    extends ConsumerState<CustomerStatementScreen> {
  StatementPeriodFilter _periodFilter = StatementPeriodFilter.all;
  DateTime? _customStart;
  DateTime? _customEnd;
  bool _isGeneratingPdf = false;

  (DateTime?, DateTime?, String) _getDateRange() {
    final now = DateTime.now();
    switch (_periodFilter) {
      case StatementPeriodFilter.all:
        return (null, null, 'كل المدة المسجلة');
      case StatementPeriodFilter.today:
        final start = DateTime(now.year, now.month, now.day);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        return (start, end, 'اليوم');
      case StatementPeriodFilter.thisWeek:
        final monday = now.subtract(Duration(days: now.weekday - 1));
        final start = DateTime(monday.year, monday.month, monday.day);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        return (start, end, 'هذا الأسبوع');
      case StatementPeriodFilter.thisMonth:
        final start = DateTime(now.year, now.month, 1);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        return (start, end, 'هذا الشهر');
      case StatementPeriodFilter.custom:
        final start = _customStart != null
            ? DateTime(_customStart!.year, _customStart!.month, _customStart!.day)
            : null;
        final end = _customEnd != null
            ? DateTime(_customEnd!.year, _customEnd!.month, _customEnd!.day, 23, 59, 59)
            : null;
        final label = start != null && end != null
            ? 'من ${intl.DateFormat('yyyy/MM/dd').format(start)} إلى ${intl.DateFormat('yyyy/MM/dd').format(end)}'
            : 'مخصص';
        return (start, end, label);
    }
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _customStart != null && _customEnd != null
          ? DateTimeRange(start: _customStart!, end: _customEnd!)
          : DateTimeRange(
              start: now.subtract(const Duration(days: 30)),
              end: now,
            ),
    );

    if (picked != null) {
      setState(() {
        _periodFilter = StatementPeriodFilter.custom;
        _customStart = picked.start;
        _customEnd = picked.end;
      });
    }
  }

  Future<void> _printStatement(CustomerStatement statement, String label) async {
    setState(() => _isGeneratingPdf = true);
    try {
      await ref.read(customerStatementPdfServiceProvider).printStatement(
            statement: statement,
            periodLabel: label,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر طباعة كشف الحساب: $e'), backgroundColor: BrandColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  Future<void> _shareStatement(CustomerStatement statement, String label) async {
    setState(() => _isGeneratingPdf = true);
    try {
      await ref.read(customerStatementPdfServiceProvider).shareStatement(
            statement: statement,
            periodLabel: label,
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر مشاركة كشف الحساب: $e'), backgroundColor: BrandColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customerDetailAsync = ref.watch(customerDetailProvider(widget.customerId));
    final (start, end, label) = _getDateRange();

    final query = StatementQuery(
      customerId: widget.customerId,
      fromDate: start,
      toDate: end,
    );

    final statementAsync = ref.watch(customerFilteredStatementProvider(query));

    return Scaffold(
      appBar: AppBar(
        title: const Text('كشف حساب العميل', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          if (statementAsync.hasValue) ...[
            IconButton(
              icon: _isGeneratingPdf
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.print_outlined),
              tooltip: 'طباعة كشف الحساب (A4)',
              onPressed: _isGeneratingPdf
                  ? null
                  : () => _printStatement(statementAsync.value!, label),
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'مشاركة PDF (واتساب / بريد)',
              onPressed: _isGeneratingPdf
                  ? null
                  : () => _shareStatement(statementAsync.value!, label),
            ),
          ],
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث الحركات',
            onPressed: () {
              ref.invalidate(customerFilteredStatementProvider(query));
              ref.invalidate(customerDetailProvider(widget.customerId));
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips Bar
          Container(
            color: BrandColors.paper,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('كل الحركات'),
                    selected: _periodFilter == StatementPeriodFilter.all,
                    onSelected: (_) =>
                        setState(() => _periodFilter = StatementPeriodFilter.all),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('اليوم'),
                    selected: _periodFilter == StatementPeriodFilter.today,
                    onSelected: (_) =>
                        setState(() => _periodFilter = StatementPeriodFilter.today),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('هذا الأسبوع'),
                    selected: _periodFilter == StatementPeriodFilter.thisWeek,
                    onSelected: (_) =>
                        setState(() => _periodFilter = StatementPeriodFilter.thisWeek),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('هذا الشهر'),
                    selected: _periodFilter == StatementPeriodFilter.thisMonth,
                    onSelected: (_) =>
                        setState(() => _periodFilter = StatementPeriodFilter.thisMonth),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    avatar: const Icon(Icons.date_range, size: 14),
                    label: Text(
                      _periodFilter == StatementPeriodFilter.custom
                          ? label
                          : 'مخصص...',
                    ),
                    selected: _periodFilter == StatementPeriodFilter.custom,
                    onSelected: (_) => _pickCustomRange(),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),

          // Content Area
          Expanded(
            child: statementAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(
                child: AppErrorView(
                  message: 'تعذر تحميل كشف الحساب: $err',
                  onRetry: () =>
                      ref.invalidate(customerFilteredStatementProvider(query)),
                ),
              ),
              data: (statement) {
                final customerWithBalance = customerDetailAsync.value;

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Customer & Closing Balance Banner
                    _buildCustomerCard(statement, customerWithBalance),
                    const SizedBox(height: 14),

                    // 4 KPI Summary Cards
                    _buildSummaryGrid(statement),
                    const SizedBox(height: 18),

                    // Transactions Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'سجل العمليات (${statement.lines.length} حركة):',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: BrandColors.ink,
                          ),
                        ),
                        if (statement.lines.isNotEmpty)
                          Text(
                            label,
                            style: const TextStyle(
                              fontSize: 12,
                              color: BrandColors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Opening balance item if range filtered
                    if (statement.fromDate != null)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        elevation: 0,
                        color: BrandColors.paper,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.card),
                          side: const BorderSide(color: BrandColors.outlineVariant),
                        ),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: BrandColors.outlineVariant,
                            child: Icon(Icons.history, color: BrandColors.onSurfaceVariant),
                          ),
                          title: const Text(
                            'رصيد ما قبل الفترة (رصيد افتتاحي)',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          subtitle: Text(
                            'تاريخ البداية: ${intl.DateFormat('yyyy/MM/dd').format(statement.fromDate!)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Text(
                            statement.openingBalance.isPositive
                                ? 'عليه ${statement.openingBalance.format()}'
                                : statement.openingBalance.isNegative
                                    ? 'له ${statement.openingBalance.abs().format()}'
                                    : '0.00 ج.م',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: BrandColors.ink,
                            ),
                          ),
                        ),
                      ),

                    // Empty State
                    if (statement.lines.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                        alignment: Alignment.center,
                        child: Column(
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              size: 54,
                              color: BrandColors.onSurfaceVariant.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'لا توجد حركات مسجلة للعميل خلال هذه الفترة',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              style: const TextStyle(fontSize: 12, color: BrandColors.outline),
                            ),
                          ],
                        ),
                      ),

                    // Statement Lines
                    ...statement.lines.map((line) => _buildStatementLineTile(line)),

                    const SizedBox(height: 24),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerCard(
    CustomerStatement statement,
    CustomerWithBalance? customerWithBalance,
  ) {
    final balance = statement.closingBalance;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      color: BrandColors.card,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: BrandColors.primaryContainer,
                  child: Text(
                    statement.customerName.isNotEmpty
                        ? statement.customerName[0]
                        : 'ع',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statement.customerName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (statement.phone != null && statement.phone!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          statement.phone!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'الرصيد الختامي:',
                      style: TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      balance.isPositive
                          ? 'عليه ${balance.format()}'
                          : balance.isNegative
                              ? 'له ${balance.abs().format()}'
                              : '0.00 ج.م',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: balance.isPositive
                            ? BrandColors.error
                            : balance.isNegative
                                ? BrandColors.success
                                : BrandColors.ink,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (customerWithBalance != null && balance.isPositive) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await CustomerPaymentSheet.show(context, customer: customerWithBalance);
                    ref.invalidate(customerFilteredStatementProvider);
                    ref.invalidate(customerDetailProvider(widget.customerId));
                  },
                  icon: const Icon(Icons.payments_outlined, color: BrandColors.primary),
                  label: Text('تسجيل سداد نقدية (${balance.format()})'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: BrandColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(BrandRadii.input),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryGrid(CustomerStatement statement) {
    return Row(
      children: [
        _buildMetricItem(
          label: 'رصيد البداية',
          amount: statement.openingBalance,
        ),
        const SizedBox(width: 8),
        _buildMetricItem(
          label: 'المسحوبات (+)',
          amount: statement.totalDebits,
          color: BrandColors.error,
        ),
        const SizedBox(width: 8),
        _buildMetricItem(
          label: 'المدفوعات (-)',
          amount: statement.totalCredits,
          color: BrandColors.success,
        ),
        const SizedBox(width: 8),
        _buildMetricItem(
          label: 'الرصيد الحالي',
          amount: statement.closingBalance,
          highlight: true,
        ),
      ],
    );
  }

  Widget _buildMetricItem({
    required String label,
    required Money amount,
    Color? color,
    bool highlight = false,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: highlight ? BrandColors.primaryContainer.withValues(alpha: 0.25) : BrandColors.card,
          borderRadius: BorderRadius.circular(BrandRadii.card),
          border: Border.all(
            color: highlight ? BrandColors.primary.withValues(alpha: 0.4) : BrandColors.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: BrandColors.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                amount.format(),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: color ?? BrandColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatementLineTile(StatementLine line) {
    final dateFormat = intl.DateFormat('yyyy/MM/dd  hh:mm a');
    final isDebit = line.amount.isPositive;

    IconData icon;
    Color iconColor;
    Color iconBg;
    String typeTitle;

    switch (line.type) {
      case 'opening_balance':
        icon = Icons.history_edu;
        iconColor = BrandColors.onSurfaceVariant;
        iconBg = BrandColors.outlineVariant;
        typeTitle = 'رصيد افتتاحي';
        break;
      case 'invoice':
        icon = Icons.receipt_outlined;
        iconColor = BrandColors.primary;
        iconBg = BrandColors.primaryContainer;
        typeTitle = line.invoiceNumber != null
            ? 'فاتورة مبيعات (${line.invoiceNumber})'
            : 'فاتورة مبيعات';
        break;
      case 'return':
        icon = Icons.assignment_return_outlined;
        iconColor = BrandColors.secondary;
        iconBg = BrandColors.secondaryContainer;
        typeTitle = line.invoiceNumber != null
            ? 'مرتجع مبيعات (${line.invoiceNumber})'
            : 'مرتجع مبيعات';
        break;
      case 'payment':
        icon = Icons.payments_outlined;
        iconColor = BrandColors.success;
        iconBg = BrandColors.successContainer;
        typeTitle = 'سداد نقدي';
        break;
      case 'adjustment':
        icon = Icons.tune;
        iconColor = BrandColors.warning;
        iconBg = BrandColors.warningContainer;
        typeTitle = 'تسوية حساب';
        break;
      case 'void':
        icon = Icons.cancel_outlined;
        iconColor = BrandColors.error;
        iconBg = BrandColors.error.withValues(alpha: 0.1);
        typeTitle = line.invoiceNumber != null
            ? 'إلغاء فاتورة (${line.invoiceNumber})'
            : 'إلغاء فاتورة';
        break;
      default:
        icon = Icons.swap_horiz;
        iconColor = BrandColors.onSurfaceVariant;
        iconBg = BrandColors.outlineVariant;
        typeTitle = line.type;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: const BorderSide(color: BrandColors.outlineVariant),
      ),
      color: BrandColors.card,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: iconBg,
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    typeTitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Text(
                        dateFormat.format(line.createdAt.toLocal()),
                        style: const TextStyle(
                          fontSize: 11,
                          color: BrandColors.onSurfaceVariant,
                        ),
                      ),
                      if (line.userName != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          '• ${line.userName}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: BrandColors.outline,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (line.note != null &&
                      line.note!.trim().isNotEmpty &&
                      line.note != typeTitle) ...[
                    const SizedBox(height: 3),
                    Text(
                      line.note!.trim(),
                      style: const TextStyle(
                        fontSize: 11,
                        color: BrandColors.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  isDebit
                      ? '+${line.amount.format()}'
                      : '-${line.amount.abs().format()}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDebit ? BrandColors.error : BrandColors.success,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  line.runningBalance.isPositive
                      ? 'الرصيد: عليه ${line.runningBalance.format()}'
                      : line.runningBalance.isNegative
                          ? 'الرصيد: له ${line.runningBalance.abs().format()}'
                          : 'الرصيد: 0.00 ج.م',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: BrandColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
