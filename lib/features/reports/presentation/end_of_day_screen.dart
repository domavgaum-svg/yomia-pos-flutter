import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/backup/backup_providers.dart';
import '../../../core/money/money.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/utils/providers.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../stock/presentation/counts/stock_count_start_sheet.dart';
import '../data/end_of_day_providers.dart';
import '../data/report_providers.dart';
import '../domain/models/end_of_day_models.dart';
import '../domain/services/report_pdf_builder.dart';

class EndOfDayScreen extends ConsumerStatefulWidget {
  const EndOfDayScreen({super.key});

  @override
  ConsumerState<EndOfDayScreen> createState() => _EndOfDayScreenState();
}

class _EndOfDayScreenState extends ConsumerState<EndOfDayScreen> {
  bool _isBackingUp = false;

  Future<void> _handleBackupNow() async {
    setState(() => _isBackingUp = true);
    try {
      final backupService = ref.read(backupServiceProvider);
      if (backupService != null) {
        final backupFile = await backupService.createBackup();
        ref.invalidate(localBackupsListProvider);
        ref.invalidate(endOfDayChecklistProvider);
        ref.invalidate(isBackupDueProvider);

        if (mounted) {
          final fileName = backupFile.path.split(Platform.pathSeparator).last;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم أخذ وحفظ نسخة احتياطية بنجاح: $fileName'),
              backgroundColor: BrandColors.success,
              duration: const Duration(seconds: 4),
              action: SnackBarAction(
                label: 'مشاركة',
                textColor: Colors.white,
                onPressed: () => backupService.shareBackup(backupFile),
              ),
            ),
          );
        }
      } else {
        final settingsRepo = ref.read(settingsRepositoryProvider);
        final clock = ref.read(clockProvider);
        final nowIso = clock.now().toIso8601String();
        await settingsRepo.setString(SettingsKeys.lastBackupAt, nowIso);

        ref.invalidate(endOfDayChecklistProvider);
        ref.invalidate(isBackupDueProvider);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم تسجيل النسخة الاحتياطية لليوم بنجاح'),
              backgroundColor: BrandColors.success,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل أخذ النسخة الاحتياطية: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isBackingUp = false);
      }
    }
  }

  Future<void> _showFormatPickerAndShare(EndOfDayChecklistData data) async {
    final pdfService = ref.read(reportPdfServiceProvider);
    final layout = await showAppSheet<ReportPdfLayout>(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'اختر مقاس تقرير اليوم',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.receipt_long, color: BrandColors.primary),
              title: const Text('طابعة فواتير حرارية (80 مم)'),
              subtitle: const Text('مناسب للطباعة السريعة على ورق الكاشير'),
              onTap: () => Navigator.pop(context, ReportPdfLayout.thermal80mm),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf, color: BrandColors.primary),
              title: const Text('تقرير قياسي مجمع (A4)'),
              subtitle: const Text('مناسب للحفظ والمشاركة مع المحاسب أو المالك'),
              onTap: () => Navigator.pop(context, ReportPdfLayout.a4),
            ),
          ],
        ),
      ),
    );

    if (layout == null) return;

    try {
      await pdfService.shareDayReport(data: data.dayReport, layout: layout);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر مشاركة التقرير: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    }
  }

  Future<void> _showFormatPickerAndPrint(EndOfDayChecklistData data) async {
    final pdfService = ref.read(reportPdfServiceProvider);
    final layout = await showAppSheet<ReportPdfLayout>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اختر مقاس الطباعة',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.receipt_long, color: BrandColors.primary),
                title: const Text('طابعة فواتير حرارية (80 مم)'),
                onTap: () => Navigator.pop(context, ReportPdfLayout.thermal80mm),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf, color: BrandColors.primary),
                title: const Text('تقرير ورقي A4'),
                onTap: () => Navigator.pop(context, ReportPdfLayout.a4),
              ),
            ],
          ),
        ),
      ),
    );

    if (layout == null) return;

    try {
      await pdfService.printDayReport(data: data.dayReport, layout: layout);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر إرسال أمر الطباعة: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final checklistAsync = ref.watch(endOfDayChecklistProvider);

    return Scaffold(
      backgroundColor: BrandColors.paper,
      appBar: AppBar(
        title: const Text(
          'نهاية اليوم',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.backup_outlined),
            tooltip: 'إدارة النسخ الاحتياطية',
            onPressed: () => context.push('/backup'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث البيانات',
            onPressed: () => ref.refresh(endOfDayChecklistProvider),
          ),
        ],
      ),
      body: checklistAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: BrandColors.error),
                const SizedBox(height: 16),
                Text('حدث خطأ أثناء تحميل بيانات نهاية اليوم: $err'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.refresh(endOfDayChecklistProvider),
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ),
        data: (data) => _EndOfDayContent(
          data: data,
          isBackingUp: _isBackingUp,
          onBackupNow: _handleBackupNow,
          onSharePdf: () => _showFormatPickerAndShare(data),
          onPrintPdf: () => _showFormatPickerAndPrint(data),
        ),
      ),
    );
  }
}

class _EndOfDayContent extends StatelessWidget {
  const _EndOfDayContent({
    required this.data,
    required this.isBackingUp,
    required this.onBackupNow,
    required this.onSharePdf,
    required this.onPrintPdf,
  });

  final EndOfDayChecklistData data;
  final bool isBackingUp;
  final VoidCallback onBackupNow;
  final VoidCallback onSharePdf;
  final VoidCallback onPrintPdf;

  String _formatDateTime(DateTime dt) {
    return DateFormat('yyyy/MM/dd HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Overall Status Banner
          _buildStatusBanner(context),
          const SizedBox(height: 12),

          // Informative helper tip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: BrandColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BrandColors.outlineVariant),
            ),
            child: const Row(
              children: [
                Icon(Icons.lightbulb_outline, size: 22, color: BrandColors.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'خطوات إغلاق اليوم: أغلق الورديات المفتوحة، واحفظ نسخة احتياطية للبيانات، ثم شارك أو اطبع تقرير اليوم.',
                    style: TextStyle(fontSize: 13, height: 1.4, color: BrandColors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 2. Checklist Section Header
          const Row(
            children: [
              Icon(Icons.checklist, size: 20, color: BrandColors.primary),
              SizedBox(width: 8),
              Text(
                'قائمة مهام نهاية اليوم',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildChecklistCards(context),
          const SizedBox(height: 24),

          // 3. Day Summary Section Header
          const Row(
            children: [
              Icon(Icons.analytics_outlined, size: 20, color: BrandColors.primary),
              SizedBox(width: 8),
              Text(
                'ملخص أداء اليوم',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildSummaryCards(context),
          const SizedBox(height: 24),

          // 4. Shifts Breakdown Table
          if (data.dayReport.shifts.isNotEmpty) ...[
            const Row(
              children: [
                Icon(Icons.history_toggle_off, size: 20, color: BrandColors.primary),
                SizedBox(width: 8),
                Text(
                  'ورديات اليوم',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildShiftsList(context),
            const SizedBox(height: 24),
          ],

          // 5. Action Buttons
          _buildActionButtons(context),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(BuildContext context) {
    final isReady = data.isReadyToCloseDay;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isReady ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isReady ? BrandColors.success : const Color(0xFFFFB74D),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isReady ? Icons.check_circle : Icons.warning_amber_rounded,
            color: isReady ? BrandColors.success : const Color(0xFFE65100),
            size: 36,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isReady ? 'جاهز لإغلاق اليوم بنجاح' : 'مهام متبقية قبل الإغلاق',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isReady ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isReady
                      ? 'جميع ورديات اليوم مقفولة، وتم حفظ نسخة احتياطية من البيانات.'
                      : 'يرجى التأكد من إغلاق الورديات المفتوحة وأخذ نسخة احتياطية.',
                  style: const TextStyle(fontSize: 13, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistCards(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Column(
        children: [
          // Item 1: Shifts Task
          _buildChecklistItem(
            icon: data.allShiftsClosed ? Icons.check_circle : Icons.error_outline,
            iconColor: data.allShiftsClosed ? BrandColors.success : BrandColors.error,
            title: 'إغلاق جميع الورديات',
            subtitle: data.allShiftsClosed
                ? 'جميع ورديات اليوم مقفولة'
                : 'يوجد ${data.openShiftsCount} وردية مفتوحة حالياً',
            subtitleColor:
                data.allShiftsClosed ? BrandColors.onSurfaceVariant : BrandColors.error,
            trailing: data.allShiftsClosed
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'مكتملة',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  )
                : FilledButton(
                    onPressed: () => context.push('/shift'),
                    style: FilledButton.styleFrom(
                      backgroundColor: BrandColors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: const Size(96, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'إغلاق الوردية',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
          ),
          const Divider(height: 1, indent: 14, endIndent: 14),

          // Item 2: Stock Count Task (Optional)
          _buildChecklistItem(
            icon: data.isStockCountDoneToday
                ? Icons.check_circle
                : Icons.inventory_2_outlined,
            iconColor: data.isStockCountDoneToday
                ? BrandColors.success
                : BrandColors.primary,
            title: 'جرد المخزن (اختياري)',
            subtitle: data.isStockCountDoneToday
                ? 'تم اعتماد جرد اليوم'
                : (data.lastStockCountDate != null
                    ? 'آخر جرد: ${_formatDateTime(data.lastStockCountDate!)}'
                    : 'لم يتم إجراء جرد بعد'),
            subtitleColor: BrandColors.onSurfaceVariant,
            trailing: data.isStockCountDoneToday
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'تم الجرد',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  )
                : OutlinedButton(
                    onPressed: () => StockCountStartSheet.show(context),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: BrandColors.primary),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: const Size(80, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'بدء جرد',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: BrandColors.primary,
                      ),
                    ),
                  ),
          ),
          const Divider(height: 1, indent: 14, endIndent: 14),

          // Item 3: Backup Task
          _buildChecklistItem(
            icon: data.isBackupDoneToday
                ? Icons.check_circle
                : Icons.cloud_upload_outlined,
            iconColor: data.isBackupDoneToday
                ? BrandColors.success
                : const Color(0xFFE65100),
            title: 'نسخة احتياطية للبيانات',
            subtitle: data.isBackupDoneToday
                ? 'تم حفظ نسخة احتياطية اليوم'
                : (data.lastBackupDate != null
                    ? 'آخر نسخة: ${_formatDateTime(data.lastBackupDate!)}'
                    : 'لم يتم حفظ نسخة اليوم'),
            subtitleColor: data.isBackupDoneToday
                ? BrandColors.onSurfaceVariant
                : const Color(0xFFE65100),
            trailing: data.isBackupDoneToday
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'محفوظة',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  )
                : (isBackingUp
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : OutlinedButton(
                        onPressed: onBackupNow,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFE65100)),
                          padding:
                              const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: const Size(80, 36),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'نسخ الآن',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFE65100),
                          ),
                        ),
                      )),
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Color subtitleColor,
    required Widget trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: subtitleColor),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing,
        ],
      ),
    );
  }

  Widget _buildSummaryCards(BuildContext context) {
    final metrics = data.dayReport.metrics;
    final diff = data.totalCashDifference;

    Color diffColor = BrandColors.success;
    String diffPrefix = '';
    if (diff.piasters < 0) {
      diffColor = BrandColors.error;
      diffPrefix = 'عجز ';
    } else if (diff.piasters > 0) {
      diffColor = const Color(0xFF1976D2);
      diffPrefix = 'زيادة ';
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'صافي المبيعات',
                value: metrics.netSales.format(),
                subtitle: 'إجمالي مبيعات اليوم',
                color: BrandColors.primary,
                bgColor: const Color(0xFFF1F8F5),
                icon: Icons.point_of_sale,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricCard(
                title: 'عدد الفواتير',
                value: '${metrics.invoicesCount} فاتورة',
                subtitle: 'فواتير تم تنفيذها',
                color: const Color(0xFF0288D1),
                bgColor: const Color(0xFFF0F7FB),
                icon: Icons.receipt_long,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'فارق الكاش',
                value: '$diffPrefix${diff.format()}',
                subtitle: diff.piasters == 0 ? 'الدرج متطابق تماماً' : 'فارق الدرج المحسوب',
                color: diffColor,
                bgColor: diff.piasters == 0
                    ? const Color(0xFFF1F8F5)
                    : (diff.piasters < 0 ? const Color(0xFFFDF2F2) : const Color(0xFFF0F7FB)),
                icon: Icons.account_balance_wallet,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricCard(
                title: 'المصروفات',
                value: metrics.expenses.format(),
                subtitle: 'إجمالي مسحوبات اليوم',
                color: const Color(0xFFC2185B),
                bgColor: const Color(0xFFFDF2F7),
                icon: Icons.money_off,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required Color bgColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E4E8), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: BrandColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShiftsList(BuildContext context) {
    return Card(
      elevation: 0,
      color: BrandColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: data.dayReport.shifts.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final shift = data.dayReport.shifts[index];
          final isOpen = shift.status == 'open';
          final diff = shift.difference ?? const Money(0);

          return ListTile(
            leading: CircleAvatar(
              backgroundColor: isOpen ? const Color(0xFFFFF3E0) : const Color(0xFFE8F5E9),
              child: Icon(
                isOpen ? Icons.lock_open : Icons.lock,
                color: isOpen ? const Color(0xFFE65100) : BrandColors.success,
                size: 20,
              ),
            ),
            title: Text(
              'وردية #${shift.shiftId} — ${shift.openerName}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              'المبيعات: ${shift.salesTotal.format()} • المتوقع: ${shift.expectedCash.format()}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  isOpen ? 'مفتوحة' : 'مغلقة',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isOpen ? const Color(0xFFE65100) : BrandColors.success,
                  ),
                ),
                if (!isOpen)
                  Text(
                    diff.piasters == 0
                        ? 'متطابق'
                        : (diff.piasters < 0
                            ? 'عجز ${diff.format()}'
                            : 'زيادة +${diff.format()}'),
                    style: TextStyle(
                      fontSize: 11,
                      color: diff.piasters == 0
                          ? BrandColors.success
                          : (diff.piasters < 0 ? BrandColors.error : BrandColors.primary),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: onSharePdf,
          icon: const Icon(Icons.share, size: 20),
          label: const Text('مشاركة تقرير اليوم (PDF)', style: TextStyle(fontSize: 15)),
          style: FilledButton.styleFrom(
            backgroundColor: BrandColors.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onPrintPdf,
          icon: const Icon(Icons.print, size: 20),
          label: const Text('طباعة التقرير', style: TextStyle(fontSize: 15)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            side: const BorderSide(color: BrandColors.primary, width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }
}
