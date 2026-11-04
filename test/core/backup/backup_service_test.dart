import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/backup/backup_models.dart';
import 'package:kashir_pos/core/backup/backup_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late BackupService backupService;
  late Directory tempBackupDir;
  late File liveDbFile;

  late User testOwner;
  late int unitId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime(2026, 10, 24, 15, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setString(SettingsKeys.businessName, 'سوبرماركت البركة');

    auditService = AuditService(db: db, clock: clock);

    tempBackupDir = Directory(p.join(Directory.systemTemp.path, 'yomia_test_backups_${DateTime.now().microsecondsSinceEpoch}'));
    await tempBackupDir.create(recursive: true);

    liveDbFile = File(p.join(tempBackupDir.path, 'live_test.sqlite'));
    await liveDbFile.writeAsString('initial dummy live db content');

    backupService = BackupService(
      db: db,
      settingsRepo: settingsRepo,
      auditService: auditService,
      clock: clock,
      backupDirectory: tempBackupDir,
      liveDbFile: liveDbFile,
    );

    // Create owner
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

    // Create cashier
    await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier-1',
            name: 'محمد الكاشير',
            role: 'cashier',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    final units = await db.select(db.units).get();
    unitId = units.first.id;

    // Seed some products and an invoice
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-1',
            name: 'أرز مصري 1 كجم',
            nameSearch: 'ارز مصري 1 كجم',
            unitId: unitId,
            sellPrice: 3500, // 35.00 EGP
            costPrice: const drift.Value(2800),
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    final shiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-1',
            deviceId: 'dev-1',
            openedBy: testOwner.id,
            status: 'open',
            openedAt: clock.now(),
            openingCash: 5000,
          ),
        );

    await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-1',
            number: 'INV-000001',
            type: 'sale',
            status: const drift.Value('completed'),
            shiftId: shiftId,
            userId: testOwner.id,
            subtotal: 3500,
            total: 3500,
            paidAmount: 3500,
            creditAmount: 0,
            paymentMethod: const drift.Value('cash'),
            createdAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
    if (await tempBackupDir.exists()) {
      await tempBackupDir.delete(recursive: true);
    }
  });

  group('Fixture F9 — Backup Creation & Integrity', () {
    test('createBackup produces a valid SQLite database with correct naming and metadata',
        () async {
      final backupFile = await backupService.createBackup(isAuto: false);

      expect(await backupFile.exists(), isTrue);
      expect(await backupFile.length(), greaterThan(1024));

      // 1. Naming convention
      final fileName = p.basename(backupFile.path);
      expect(fileName, startsWith('yomia_'));
      expect(fileName, contains('_v${db.schemaVersion}.db'));

      // 2. Header check
      final headerBytes = await backupFile.openRead(0, 16).first;
      expect(
        headerBytes.sublist(0, 16),
        equals(BackupService.sqliteHeaderBytes),
      );

      // 3. Integrity check
      final integrityOk = await backupService.verifyIntegrity(backupFile);
      expect(integrityOk, isTrue);

      // 4. Recorded last backup timestamp
      final recordedAtStr = settingsRepo.getString(SettingsKeys.lastBackupAt);
      expect(recordedAtStr, isNotEmpty);
      expect(DateTime.tryParse(recordedAtStr)?.year, equals(clock.now().year));

      // 5. Audit log
      final logs = await (db.select(db.auditLogs)..where((t) => t.action.equals('backup.create'))).get();
      expect(logs, isNotEmpty);
    });

    test('retention keeps at most 7 auto backups and deletes older ones', () async {
      for (int i = 1; i <= 9; i++) {
        clock.advance(const Duration(minutes: 2));
        await backupService.createBackup(isAuto: true);
      }

      final localBackups = await backupService.listLocalBackups();
      final autoBackups = localBackups.where((b) => b.isAuto).toList();

      expect(autoBackups.length, equals(7));
    });
  });

  group('Fixture F9 — Backup Inspection & Validation', () {
    test('inspectBackupFile correctly extracts summary from valid backup', () async {
      final backupFile = await backupService.createBackup();
      final summary = await backupService.inspectBackupFile(backupFile);

      expect(summary.isValid, isTrue);
      expect(summary.businessName, equals('سوبرماركت البركة'));
      expect(summary.productsCount, greaterThanOrEqualTo(1));
      expect(summary.invoicesCount, equals(1));
      expect(summary.lastInvoiceDate, isNotNull);
      expect(summary.schemaVersion, equals(db.schemaVersion));
    });

    test('refuses non-sqlite file with InvalidBackupFileException', () async {
      final invalidFile = File(p.join(tempBackupDir.path, 'fake.db'));
      await invalidFile.writeAsString('This is not an SQLite database file at all!');

      expect(
        () => backupService.inspectBackupFile(invalidFile),
        throwsA(isA<InvalidBackupFileException>()),
      );
    });

    test('refuses newer schema version with NewerSchemaException', () async {
      // Create a valid SQLite file but set user_version higher than app's version
      final futureFile = File(p.join(tempBackupDir.path, 'future_v99.db'));
      final sqliteDb = sqlite.sqlite3.open(futureFile.path);
      sqliteDb.execute('PRAGMA user_version = 99;');
      sqliteDb.execute('CREATE TABLE users (id INTEGER);');
      sqliteDb.execute('CREATE TABLE settings (id INTEGER);');
      sqliteDb.execute('CREATE TABLE products (id INTEGER);');
      sqliteDb.execute('CREATE TABLE invoices (id INTEGER);');
      sqliteDb.close();

      expect(
        () => backupService.inspectBackupFile(futureFile),
        throwsA(isA<NewerSchemaException>()),
      );
    });
  });

  group('Fixture F9 — Restore & Authorization', () {
    test('restoreBackup throws PermissionDeniedException for non-owner role', () async {
      final backupFile = await backupService.createBackup();

      expect(
        () => backupService.restoreBackup(
          backupFile: backupFile,
          userRole: UserRole.cashier,
          confirmationWord: 'استرجاع',
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test('restoreBackup throws BackupConfirmationException when confirmation word is not exact', () async {
      final backupFile = await backupService.createBackup();

      expect(
        () => backupService.restoreBackup(
          backupFile: backupFile,
          userRole: UserRole.owner,
          confirmationWord: 'نعم',
        ),
        throwsA(isA<BackupConfirmationException>()),
      );
    });

    test('restoreBackup throws BackupDestinationException when destination file is missing', () async {
      final noDestService = BackupService(
        db: db,
        settingsRepo: settingsRepo,
        auditService: auditService,
        clock: clock,
        backupDirectory: tempBackupDir,
        liveDbFile: null,
      );
      final backupFile = await backupService.createBackup();

      expect(
        () => noDestService.restoreBackup(
          backupFile: backupFile,
          userRole: UserRole.owner,
          confirmationWord: 'استرجاع',
        ),
        throwsA(isA<BackupDestinationException>()),
      );
    });

    test('restoreBackup creates pre-restore copy via VACUUM INTO capturing WAL row, restores DB, and writes audit', () async {
      final backupFile = await backupService.createBackup();

      // Create a valid SQLite destination in WAL mode with un-checkpointed committed data in WAL
      final restoredDestination = File(p.join(tempBackupDir.path, 'restored_target.sqlite'));
      final targetSqlite = sqlite.sqlite3.open(restoredDestination.path);
      targetSqlite.execute('PRAGMA journal_mode = WAL;');
      targetSqlite.execute('PRAGMA wal_autocheckpoint = 0;');
      targetSqlite.execute('CREATE TABLE safety_check (id INTEGER PRIMARY KEY, note TEXT);');
      targetSqlite.execute("INSERT INTO safety_check (id, note) VALUES (1, 'wal_committed_row');");

      // Close to release locks so restoreBackup can open & replace cleanly
      targetSqlite.close();

      final summary = await backupService.restoreBackup(
        backupFile: backupFile,
        userRole: UserRole.owner,
        confirmationWord: 'استرجاع',
        destinationDbFile: restoredDestination,
      );

      expect(summary.isValid, isTrue);

      // 1. Restored destination is now an identical SQLite file
      expect(await restoredDestination.exists(), isTrue);
      final checkOk = await backupService.verifyIntegrity(restoredDestination);
      expect(checkOk, isTrue);

      // 2. Pre-restore safety copy was created via VACUUM INTO and contains the safety row
      final preRestoreDir = Directory(p.join(tempBackupDir.path, 'pre_restore'));
      expect(await preRestoreDir.exists(), isTrue);
      final preFiles = preRestoreDir.listSync().whereType<File>().toList();
      expect(preFiles, isNotEmpty);
      final safetyCopy = preFiles.first;

      final safetySqlite = sqlite.sqlite3.open(safetyCopy.path);
      final safetyRows = safetySqlite.select('SELECT note FROM safety_check WHERE id = 1;');
      expect(safetyRows.length, equals(1));
      expect(safetyRows.first['note'], equals('wal_committed_row'));
      safetySqlite.close();

      // 3. Restored database contains the 'backup.restore' audit record
      final restoredSqlite = sqlite.sqlite3.open(restoredDestination.path);
      final auditRows = restoredSqlite.select(
        "SELECT action, details FROM audit_logs WHERE action = 'backup.restore';",
      );
      expect(auditRows.length, greaterThanOrEqualTo(1));
      expect(auditRows.first['action'], equals('backup.restore'));
      final details = auditRows.first['details'] as String?;
      expect(details, contains('preRestoreSafetyCopy'));
      restoredSqlite.close();
    });

    test('AES-GCM encrypted backup: create with password, decrypt with correct/wrong password, and restore', () async {
      const password = 'SecretPassword123!';

      // 1. Create encrypted backup
      final encFile = await backupService.createBackup(password: password);
      expect(await encFile.exists(), isTrue);
      expect(encFile.path, endsWith('.yomiabak'));

      // 2. Verify magic header
      final headerBytes = await encFile.openRead(0, 4).first;
      expect(BackupService.isEncryptedBackupBytes(headerBytes), isTrue);

      // 3. Inspecting without password throws PasswordRequiredForBackupException
      expect(
        () => backupService.inspectBackupFile(encFile),
        throwsA(isA<PasswordRequiredForBackupException>()),
      );

      // 4. Inspecting with wrong password throws IncorrectBackupPasswordException
      expect(
        () => backupService.inspectBackupFile(encFile, password: 'WrongPassword'),
        throwsA(isA<IncorrectBackupPasswordException>()),
      );

      // 5. Inspecting with correct password succeeds
      final summary = await backupService.inspectBackupFile(encFile, password: password);
      expect(summary.isValid, isTrue);
      expect(summary.isEncrypted, isTrue);
      expect(summary.productsCount, equals(1));
      expect(summary.businessName, equals('سوبرماركت البركة'));

      // 6. Restore encrypted backup onto a new destination file
      final destFile = File(p.join(tempBackupDir.path, 'restored_from_encrypted.db'));
      final restoreSummary = await backupService.restoreBackup(
        backupFile: encFile,
        userRole: UserRole.owner,
        confirmationWord: 'استرجاع',
        destinationDbFile: destFile,
        password: password,
      );
      expect(restoreSummary.isValid, isTrue);
      expect(await destFile.exists(), isTrue);

      // Verify restored DB integrity
      final checkOk = await backupService.verifyIntegrity(destFile);
      expect(checkOk, isTrue);
    });
  });
}
