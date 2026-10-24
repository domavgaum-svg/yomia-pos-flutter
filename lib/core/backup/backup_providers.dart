import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../audit/audit_providers.dart';
import '../settings/settings_keys.dart';
import '../settings/settings_providers.dart';
import '../utils/providers.dart';
import 'backup_models.dart';
import 'backup_service.dart';

final backupDirectoryProvider = FutureProvider<Directory>((ref) async {
  final docsDir = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(docsDir.path, 'backups'));
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir;
});

final liveDatabaseFileProvider = FutureProvider<File>((ref) async {
  final docsDir = await getApplicationDocumentsDirectory();
  return File(p.join(docsDir.path, 'kashir.sqlite'));
});

final backupServiceProvider = Provider<BackupService?>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final auditService = ref.watch(auditServiceProvider);
  final clock = ref.watch(clockProvider);
  final dirAsync = ref.watch(backupDirectoryProvider);
  final liveFileAsync = ref.watch(liveDatabaseFileProvider);

  if (dirAsync.value == null) return null;

  return BackupService(
    db: db,
    settingsRepo: settingsRepo,
    auditService: auditService,
    clock: clock,
    backupDirectory: dirAsync.value!,
    liveDbFile: liveFileAsync.value,
  );
});

final localBackupsListProvider = FutureProvider<List<BackupFileInfo>>((ref) async {
  final service = ref.watch(backupServiceProvider);
  if (service == null) return [];
  return service.listLocalBackups();
});

final lastBackupDateProvider = Provider<DateTime?>((ref) {
  final settingsRepo = ref.watch(settingsRepositoryProvider);
  final str = settingsRepo.getString(SettingsKeys.lastBackupAt);
  if (str.isEmpty) return null;
  return DateTime.tryParse(str);
});
