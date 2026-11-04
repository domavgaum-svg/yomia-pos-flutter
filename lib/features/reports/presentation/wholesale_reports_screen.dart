import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/permission.dart';
import '../../../core/auth/role.dart';
import '../../../core/money/money.dart';
import '../../../core/quantity/qty.dart';
import '../../../core/settings/settings_providers.dart';
import '../data/report_providers.dart';
import '../domain/models/report_models.dart';
import '../domain/models/wholesale_report_models.dart';
import '../domain/services/wholesale_report_export_builder.dart';

class WholesaleReportsScreen extends ConsumerStatefulWidget {
  const WholesaleReportsScreen({super.key});

  @override
  ConsumerState<WholesaleReportsScreen> createState() => _WholesaleReportsScreenState();
}

class _WholesaleReportsScreenState extends ConsumerState<WholesaleReportsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentPeriod = ref.watch(wholesaleReportPeriodProvider);
    final reportsAsync = ref.watch(wholesaleReportsDataProvider);

    final currentUser = ref.watch(currentUserProvider);
    final role = currentUser != null
        ? UserRole.fromValue(currentUser.role)
        : UserRole.owner;
    final flags = ref.watch(settingsRepositoryProvider).getFeatureFlags();
    final canViewCosts = ref.watch(permissionServiceProvider).hasPermission(
          role: role,
          permission: Permission.viewCostPricesProfit,
          flags: flags,
        );

    return Scaffold(
      backgroundColor: BrandColors.paper,
      appBar: AppBar(
        title: const Text(
          'تقارير الجملة والأرباح',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'تصدير التقارير (PDF / CSV)',
            onPressed: reportsAsync.hasValue && !_isExporting
                ? () => _showExportSheet(context, reportsAsync.value!, canViewCosts)
                : null,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(wholesaleReportsDataProvider),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: BrandColors.surface,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: BrandColors.primary,
              unselectedLabelColor: BrandColors.onSurfaceVariant,
              indicatorColor: BrandColors.primary,
              indicatorWeight: 3,
              labelStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
              unselectedLabelStyle: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
              tabs: const [
                Tab(icon: Icon(Icons.people_outline, size: 18), text: 'العملاء'),
                Tab(icon: Icon(Icons.inventory_2_outlined, size: 18), text: 'الأصناف والربحية'),
                Tab(icon: Icon(Icons.local_shipping_outlined, size: 18), text: 'الموردين'),
                Tab(icon: Icon(Icons.account_balance_wallet_outlined, size: 18), text: 'رأس المال والديون'),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // 1. Period Selector Chips
          _buildPeriodSelector(currentPeriod),

          // 2. Data Content
          Expanded(
            child: reportsAsync.when(
              data: (data) => _buildBody(data, canViewCosts),
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (err, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 48, color: BrandColors.error),
                      const SizedBox(height: 12),
                      Text(
                        'تعذر تحميل التقارير: $err',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: 'Cairo', color: BrandColors.ink),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => ref.invalidate(wholesaleReportsDataProvider),
                        icon: const Icon(Icons.refresh),
                        label: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodSelector(ReportPeriodType currentPeriod) {
    return Container(
      color: BrandColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildPeriodChip('اليوم', ReportPeriodType.today, currentPeriod),
            const SizedBox(width: 8),
            _buildPeriodChip('أمس', ReportPeriodType.yesterday, currentPeriod),
            const SizedBox(width: 8),
            _buildPeriodChip('هذا الأسبوع', ReportPeriodType.thisWeek, currentPeriod),
            const SizedBox(width: 8),
            _buildPeriodChip('هذا الشهر', ReportPeriodType.thisMonth, currentPeriod),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodChip(String label, ReportPeriodType type, ReportPeriodType selected) {
    final isSelected = type == selected;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) {
          ref.read(wholesaleReportPeriodProvider.notifier).setType(type);
        }
      },
      selectedColor: BrandColors.primaryContainer,
      labelStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? BrandColors.primary : BrandColors.ink,
      ),
      backgroundColor: BrandColors.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.pill),
        side: BorderSide(
          color: isSelected ? BrandColors.primary : BrandColors.outlineVariant,
        ),
      ),
    );
  }

  Widget _buildBody(WholesaleReportsData data, bool canViewCosts) {
    return Column(
      children: [
        // KPI Summary Bar
        _buildKpiSummaryBar(data, canViewCosts),

        // Tabs Content
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildCustomersTab(data.customerSales),
              _buildProductsTab(data.productSales, canViewCosts),
              _buildSuppliersTab(data.supplierReceipts),
              _buildCapitalTab(data, canViewCosts),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKpiSummaryBar(WholesaleReportsData data, bool canViewCosts) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(color: BrandColors.outlineVariant),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildKpiCard(
              title: 'صافي المبيعات',
              value: _formatMoney(data.totalNetSales),
              color: BrandColors.primary,
              icon: Icons.trending_up,
            ),
            if (canViewCosts) ...[
              _buildVerticalDivider(),
              _buildKpiCard(
                title: 'مجمل الربح',
                value: _formatMoney(data.totalGrossProfit),
                subtitle: 'هامش ${data.overallMarginPercent.toStringAsFixed(1)}%',
                color: BrandColors.success,
                icon: Icons.attach_money,
              ),
              _buildVerticalDivider(),
              _buildKpiCard(
                title: 'قيمة المخزون',
                value: _formatMoney(data.totalStockValuation),
                color: BrandColors.ink,
                icon: Icons.warehouse_outlined,
              ),
            ],
            _buildVerticalDivider(),
            _buildKpiCard(
              title: 'الآجل والديون',
              value: _formatMoney(data.totalReceivables),
              color: BrandColors.warning,
              icon: Icons.receipt_long_outlined,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerticalDivider() {
    return Container(
      height: 36,
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: BrandColors.outlineVariant,
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    String? subtitle,
    required Color color,
    required IconData icon,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10,
                color: BrandColors.onSurfaceVariant,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: BrandColors.success,
                ),
              ),
          ],
        ),
      ],
    );
  }

  // ===========================================================================
  // Tab 1: Customers
  // ===========================================================================

  Widget _buildCustomersTab(List<CustomerSalesReportItem> items) {
    if (items.isEmpty) {
      return _buildEmptyState('لا توجد مبيعات عملاء خلال هذه الفترة');
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isDebt = item.currentBalance.piasters > 0;
        final isCredit = item.currentBalance.piasters < 0;

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          color: BrandColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.card),
            side: const BorderSide(color: BrandColors.outlineVariant),
          ),
          child: ExpansionTile(
            shape: const Border(),
            leading: CircleAvatar(
              backgroundColor: BrandColors.primaryContainer,
              foregroundColor: BrandColors.primary,
              child: Text(
                '${index + 1}',
                style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            title: Text(
              item.customerName,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: BrandColors.ink,
              ),
            ),
            subtitle: Text(
              'صافي المبيعات: ${_formatMoney(item.netSales)} • ${item.invoicesCount} فواتير',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: BrandColors.onSurfaceVariant,
              ),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatMoney(item.currentBalance.abs()),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isDebt
                        ? BrandColors.error
                        : (isCredit ? BrandColors.success : BrandColors.onSurfaceVariant),
                  ),
                ),
                Text(
                  isDebt ? '(عليه)' : (isCredit ? '(له)' : 'خالص'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isDebt
                        ? BrandColors.error
                        : (isCredit ? BrandColors.success : BrandColors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  children: [
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    _buildDetailRow('إجمالي المبيعات:', _formatMoney(item.grossSales)),
                    _buildDetailRow('إجمالي المرتجعات:', _formatMoney(item.returnTotal), isNegative: true),
                    _buildDetailRow('المقبوض نقدًا:', _formatMoney(item.cashCollected)),
                    _buildDetailRow('المسحوب على الحساب (آجل):', _formatMoney(item.creditSold), isAlert: true),
                    if (item.phone != null && item.phone!.isNotEmpty)
                      _buildDetailRow('رقم الهاتف:', item.phone!),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => context.push('/customers/${item.customerId}/statement'),
                        icon: const Icon(Icons.receipt_outlined, size: 16),
                        label: const Text('كشف الحساب الكامل', style: TextStyle(fontFamily: 'Cairo')),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // Tab 2: Products
  // ===========================================================================

  Widget _buildProductsTab(List<ProductSalesReportItem> items, bool canViewCosts) {
    if (items.isEmpty) {
      return _buildEmptyState('لا توجد مبيعات أصناف خلال هذه الفترة');
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          color: BrandColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.card),
            side: const BorderSide(color: BrandColors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.productName,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: BrandColors.ink,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: BrandColors.paper,
                        borderRadius: BorderRadius.circular(BrandRadii.pill),
                        border: Border.all(color: BrandColors.outlineVariant),
                      ),
                      child: Text(
                        item.categoryName,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10,
                          color: BrandColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الكمية المباعة: ${_formatQty(item.soldQty)} ${item.unitName}',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        color: BrandColors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      'الإيراد: ${_formatMoney(item.netRevenue)}',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: BrandColors.primary,
                      ),
                    ),
                  ],
                ),
                if (canViewCosts) ...[
                  const SizedBox(height: 6),
                  const Divider(height: 1),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'التكلفة: ${_formatMoney(item.cogs)}',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          color: BrandColors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        'مجمل الربح: ${_formatMoney(item.grossProfit)} (${item.profitMarginPercent.toStringAsFixed(1)}%)',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: item.grossProfit.piasters >= 0 ? BrandColors.success : BrandColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // Tab 3: Suppliers
  // ===========================================================================

  Widget _buildSuppliersTab(List<SupplierReceiptsReportItem> items) {
    if (items.isEmpty) {
      return _buildEmptyState('لا توجد أذون استلام توريدات خلال هذه الفترة');
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          color: BrandColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.card),
            side: const BorderSide(color: BrandColors.outlineVariant),
          ),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: BrandColors.secondaryContainer,
              foregroundColor: BrandColors.onSecondaryContainer,
              child: Icon(Icons.local_shipping_outlined, size: 20),
            ),
            title: Text(
              item.supplierName,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: BrandColors.ink,
              ),
            ),
            subtitle: Text(
              '${item.receiptsCount} أذون استلام ${item.phone != null && item.phone!.isNotEmpty ? '• ${item.phone}' : ''}',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: BrandColors.onSurfaceVariant,
              ),
            ),
            trailing: Text(
              _formatMoney(item.totalCost),
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: BrandColors.ink,
              ),
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // Tab 4: Capital & Receivables
  // ===========================================================================

  Widget _buildCapitalTab(WholesaleReportsData data, bool canViewCosts) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildCapitalCard(
            title: 'قيمة بضاعة المخزن (بسعر الشراء)',
            amount: canViewCosts ? _formatMoney(data.totalStockValuation) : 'محمي بالصلاحيات',
            description: 'إجمالي قيمة جميع الأصناف المتوفرة حاليًا في المخازن بسعر التكلفة',
            icon: Icons.inventory,
            color: BrandColors.primary,
            onAction: () => context.push('/stock/items'),
            actionLabel: 'استعراض أرصدة المخزن',
          ),
          const SizedBox(height: 12),
          _buildCapitalCard(
            title: 'إجمالي ديون العملاء الآجلة (المستحقات)',
            amount: _formatMoney(data.totalReceivables),
            description: 'مجموع الأرصدة المدينة المستحقة على العملاء في دفاتر الحسابات',
            icon: Icons.account_balance,
            color: BrandColors.warning,
            onAction: () => context.push('/customers/debts'),
            actionLabel: 'كشف أعمار الديون والمطابقات',
          ),
          const SizedBox(height: 12),
          if (canViewCosts)
            _buildCapitalCard(
              title: 'صافي الربح الإجمالي للفترة',
              amount: _formatMoney(data.totalGrossProfit),
              description: 'الفارق بين صافي المبيعات وتكلفة البضاعة المباعة (COGS)',
              icon: Icons.savings_outlined,
              color: BrandColors.success,
            ),
        ],
      ),
    );
  }

  Widget _buildCapitalCard({
    required String title,
    required String amount,
    required String description,
    required IconData icon,
    required Color color,
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(color: BrandColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: BrandColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            amount,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              fontSize: 22,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              color: BrandColors.onSurfaceVariant,
            ),
          ),
          if (onAction != null && actionLabel != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.arrow_back, size: 16),
                label: Text(actionLabel, style: const TextStyle(fontFamily: 'Cairo')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isNegative = false, bool isAlert = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontFamily: 'Cairo', fontSize: 12, color: BrandColors.onSurfaceVariant)),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isNegative
                  ? BrandColors.error
                  : (isAlert ? BrandColors.warning : BrandColors.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, size: 48, color: BrandColors.outline),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: BrandColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // Export Handling (PDF & CSV)
  // ===========================================================================

  void _showExportSheet(BuildContext context, WholesaleReportsData data, bool canViewCosts) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      builder: (bottomSheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: Text(
                    'خيارات تصدير ومشاركة التقارير',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: BrandColors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: BrandColors.primaryContainer,
                    child: Icon(Icons.picture_as_pdf, color: BrandColors.primary),
                  ),
                  title: const Text('مشاركة تقرير PDF (A4 شامل)', style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                  subtitle: const Text('تقرير رسمي متكامل مع الجداول والأرباح والصفحات المتعددة', style: TextStyle(fontFamily: 'Cairo', fontSize: 11)),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _handleSharePdf(data, canViewCosts);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: BrandColors.secondaryContainer,
                    child: Icon(Icons.print, color: BrandColors.onSecondaryContainer),
                  ),
                  title: const Text('طباعة تقرير PDF مباشرة', style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                  subtitle: const Text('إرسال المستند إلى الطابعة المربوطة أو حفظه محليًا', style: TextStyle(fontFamily: 'Cairo', fontSize: 11)),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _handlePrintPdf(data, canViewCosts);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: BrandColors.successContainer,
                    child: Icon(Icons.table_chart, color: BrandColors.success),
                  ),
                  title: const Text('تصدير كشيت Excel / CSV شامل', style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                  subtitle: const Text('ملف متوافق مع إكسل بترميز UTF-8 مع بيانات العملاء والأصناف والتوريدات', style: TextStyle(fontFamily: 'Cairo', fontSize: 11)),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _handleShareCombinedCsv(data, canViewCosts);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleSharePdf(WholesaleReportsData data, bool canViewCosts) async {
    setState(() => _isExporting = true);
    try {
      final pdfService = ref.read(reportPdfServiceProvider);
      await pdfService.shareWholesaleReport(data: data, includeCosts: canViewCosts);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تصدير تقرير PDF: $e', style: const TextStyle(fontFamily: 'Cairo'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _handlePrintPdf(WholesaleReportsData data, bool canViewCosts) async {
    setState(() => _isExporting = true);
    try {
      final pdfService = ref.read(reportPdfServiceProvider);
      await pdfService.printWholesaleReport(data: data, includeCosts: canViewCosts);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر طباعة تقرير PDF: $e', style: const TextStyle(fontFamily: 'Cairo'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _handleShareCombinedCsv(WholesaleReportsData data, bool canViewCosts) async {
    setState(() => _isExporting = true);
    try {
      const builder = WholesaleReportExportBuilder.csv();
      final csvString = builder.buildCombinedCsv(data, includeCosts: canViewCosts);

      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/wholesale_report_${data.period.type.name}_${DateTime.now().millisecondsSinceEpoch}.csv');
      await file.writeAsString(csvString);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          text: 'تقرير مبيعات وأرباح الجملة - ${data.period.label}',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تصدير ملف CSV: $e', style: const TextStyle(fontFamily: 'Cairo'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  static String _formatMoney(Money money) {
    return '${(money.piasters / 100).toStringAsFixed(2)} ج.م';
  }

  static String _formatQty(Qty qty) {
    final val = qty.milli / 1000.0;
    if (val == val.roundToDouble()) {
      return val.toInt().toString();
    }
    return val.toStringAsFixed(2);
  }
}
