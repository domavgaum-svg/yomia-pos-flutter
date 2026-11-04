import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/backup/backup_models.dart';
import 'package:kashir_pos/core/backup/backup_providers.dart';
import 'package:kashir_pos/core/backup/backup_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/backup/presentation/backup_restore_screen.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;

import '../../helpers/test_db.dart';

class FakeCurrentUserNotifier extends CurrentUserNotifier {
  FakeCurrentUserNotifier(this._user);
  final User? _user;

  @override
  User? build() => _user;
}

class FakeBackupService extends BackupService {
  FakeBackupService({
    required super.db,
    required super.settingsRepo,
    required super.auditService,
    required super.clock,
    required super.backupDirectory,
    super.liveDbFile,
  });

  bool createBackupCalled = false;

  @override
  Future<File> createBackup({bool isAuto = false, String? password}) async {
    createBackupCalled = true;
    final file = File(p.join(backupDirectory.path, 'sample_created.db'));
    file.writeAsStringSync('backup data');
    await settingsRepo.setString(SettingsKeys.lastBackupAt, clock.now().toIso8601String());
    return file;
  }
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late FakeBackupService backupService;
  late Directory tempBackupDir;
  late File liveDbFile;
  late User testOwner;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime(2026, 10, 24, 15, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setString(SettingsKeys.businessName, 'سوبرماركت النيل');

    auditService = AuditService(db: db, clock: clock);

    tempBackupDir = Directory(
      p.join(Directory.systemTemp.path, 'yomia_widget_backups_${DateTime.now().microsecondsSinceEpoch}'),
    );
    await tempBackupDir.create(recursive: true);

    liveDbFile = File(p.join(tempBackupDir.path, 'live_test.sqlite'));
    await liveDbFile.writeAsString('initial live db content');

    backupService = FakeBackupService(
      db: db,
      settingsRepo: settingsRepo,
      auditService: auditService,
      clock: clock,
      backupDirectory: tempBackupDir,
      liveDbFile: liveDbFile,
    );

    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner-1',
            name: 'أحمد المالك',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    testOwner = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();
  });

  tearDown(() async {
    await db.close();
    if (await tempBackupDir.exists()) {
      try {
        await tempBackupDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  Widget createWidgetUnderTest({List<BackupFileInfo>? initialBackups = const []}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        backupDirectoryProvider.overrideWith((ref) => tempBackupDir),
        liveDatabaseFileProvider.overrideWith((ref) => liveDbFile),
        backupServiceProvider.overrideWithValue(backupService),
        localBackupsListProvider.overrideWith((ref) => Future.value(initialBackups ?? const [])),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testOwner)),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        supportedLocales: [Locale('ar'), Locale('en')],
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: BackupRestoreScreen(),
      ),
    );
  }

  group('BackupRestoreScreen Widget Tests', () {
    testWidgets('renders screen with status card and empty backups view initially',
        (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('النسخ الاحتياطي والاسترجاع'), findsOneWidget);
      expect(find.text('لم يتم حفظ نسخة احتياطية بعد'), findsOneWidget);
      expect(find.text('إنشاء نسخة احتياطية الآن'), findsOneWidget);
      expect(find.text('نسخ احتياطي تلقائي عند إغلاق الوردية'), findsOneWidget);
      expect(find.text('لا توجد نسخ احتياطية محفوظة محلياً بعد'), findsOneWidget);
      expect(find.text('استرجاع نسخة من ملف خارجي'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('tapping "إنشاء نسخة احتياطية الآن" creates backup and shows dialog',
        (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final createBtn = find.text('إنشاء نسخة احتياطية الآن');
      expect(createBtn, findsOneWidget);

      await tester.tap(createBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Success dialog shown
      expect(backupService.createBackupCalled, isTrue);
      expect(find.text('تم إنشاء النسخة الاحتياطية بنجاح'), findsOneWidget);
      expect(find.text('لاحقاً'), findsOneWidget);
      expect(find.text('مشاركة الآن'), findsOneWidget);

      // Dismiss dialog
      await tester.tap(find.text('لاحقاً'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Last backup date updated
      expect(settingsRepo.getString(SettingsKeys.lastBackupAt), isNotEmpty);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('renders list of local backup files when present', (tester) async {
      final sampleBackup = BackupFileInfo(
        file: File(p.join(tempBackupDir.path, 'sample_backup.db')),
        fileName: 'kashir_pos_20261024_1500_v1.db',
        sizeBytes: 154000,
        createdAt: DateTime(2026, 10, 24, 15, 0),
        isAuto: false,
      );

      await tester.pumpWidget(createWidgetUnderTest(initialBackups: [sampleBackup]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('1 نسخة'), findsOneWidget);
      expect(find.text('kashir_pos_20261024_1500_v1.db'), findsOneWidget);
      expect(find.byIcon(Icons.share), findsOneWidget);
      expect(find.byIcon(Icons.restore), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
