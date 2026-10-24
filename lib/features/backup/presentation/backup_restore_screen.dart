import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/role.dart';
import '../../../core/backup/backup_models.dart';
import '../../../core/backup/backup_providers.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/settings/settings_providers.dart';
import '../../reports/data/end_of_day_providers.dart';
import '../../reports/data/report_providers.dart';

class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  ConsumerState<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  bool _isCreating = false;

  String _formatDateTime(DateTime dt) {
    return DateFormat('yyyy/MM/dd HH:mm').format(dt);
  }

  Future<void> _handleCreateBackup(BackupService service) async {
    setState(() => _isCreating = true);
    try {
      final file = await service.createBackup(isAuto: false);
      ref.invalidate(localBackupsListProvider);
      ref.invalidate(lastBackupDateProvider);
      ref.invalidate(isBackupDueProvider);
      ref.invalidate(endOfDayChecklistProvider);

      if (!mounted) return;

      // Ask user if they wish to share immediately
      final shareNow = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('تم إنشاء النسخة الاحتياطية بنجاح'),
          content: const Text(
            'تم حفظ النسخة بنجاح على الجهاز.\n\nهل تود مشاركتها وحفظها على Google Drive أو إرسالها عبر WhatsApp؟',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لاحقاً'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.share, size: 18),
              label: const Text('مشاركة الآن'),
            ),
          ],
        ),
      );

      if (shareNow == true && mounted) {
        await service.shareBackup(file);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل إنشاء النسخة الاحتياطية: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  Future<void> _handlePickAndRestore(BackupService service, UserRole userRole) async {
    if (userRole != UserRole.owner) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('استرجاع البيانات متاح لمالك المحل فقط'),
          backgroundColor: BrandColors.error,
        ),
      );
      return;
    }

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.any,
      );

      if (files.isEmpty || files.first.path == null) return;
      final file = File(files.first.path!);

      if (!mounted) return;
      await _showRestoreDialog(service: service, file: file, userRole: userRole);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر فتح الملف: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    }
  }

  Future<void> _showRestoreDialog({
    required BackupService service,
    required File file,
    required UserRole userRole,
  }) async {
    BackupValidationSummary? summary;
    String? validationError;

    try {
      summary = await service.inspectBackupFile(file);
    } catch (e) {
      validationError = e.toString();
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => _RestoreDialogContent(
        file: file,
        summary: summary,
        validationError: validationError,
        onConfirmRestore: (word) async {
          Navigator.pop(dialogCtx);
          await _executeRestore(service, file, userRole, word);
        },
      ),
    );
  }

  Future<void> _executeRestore(
    BackupService service,
    File file,
    UserRole userRole,
    String word,
  ) async {
    try {
      await service.restoreBackup(
        backupFile: file,
        userRole: userRole,
        confirmationWord: word,
      );

      if (mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('تم استرجاع البيانات بنجاح'),
            content: const Text(
              'تم استرجاع قاعدة البيانات بالكامل.\nسيتم إعادة توجيهك لشاشة القفل لبدء العمل بالبيانات المسترجعة.',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/lock');
                },
                child: const Text('حسناً'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل استرجاع البيانات: $e'),
            backgroundColor: BrandColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(backupServiceProvider);
    final backupsAsync = ref.watch(localBackupsListProvider);
    final lastBackup = ref.watch(lastBackupDateProvider);
    final settingsRepo = ref.watch(settingsRepositoryProvider);
    final currentUser = ref.watch(currentUserProvider);
    final userRole = currentUser != null
        ? UserRole.fromValue(currentUser.role)
        : UserRole.owner;

    final isOwner = userRole == UserRole.owner;
    final autoBackupEnabled = settingsRepo.getBool('auto_backup_enabled', defaultValue: true);

    return Scaffold(
      backgroundColor: BrandColors.paper,
      appBar: AppBar(
        title: const Text(
          'النسخ الاحتياطي والاسترجاع',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث',
            onPressed: () => ref.refresh(localBackupsListProvider),
          ),
        ],
      ),
      body: service == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Status & Quick Backup Card
                  _buildStatusCard(lastBackup, () => _handleCreateBackup(service)),
                  const SizedBox(height: 16),

                  // 2. Auto Backup Settings Card
                  _buildAutoBackupCard(autoBackupEnabled, (val) async {
                    await settingsRepo.setBool('auto_backup_enabled', val);
                    setState(() {});
                  }),
                  const SizedBox(height: 20),

                  // 3. Local Copies Header
                  Row(
                    children: [
                      const Icon(Icons.folder_outlined, color: BrandColors.primary, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'النسخ الاحتياطية على الجهاز',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const Spacer(),
                      backupsAsync.when(
                        data: (list) => Text(
                          '${list.length} نسخة',
                          style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                        ),
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 4. Local Copies List
                  backupsAsync.when(
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (err, _) => Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: BrandColors.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text('خطأ أثناء قراءة النسخ: $err'),
                    ),
                    data: (list) => list.isEmpty
                        ? _buildEmptyBackupsView()
                        : _buildBackupsListView(list, service, isOwner, userRole),
                  ),
                  const SizedBox(height: 24),

                  // 5. Restore from file (owner only)
                  if (isOwner) ...[
                    const Divider(),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _handlePickAndRestore(service, userRole),
                      icon: const Icon(Icons.file_open_outlined),
                      label: const Text('استرجاع نسخة من ملف خارجي'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: BrandColors.primary, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'ملاحظة: استرجاع البيانات يتطلب صلاحية مالك المحل وكتابة كلمة تأكيد.',
                      style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildStatusCard(DateTime? lastBackup, VoidCallback onCreate) {
    final hasBackup = lastBackup != null;
    return Card(
      elevation: 0,
      color: BrandColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  hasBackup ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                  color: hasBackup ? BrandColors.success : const Color(0xFFE65100),
                  size: 36,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasBackup
                            ? 'آخر نسخة: ${_formatDateTime(lastBackup)}'
                            : 'لم يتم حفظ نسخة احتياطية بعد',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'ينصح بأخذ نسخة احتياطية يومياً ومشاركتها على Google Drive أو WhatsApp للحماية من تلف أو ضياع الهاتف.',
                        style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant, height: 1.3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isCreating ? null : onCreate,
                icon: _isCreating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.backup, size: 20),
                label: Text(
                  _isCreating ? 'جاري إنشاء النسخة...' : 'إنشاء نسخة احتياطية الآن',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: BrandColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAutoBackupCard(bool enabled, ValueChanged<bool> onChanged) {
    return Card(
      elevation: 0,
      color: BrandColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      child: SwitchListTile(
        title: const Text(
          'نسخ احتياطي تلقائي عند إغلاق الوردية',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: const Text(
          'يتم الاحتفاظ بآخر 7 نسخ محلياً في ذاكرة الهاتف',
          style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
        ),
        value: enabled,
        activeThumbColor: BrandColors.primary,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildEmptyBackupsView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: const Center(
        child: Text(
          'لا توجد نسخ احتياطية محفوظة محلياً بعد',
          style: TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 13),
        ),
      ),
    );
  }

  Widget _buildBackupsListView(
    List<BackupFileInfo> list,
    BackupService service,
    bool isOwner,
    UserRole userRole,
  ) {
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
        itemCount: list.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final item = list[index];
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: item.isAuto ? const Color(0xFFE0F2F1) : const Color(0xFFE8F5E9),
              child: Icon(
                item.isAuto ? Icons.autorenew : Icons.storage,
                color: item.isAuto ? const Color(0xFF00796B) : BrandColors.primary,
                size: 20,
              ),
            ),
            title: Text(
              item.fileName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${_formatDateTime(item.createdAt)} • ${item.formattedSize}${item.isAuto ? " • تلقائي" : ""}',
              style: const TextStyle(fontSize: 11, color: BrandColors.onSurfaceVariant),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.share, size: 20, color: BrandColors.primary),
                  tooltip: 'مشاركة',
                  onPressed: () => service.shareBackup(item.file),
                ),
                if (isOwner)
                  IconButton(
                    icon: const Icon(Icons.restore, size: 20, color: Color(0xFFC62828)),
                    tooltip: 'استرجاع',
                    onPressed: () => _showRestoreDialog(
                      service: service,
                      file: item.file,
                      userRole: userRole,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RestoreDialogContent extends StatefulWidget {
  const _RestoreDialogContent({
    required this.file,
    required this.summary,
    required this.validationError,
    required this.onConfirmRestore,
  });

  final File file;
  final BackupValidationSummary? summary;
  final String? validationError;
  final ValueChanged<String> onConfirmRestore;

  @override
  State<_RestoreDialogContent> createState() => _RestoreDialogContentState();
}

class _RestoreDialogContentState extends State<_RestoreDialogContent> {
  final _confirmController = TextEditingController();
  bool _canSubmit = false;

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.validationError != null || widget.summary == null;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(
            hasError ? Icons.error_outline : Icons.warning_amber_rounded,
            color: hasError ? BrandColors.error : const Color(0xFFE65100),
          ),
          const SizedBox(width: 8),
          const Text('استرجاع نسخة احتياطية', style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasError) ...[
              Text(
                'الملف غير صالح للاسترجاع:\n\n${widget.validationError}',
                style: const TextStyle(color: BrandColors.error, fontSize: 14),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandColors.paper,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE0E0E0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'معلومات النسخة المسترجعة:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text('• اسم المحل: ${widget.summary!.businessName}'),
                    Text('• عدد المنتجات: ${widget.summary!.productsCount} صنف'),
                    Text('• عدد الفواتير: ${widget.summary!.invoicesCount} فاتورة'),
                    if (widget.summary!.lastInvoiceDate != null)
                      Text(
                        '• تاريخ آخر فاتورة: ${DateFormat('yyyy/MM/dd HH:mm').format(widget.summary!.lastInvoiceDate!)}',
                      ),
                    Text('• إصدار المخطط: v${widget.summary!.schemaVersion}'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'تنبيه مهم جداً:\nسيتم استبدال قاعدة البيانات الحالية بالكامل بمحتويات هذا الملف. سيتم الاحتفاظ بنسخة أمان تلقائية قبل البدء.',
                style: TextStyle(
                  color: Color(0xFFC62828),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'للتأكيد، يرجى كتابة كلمة (استرجاع) في الحقل أدناه:',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _confirmController,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: 'اكتب: استرجاع',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onChanged: (val) {
                  setState(() {
                    _canSubmit = val.trim() == 'استرجاع';
                  });
                },
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        if (!hasError)
          FilledButton(
            onPressed: _canSubmit ? () => widget.onConfirmRestore(_confirmController.text) : null,
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC62828)),
            child: const Text('تأكيد الاسترجاع'),
          ),
      ],
    );
  }
}
