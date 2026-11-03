import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/app_error_view.dart';
import '../data/customer_providers.dart';
import '../domain/models/customer_models.dart';
import '../domain/models/debts_overview_models.dart';
import 'customer_statement_screen.dart';
import 'widgets/customer_detail_sheet.dart';
import 'widgets/customer_payment_sheet.dart';

enum DebtsFilterTab {
  all,
  overLimit,
  aged90Plus,
}

class DebtsOverviewScreen extends ConsumerStatefulWidget {
  const DebtsOverviewScreen({super.key});

  static Route<void> route() {
    return MaterialPageRoute(builder: (_) => const DebtsOverviewScreen());
  }

  @override
  ConsumerState<DebtsOverviewScreen> createState() => _DebtsOverviewScreenState();
}

class _DebtsOverviewScreenState extends ConsumerState<DebtsOverviewScreen> {
  DebtsFilterTab _selectedTab = DebtsFilterTab.all;
  String _searchQuery = '';

  Future<void> _callPhone(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\s+'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر فتح تطبيق الاتصال للهاتف: $phone'),
          backgroundColor: BrandColors.error,
        ),
      );
    }
  }

  Future<void> _openWhatsApp(String phone) async {
    // Normalize Egyptian number to international format (201...)
    var cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.startsWith('01')) {
      cleanPhone = '2$cleanPhone';
    }

    final uri = Uri.parse('https://wa.me/$cleanPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر فتح تطبيق واتساب للهاتف: $phone'),
          backgroundColor: BrandColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final debtsAsync = ref.watch(debtsOverviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المديونيات والأعمار', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث البيانات',
            onPressed: () => ref.invalidate(debtsOverviewProvider),
          ),
        ],
      ),
      body: debtsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: AppErrorView(
            message: 'تعذر تحميل بيانات المديونيات: $err',
            onRetry: () => ref.invalidate(debtsOverviewProvider),
          ),
        ),
        data: (data) {
          // Filter debtors by tab
          List<CustomerDebtItem> filteredList;
          switch (_selectedTab) {
            case DebtsFilterTab.all:
              filteredList = data.debtors;
              break;
            case DebtsFilterTab.overLimit:
              filteredList = data.overLimitDebtors;
              break;
            case DebtsFilterTab.aged90Plus:
              filteredList = data.aged90PlusDebtors;
              break;
          }

          // Search filter
          if (_searchQuery.trim().isNotEmpty) {
            final query = _searchQuery.trim().toLowerCase();
            filteredList = filteredList.where((d) {
              final nameMatch = d.name.toLowerCase().contains(query);
              final phoneMatch = d.phone != null && d.phone!.contains(query);
              return nameMatch || phoneMatch;
            }).toList();
          }

          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // Top Receivables Card
              _buildReceivablesCard(data),
              const SizedBox(height: 12),

              // 4 Aging Buckets Cards Row
              _buildAgingBucketsRow(data),
              const SizedBox(height: 16),

              // Search Bar
              TextField(
                decoration: InputDecoration(
                  hintText: 'بحث في المدينين بالاسم أو الهاتف...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(() => _searchQuery = ''),
                        )
                      : null,
                  filled: true,
                  fillColor: BrandColors.paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BrandRadii.input),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
              const SizedBox(height: 10),

              // Filter Tabs
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: Text('جميع المدينين (${data.debtorCount})'),
                      selected: _selectedTab == DebtsFilterTab.all,
                      onSelected: (_) => setState(() => _selectedTab = DebtsFilterTab.all),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: Text('تجاوز الحد (${data.overLimitCount})'),
                      selected: _selectedTab == DebtsFilterTab.overLimit,
                      selectedColor: BrandColors.warningContainer.withValues(alpha: 0.6),
                      onSelected: (_) => setState(() => _selectedTab = DebtsFilterTab.overLimit),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: Text('متأخرة 90+ يوم (${data.aged90PlusDebtors.length})'),
                      selected: _selectedTab == DebtsFilterTab.aged90Plus,
                      selectedColor: BrandColors.error.withValues(alpha: 0.15),
                      checkmarkColor: BrandColors.error,
                      onSelected: (_) => setState(() => _selectedTab = DebtsFilterTab.aged90Plus),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Debtors List Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'قائمة العملاء المدينين (${filteredList.length}):',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: BrandColors.ink,
                    ),
                  ),
                  const Text(
                    'مرتبة حسب الأكبر مديونية',
                    style: TextStyle(
                      fontSize: 11,
                      color: BrandColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Empty State
              if (filteredList.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                  alignment: Alignment.center,
                  child: Column(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 54,
                        color: BrandColors.success.withValues(alpha: 0.6),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _searchQuery.isNotEmpty
                            ? 'لا توجد نتائج مطابقة لبحثك'
                            : _selectedTab == DebtsFilterTab.overLimit
                                ? 'لا يوجد عملاء تجاوزوا الحد الائتماني'
                                : _selectedTab == DebtsFilterTab.aged90Plus
                                    ? 'لا توجد مديونيات متأخرة أكثر من 90 يوماً'
                                    : 'لا توجد مديونيات مسجلة على العملاء',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),

              // Debtor Cards
              ...filteredList.map((debtor) => _buildDebtorCard(debtor)),

              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _buildReceivablesCard(DebtsOverviewData data) {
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'إجمالي المديونيات المستحقة',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.totalReceivables.format(),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.error,
                      ),
                    ),
                  ],
                ),
                CircleAvatar(
                  radius: 26,
                  backgroundColor: BrandColors.error.withValues(alpha: 0.1),
                  child: const Icon(
                    Icons.account_balance_wallet_outlined,
                    color: BrandColors.error,
                    size: 26,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildStatBadge(
                  label: 'المدينين',
                  value: '${data.debtorCount} عميل',
                ),
                _buildStatBadge(
                  label: 'تجاوز الحد',
                  value: '${data.overLimitCount} عميل',
                  isWarning: data.overLimitCount > 0,
                ),
                if (data.totalStoreCredits.isPositive)
                  _buildStatBadge(
                    label: 'أرصدة لهم',
                    value: data.totalStoreCredits.format(),
                    isSuccess: true,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBadge({
    required String label,
    required String value,
    bool isWarning = false,
    bool isSuccess = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: isWarning
                ? BrandColors.warning
                : isSuccess
                    ? BrandColors.success
                    : BrandColors.ink,
          ),
        ),
      ],
    );
  }

  Widget _buildAgingBucketsRow(DebtsOverviewData data) {
    return Row(
      children: [
        _buildBucketCard(
          title: '0 - 30 يوم',
          amount: data.bucket0to30,
          color: BrandColors.primary,
        ),
        const SizedBox(width: 8),
        _buildBucketCard(
          title: '31 - 60 يوم',
          amount: data.bucket31to60,
          color: BrandColors.secondary,
        ),
        const SizedBox(width: 8),
        _buildBucketCard(
          title: '61 - 90 يوم',
          amount: data.bucket61to90,
          color: BrandColors.warning,
        ),
        const SizedBox(width: 8),
        _buildBucketCard(
          title: '90+ يوم',
          amount: data.bucket90Plus,
          color: BrandColors.error,
          isCritical: data.bucket90Plus.isPositive,
        ),
      ],
    );
  }

  Widget _buildBucketCard({
    required String title,
    required Money amount,
    required Color color,
    bool isCritical = false,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: isCritical
              ? BrandColors.error.withValues(alpha: 0.08)
              : BrandColors.card,
          borderRadius: BorderRadius.circular(BrandRadii.card),
          border: Border.all(
            color: isCritical
                ? BrandColors.error.withValues(alpha: 0.4)
                : BrandColors.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isCritical ? BrandColors.error : BrandColors.onSurfaceVariant,
              ),
              maxLines: 1,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                amount.format(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDebtorCard(CustomerDebtItem debtor) {
    final customer = debtor.customer;
    final balance = debtor.balance;
    final limit = debtor.creditLimit;
    final aging = debtor.aging;

    final customerWithBalance = CustomerWithBalance(
      customer: customer,
      balance: balance,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: BorderSide(
          color: debtor.isOverLimit
              ? BrandColors.warning.withValues(alpha: 0.5)
              : BrandColors.outlineVariant,
          width: debtor.isOverLimit ? 1.5 : 1,
        ),
      ),
      color: BrandColors.card,
      child: InkWell(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        onTap: () async {
          await CustomerDetailSheet.show(context, customer: customerWithBalance);
          ref.invalidate(debtsOverviewProvider);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Name, Phone, and Balance
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: BrandColors.primaryContainer,
                    child: Text(
                      customer.name.isNotEmpty ? customer.name[0] : 'ع',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customer.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: BrandColors.ink,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (customer.phone != null && customer.phone!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            customer.phone!,
                            style: const TextStyle(
                              fontSize: 12,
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
                      Text(
                        balance.format(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.error,
                        ),
                      ),
                      if (limit != null)
                        Text(
                          'الحد: ${limit.format()}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: BrandColors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ],
              ),

              // Over-limit Banner
              if (debtor.isOverLimit) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: BrandColors.warningContainer,
                    borderRadius: BorderRadius.circular(BrandRadii.pill),
                    border: Border.all(
                      color: BrandColors.warning.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 14, color: BrandColors.warning),
                      const SizedBox(width: 4),
                      Text(
                        'تجاوز الحد الائتماني بمقدار ${debtor.overLimitAmount!.format()}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: BrandColors.warning,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 10),

              // Aging Breakdown Mini Row
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: BrandColors.paper,
                  borderRadius: BorderRadius.circular(BrandRadii.input),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildMiniAging('0-30 يوم', aging.bucket0to30),
                    _buildMiniAging('31-60 يوم', aging.bucket31to60),
                    _buildMiniAging('61-90 يوم', aging.bucket61to90),
                    _buildMiniAging('90+ يوم', aging.bucket90Plus, isAlert: aging.bucket90Plus.isPositive),
                  ],
                ),
              ),

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),

              // Quick Action Buttons Row
              Row(
                children: [
                  // Call Button
                  if (customer.phone != null && customer.phone!.isNotEmpty) ...[
                    IconButton(
                      icon: const Icon(Icons.phone_outlined, size: 20, color: BrandColors.primary),
                      tooltip: 'اتصال هاتفي',
                      onPressed: () => _callPhone(customer.phone!),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chat_outlined, size: 20, color: BrandColors.success),
                      tooltip: 'مراسلة واتساب',
                      onPressed: () => _openWhatsApp(customer.phone!),
                    ),
                  ],

                  const Spacer(),

                  // Quick Statement
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        CustomerStatementScreen.route(customer.id),
                      );
                    },
                    icon: const Icon(Icons.receipt_long_outlined, size: 16),
                    label: const Text('كشف حساب'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: BrandColors.secondary,
                    ),
                  ),

                  const SizedBox(width: 6),

                  // Quick Payment
                  ElevatedButton.icon(
                    onPressed: () async {
                      await CustomerPaymentSheet.show(context, customer: customerWithBalance);
                      ref.invalidate(debtsOverviewProvider);
                    },
                    icon: const Icon(Icons.payments_outlined, size: 16),
                    label: const Text('سداد'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BrandColors.primary,
                      foregroundColor: BrandColors.onPrimary,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BrandRadii.input),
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
  }

  Widget _buildMiniAging(String label, Money amount, {bool isAlert = false}) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            color: isAlert ? BrandColors.error : BrandColors.onSurfaceVariant,
            fontWeight: isAlert ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          amount.format(),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            color: isAlert ? BrandColors.error : BrandColors.ink,
          ),
        ),
      ],
    );
  }
}
