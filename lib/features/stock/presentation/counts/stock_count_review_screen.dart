import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/auth/role.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../catalog/data/catalog_providers.dart';
import '../../../reports/domain/services/report_pdf_builder.dart' show ReportPdfLayout;
import '../../data/stock_count_providers.dart';
import '../../data/stock_providers.dart';
import '../../domain/models/stock_count_models.dart';

class StockCountReviewScreen extends ConsumerStatefulWidget {
  const StockCountReviewScreen({
    required this.countId,
    super.key,
  });

  final int countId;

  @override
  ConsumerState<StockCountReviewScreen> createState() => _StockCountReviewScreenState();
}

class _StockCountReviewScreenState extends ConsumerState<StockCountReviewScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedTabIndex = 0;
  bool _isActionLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() => _selectedTabIndex = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showConfirmDialog(StockCountReviewData review) {
    UncountedPolicy selectedPolicy = UncountedPolicy.keep;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('تأكيد اعتماد وترحيل الجرد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'سيتم ترحيل الفروقات كتسويات مخزنية رسمية. بعد الاعتماد لا يمكن تعديل الجرد.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                if (review.scope == StockCountScope.full && review.uncountedProducts.isNotEmpty) ...[
                  const Divider(),
                  Text(
                    'يوجد ${review.uncountedProducts.length} صنف لم يتم جردها. اختر كيفية معالجتها:',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<UncountedPolicy>(
                    groupValue: selectedPolicy,
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedPolicy = val);
                    },
                    child: const Column(
                      children: [
                        RadioListTile<UncountedPolicy>(
                          value: UncountedPolicy.keep,
                          title: Text('اعتبارها كما هي بالمخزن', style: TextStyle(fontSize: 13)),
                          subtitle: Text('لن يتم إجراء أي تسوية عليها', style: TextStyle(fontSize: 11)),
                        ),
                        RadioListTile<UncountedPolicy>(
                          value: UncountedPolicy.zero,
                          title: Text('تصفير رصيدها (اعتبارها صفراً)', style: TextStyle(fontSize: 13, color: BrandColors.error)),
                          subtitle: Text('سيتم تسوية رصيد كل صنف غير مجرود إلى 0', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              child: const Text('إلغاء'),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: BrandColors.brandGreen),
              child: const Text('تأكيد الترحيل النهائي'),
              onPressed: () async {
                Navigator.of(ctx).pop();
                await _performConfirm(selectedPolicy);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _performConfirm(UncountedPolicy policy) async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('يجب تسجيل الدخول أولاً لتأكيد الجرد'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
      return;
    }

    setState(() => _isActionLoading = true);
    try {
      await ref.read(stockCountServiceProvider).confirmCount(
            countId: widget.countId,
            userId: user.id,
            userRole: UserRole.fromValue(user.role),
            uncountedPolicy: policy,
          );

      // Invalidate all related providers to guarantee immediate UI refresh
      ref.invalidate(stockCountReviewDataProvider(widget.countId));
      ref.invalidate(stockCountDetailProvider(widget.countId));
      ref.invalidate(activeDraftStockCountProvider);
      ref.invalidate(pastStockCountsProvider);
      ref.invalidate(stockSummaryStreamProvider);
      ref.invalidate(productsStreamProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم اعتماد الجرد وترحيل التسويات المخزنية بنجاح'),
            backgroundColor: BrandColors.brandGreen,
          ),
        );
        // Navigate directly to the confirmed count details screen so the user sees the final variance report!
        context.go('/stock/counts/${widget.countId}/detail');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ أثناء الاعتماد: $e'), backgroundColor: BrandColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  void _showCancelDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الجرد'),
        content: const Text(
          'هل أنت متأكد من إلغاء مسودة الجرد؟ لن يتم تطبيق أي حركات تسوية على المخزن.',
        ),
        actions: [
          TextButton(
            child: const Text('تراجع'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BrandColors.error),
            child: const Text('تأكيد الإلغاء'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final user = ref.read(currentUserProvider);
              if (user == null) return;

              await ref.read(stockCountServiceProvider).cancelCount(
                    countId: widget.countId,
                    userId: user.id,
                    userRole: UserRole.fromValue(user.role),
                  );

              ref.invalidate(activeDraftStockCountProvider);
              ref.invalidate(pastStockCountsProvider);
              ref.invalidate(stockCountReviewDataProvider(widget.countId));
              ref.invalidate(stockCountDetailProvider(widget.countId));
              ref.invalidate(stockCountItemsProvider(widget.countId));
              ref.invalidate(stockSummaryStreamProvider);
              ref.invalidate(productsStreamProvider);

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم إلغاء الجرد')),
                );
                context.go('/stock/counts');
              }
            },
          ),
        ],
      ),
    );
  }

  void _showPdfOptions(StockCountReviewData review) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تقرير الجرد (PDF)'),
        content: const Text('اختر صيغة التقرير للطباعة أو المشاركة:'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.print, size: 18),
            label: const Text('بون حراري (80 مم)'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(stockCountPdfServiceProvider).printStockCount(
                    data: review,
                    layout: ReportPdfLayout.thermal80mm,
                  );
            },
          ),
          FilledButton.icon(
            icon: const Icon(Icons.share, size: 18),
            label: const Text('مشاركة تقرير A4'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(stockCountPdfServiceProvider).shareStockCount(
                    data: review,
                    layout: ReportPdfLayout.a4,
                  );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reviewAsync = ref.watch(stockCountReviewDataProvider(widget.countId));

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('مراجعة نتائج الجرد'),
        actions: [
          reviewAsync.maybeWhen(
            data: (review) => IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              tooltip: 'تقرير PDF',
              onPressed: () => _showPdfOptions(review),
            ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: reviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('خطأ: $e')),
        data: (review) {
          final isDraft = review.status == StockCountStatus.draft;

          return Column(
            children: [
              // Summary KPI Header Cards
              Container(
                padding: const EdgeInsets.all(12),
                color: BrandColors.paper,
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        'قيمة العجز (-)',
                        review.totalShortageValue.format(),
                        '${review.shortages.length} صنف',
                        BrandColors.error,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryCard(
                        'قيمة الزيادة (+)',
                        review.totalOverageValue.format(),
                        '${review.overages.length} صنف',
                        BrandColors.brandGreen,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryCard(
                        'صافي الفارق',
                        review.netDiffValue.format(),
                        '${review.countedItems.length} مجرود',
                        BrandColors.info,
                      ),
                    ),
                  ],
                ),
              ),

              // Tab Bar
              TabBar(
                controller: _tabController,
                onTap: (idx) => setState(() => _selectedTabIndex = idx),
                tabs: [
                  Tab(text: 'الفروقات (${review.shortages.length + review.overages.length})'),
                  Tab(text: 'لم يتم جردها (${review.uncountedProducts.length})'),
                  Tab(text: 'الكل (${review.countedItems.length})'),
                ],
              ),

              // Tab Views (Rendered directly via selected index to avoid RTL blank issues)
              Expanded(
                child: Builder(
                  builder: (context) {
                    switch (_selectedTabIndex) {
                      case 1:
                        return _buildUncountedList(review);
                      case 2:
                        return _buildAllList(review);
                      case 0:
                      default:
                        return _buildDifferencesList(review);
                    }
                  },
                ),
              ),

              // Bottom Actions Bar
              if (isDraft)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: BrandColors.surface,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        offset: const Offset(0, -2),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: BrandColors.error),
                        onPressed: _showCancelDialog,
                        child: const Text('إلغاء الجرد'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppButton(
                          text: 'اعتماد وترحيل التسويات',
                          icon: Icons.check_circle,
                          isLoading: _isActionLoading,
                          onPressed: () => _showConfirmDialog(review),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSummaryCard(String label, String value, String subtitle, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(BrandRadii.card),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(subtitle, style: const TextStyle(fontSize: 10, color: BrandColors.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildDifferencesList(StockCountReviewData review) {
    final diffItems = [...review.shortages, ...review.overages];

    if (diffItems.isEmpty) {
      if (review.countedItems.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inventory_2_outlined, color: BrandColors.onSurfaceVariant, size: 54),
                SizedBox(height: 12),
                Text(
                  'لم يتم جرد أي صنف في هذه المسودة بعد',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 8),
                Text(
                  'ارجع لشاشة الجرد لمسح الباركود أو ابدأ بإدخال الكميات، كما يمكنك مراجعة الأصناف المطلوب جردها في التبويب الثاني (لم يتم جردها).',
                  style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle_outline, color: BrandColors.brandGreen, size: 54),
              const SizedBox(height: 12),
              Text(
                'تم جرد ${review.countedItems.length} صنف، وجميعها مطابقة تماماً لرصيد النظام!',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              const Text(
                'لا توجد أي فروقات عجز أو زيادة في الأصناف المجرودة.',
                style: TextStyle(fontSize: 13, color: BrandColors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: diffItems.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = diffItems[index];
        final sign = item.isOverage ? '+' : '';

        return ListTile(
          title: Text(item.productName, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(
            'النظام: ${item.systemQty.format()} | الفعلي: ${item.countedQty.format()} | الفارق: $sign${item.diffQty.format()}',
            style: const TextStyle(fontSize: 12),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                item.diffValue.format(),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: item.isShortage ? BrandColors.error : BrandColors.brandGreen,
                ),
              ),
              Text(
                item.isShortage ? 'عجز' : 'زيادة',
                style: TextStyle(fontSize: 11, color: item.isShortage ? BrandColors.error : BrandColors.brandGreen),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUncountedList(StockCountReviewData review) {
    if (review.uncountedProducts.isEmpty) {
      return const Center(child: Text('تم جرد جميع المنتجات النشطة بالكامل'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: review.uncountedProducts.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = review.uncountedProducts[index];
        return ListTile(
          title: Text(item.productName),
          subtitle: Text('رصيد النظام: ${item.currentStock.format()} ${item.unitName}'),
          trailing: Text(
            item.valuationCost.format(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      },
    );
  }

  Widget _buildAllList(StockCountReviewData review) {
    if (review.countedItems.isEmpty) {
      return const Center(child: Text('لم يتم إدخال أصناف بعد'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: review.countedItems.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = review.countedItems[index];
        return ListTile(
          title: Text(item.productName),
          subtitle: Text('نظام: ${item.systemQty.format()} | فعلي: ${item.countedQty.format()}'),
          trailing: Text(
            item.isMatched ? 'مطابق' : item.diffValue.format(),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: item.isMatched
                  ? BrandColors.brandGreen
                  : (item.isShortage ? BrandColors.error : BrandColors.brandGreen),
            ),
          ),
        );
      },
    );
  }
}
