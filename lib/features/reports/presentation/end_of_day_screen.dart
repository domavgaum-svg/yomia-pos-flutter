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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: BrandColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BrandColors.outlineVariant),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 20, color: BrandColors.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'خطوات إغلاق اليوم: أغلق الورديات المفتوحة، واحفظ نسخة احتياطية للبيانات، ثم شارك أو اطبع تقرير اليوم.',
                    style: TextStyle(fontSize: 12, height: 1.4, color: BrandColors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Checklist Section
          const Text(
            'قائمة مهام نهاية اليوم',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          _buildChecklistCard(context),
          const SizedBox(height: 20),

          // 3. Day Summary Section
          const Text(
            'ملخص أداء اليوم',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          _buildSummaryCards(context),
          const SizedBox(height: 16),

          // 4. Shifts Breakdown Table
          if (data.dayReport.shifts.isNotEmpty) ...[
            const Text(
              'ورديات اليوم',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            _buildShiftsList(context),
            const SizedBox(height: 20),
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
        color: isReady ? BrandColors.primaryContainer : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isReady ? BrandColors.primary : const Color(0xFFFFB74D),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isReady ? Icons.check_circle : Icons.warning_amber_rounded,
            color: isReady ? BrandColors.primary : const Color(0xFFE65100),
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
                    color: isReady ? BrandColors.primary : const Color(0xFFE65100),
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

  Widget _buildChecklistCard(BuildContext context) {
    return Card(
      elevation: 0,
      color: BrandColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            // Item 1: Shifts
            ListTile(
              leading: Icon(
                data.allShiftsClosed ? Icons.check_circle : Icons.cancel,
                color: data.allShiftsClosed ? BrandColors.success : BrandColors.error,
                size: 28,
              ),
              title: const Text(
                'إغلاق جميع الورديات',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                data.allShiftsClosed
                    ? 'جميع ورديات اليوم مقفولة'
                    : 'يوجد ${data.openShiftsCount} وردية مفتوحة حالياً',
                style: TextStyle(
                  color: data.allShiftsClosed ? BrandColors.onSurfaceVariant : BrandColors.error,
                ),
              ),
              trailing: data.allShiftsClosed
                  ? null
                  : FilledButton.tonal(
                      onPressed: () => context.push('/shift'),
                      child: const Text('إغلاق الوردية'),
                    ),
            ),
            const Divider(indent: 16, endIndent: 16),

            // Item 2: Stock Count (Optional)
            ListTile(
              leading: Icon(
                data.isStockCountDoneToday ? Icons.check_circle : Icons.inventory_2_outlined,
                color: data.isStockCountDoneToday ? BrandColors.success : BrandColors.primary,
                size: 28,
              ),
              title: const Text(
                'جرد المخزن (اختياري)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                data.isStockCountDoneToday
                    ? 'تم اعتماد جرد اليوم'
                    : (data.lastStockCountDate != null
                        ? 'آخر جرد: ${_formatDateTime(data.lastStockCountDate!)}'
                        : 'لم يتم إجراء جرد بعد'),
                style: const TextStyle(color: BrandColors.onSurfaceVariant),
              ),
              trailing: OutlinedButton(
                onPressed: () => StockCountStartSheet.show(context),
                child: const Text('بدء جرد'),
              ),
            ),
            const Divider(indent: 16, endIndent: 16),

            // Item 3: Backup
            ListTile(
              leading: Icon(
                data.isBackupDoneToday ? Icons.check_circle : Icons.backup_outlined,
                color: data.isBackupDoneToday ? BrandColors.success : const Color(0xFFE65100),
                size: 28,
              ),
              title: const Text(
                'نسخة احتياطية للبيانات',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                data.isBackupDoneToday
                    ? 'تم حفظ نسخة احتياطية اليوم'
                    : (data.lastBackupDate != null
                        ? 'آخر نسخة: ${_formatDateTime(data.lastBackupDate!)}'
                        : 'لم يتم حفظ نسخة اليوم'),
                style: TextStyle(
                  color: data.isBackupDoneToday ? BrandColors.onSurfaceVariant : const Color(0xFFE65100),
                ),
              ),
              trailing: isBackingUp
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : OutlinedButton(
                      onPressed: onBackupNow,
                      child: const Text('نسخ الآن'),
                    ),
            ),
          ],
        ),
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
              child: _buildMetricTile(
                title: 'صافي المبيعات',
                value: metrics.netSales.format(),
                color: BrandColors.primary,
                icon: Icons.point_of_sale,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricTile(
                title: 'عدد الفواتير',
                value: '${metrics.invoicesCount} فاتورة',
                color: const Color(0xFF0288D1),
                icon: Icons.receipt_long,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildMetricTile(
                title: 'فارق الكاش بالورديات',
                value: '$diffPrefix${diff.format()}',
                color: diffColor,
                icon: Icons.account_balance_wallet,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricTile(
                title: 'إجمالي المصروفات',
                value: metrics.expenses.format(),
                color: const Color(0xFFC2185B),
                icon: Icons.money_off,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required String title,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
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
