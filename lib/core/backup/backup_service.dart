import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../audit/audit_service.dart';
import '../auth/role.dart';
import '../db/app_database.dart';
import '../errors/app_exception.dart';
import '../settings/settings_keys.dart';
import '../settings/settings_repository.dart';
import '../utils/clock.dart';
import 'backup_models.dart';

class BackupService {
  BackupService({
    required this.db,
    required this.settingsRepo,
    required this.auditService,
    required this.clock,
    required this.backupDirectory,
    this.liveDbFile,
  });

  final AppDatabase db;
  final SettingsRepository settingsRepo;
  final AuditService auditService;
  final Clock clock;
  final Directory backupDirectory;
  final File? liveDbFile;

  static const List<int> sqliteHeaderBytes = [
    0x53, 0x51, 0x4C, 0x69, 0x74, 0x65, 0x20, 0x66,
    0x6F, 0x72, 0x6D, 0x61, 0x74, 0x20, 0x33, 0x00,
  ];

  /// 4-byte magic header for encrypted Yomia backup files: 'YOMB'
  static const List<int> encryptedHeaderMagic = [0x59, 0x4F, 0x4D, 0x42];

  /// Checks if [bytes] start with the magic signature for encrypted backups ('YOMB').
  static bool isEncryptedBackupBytes(List<int> bytes) {
    if (bytes.length < 4) return false;
    for (int i = 0; i < 4; i++) {
      if (bytes[i] != encryptedHeaderMagic[i]) return false;
    }
    return true;
  }

  /// Encrypts raw database bytes using AES-256-GCM with a PBKDF2-derived key from [password].
  Future<Uint8List> encryptDatabaseBytes(Uint8List plainBytes, String password) async {
    final rnd = math.Random.secure();
    final salt = Uint8List.fromList(List<int>.generate(16, (_) => rnd.nextInt(256)));

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 50000,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );

    final algorithm = AesGcm.with256bits();
    final nonce = algorithm.newNonce();
    final secretBox = await algorithm.encrypt(
      plainBytes,
      secretKey: secretKey,
      nonce: nonce,
    );

    final builder = BytesBuilder();
    builder.add(encryptedHeaderMagic); // 4 bytes: 'YOMB'
    builder.addByte(1); // 1 byte version: 1
    builder.add(salt); // 16 bytes: PBKDF2 salt
    builder.add(nonce); // 12 bytes: AES-GCM nonce
    builder.add(secretBox.mac.bytes); // 16 bytes: GCM authentication tag
    builder.add(secretBox.cipherText); // encrypted database bytes
    return builder.toBytes();
  }

  /// Decrypts encrypted backup bytes using AES-256-GCM and verifies authenticity.
  Future<Uint8List> decryptDatabaseBytes(Uint8List encryptedBytes, String password) async {
    if (!isEncryptedBackupBytes(encryptedBytes)) {
      throw const CorruptedBackupException('الملف ليس نسخة احتياطية مشفرة صالحة');
    }
    if (encryptedBytes.length < 4 + 1 + 16 + 12 + 16) {
      throw const CorruptedBackupException('الملف المشفر تالف أو غير مكتمل');
    }

    final version = encryptedBytes[4];
    if (version != 1) {
      throw const CorruptedBackupException('إصدار تشفير غير مدعوم');
    }

    final salt = encryptedBytes.sublist(5, 21);
    final nonce = encryptedBytes.sublist(21, 33);
    final macBytes = encryptedBytes.sublist(33, 49);
    final cipherText = encryptedBytes.sublist(49);

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 50000,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );

    final algorithm = AesGcm.with256bits();
    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );

    try {
      final decrypted = await algorithm.decrypt(
        secretBox,
        secretKey: secretKey,
      );
      return Uint8List.fromList(decrypted);
    } catch (_) {
      throw const IncorrectBackupPasswordException();
    }
  }

  /// Creates a consistent backup copy using SQLite's `VACUUM INTO`.
  /// If [password] is provided, the backup is encrypted with AES-256-GCM and saved with `.yomiabak` extension.
  Future<File> createBackup({bool isAuto = false, String? password}) async {
    if (!await backupDirectory.exists()) {
      await backupDirectory.create(recursive: true);
    }

    final now = clock.now();
    final timestampStr = DateFormat('yyyyMMdd_HHmm').format(now);
    final businessName = settingsRepo.getString(
      SettingsKeys.businessName,
      defaultValue: 'yomia',
    );
    final cleanBusinessName = businessName
        .trim()
        .replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');

    final schemaVer = db.schemaVersion;
    final prefix = isAuto ? 'yomia_auto' : 'yomia_${cleanBusinessName.isEmpty ? "pos" : cleanBusinessName}';
    final fileName = '${prefix}_${timestampStr}_v$schemaVer.db';
    final targetPath = p.join(backupDirectory.path, fileName);

    // If file with exact same minute already exists, add seconds suffix
    var finalPath = targetPath;
    if (await File(finalPath).exists()) {
      final secStr = DateFormat('yyyyMMdd_HHmmss').format(now);
      finalPath = p.join(backupDirectory.path, '${prefix}_${secStr}_v$schemaVer.db');
    }

    // Escape single quotes for SQLite statement
    final escapedPath = finalPath.replaceAll("'", "''");

    // Execute VACUUM INTO
    await db.customStatement("VACUUM INTO '$escapedPath';");

    final backupFile = File(finalPath);
    if (!await backupFile.exists() || await backupFile.length() == 0) {
      throw const CorruptedBackupException('فشل إنشاء ملف النسخة الاحتياطية');
    }

    // Verify integrity of the newly created backup
    final integrityOk = await verifyIntegrity(backupFile);
    if (!integrityOk) {
      await backupFile.delete();
      throw const CorruptedBackupException('الملف المنشأ غير صالح أو تالف');
    }

    File finalResultFile = backupFile;

    // Encrypt with AES-GCM if password provided
    if (password != null && password.trim().isNotEmpty) {
      final plainBytes = await backupFile.readAsBytes();
      final encryptedBytes = await encryptDatabaseBytes(plainBytes, password.trim());

      final encryptedPath = finalPath.replaceAll(RegExp(r'\.db$'), '.yomiabak');
      final encryptedFile = File(encryptedPath);
      await encryptedFile.writeAsBytes(encryptedBytes, flush: true);

      // Clean up plain vacuum file
      await backupFile.delete();
      finalResultFile = encryptedFile;
    }

    // Record last backup timestamp
    await settingsRepo.setString(SettingsKeys.lastBackupAt, now.toIso8601String());

    // Auto backup retention: keep the last 7
    await _enforceRetention(isAuto: isAuto);

    // Audit log
    await auditService.log(
      action: isAuto ? 'backup.auto_create' : 'backup.create',
      entity: 'backup',
      details: {
        'fileName': p.basename(finalResultFile.path),
        'sizeBytes': await finalResultFile.length(),
        'isAuto': isAuto,
        'isEncrypted': password != null && password.trim().isNotEmpty,
      },
    );

    return finalResultFile;
  }

  /// Lists all local backup files in the backup directory, newest first.
  Future<List<BackupFileInfo>> listLocalBackups() async {
    if (!await backupDirectory.exists()) return [];

    final entities = await backupDirectory.list().toList();
    final backupFiles = <BackupFileInfo>[];

    for (final entity in entities) {
      if (entity is File && (entity.path.endsWith('.db') || entity.path.endsWith('.yomiabak'))) {
        final stat = await entity.stat();
        final name = p.basename(entity.path);
        final isAuto = name.contains('_auto_');
        final isEncrypted = entity.path.endsWith('.yomiabak');
        backupFiles.add(
          BackupFileInfo(
            file: entity,
            fileName: name,
            sizeBytes: stat.size,
            createdAt: stat.modified,
            isAuto: isAuto,
            isEncrypted: isEncrypted,
          ),
        );
      }
    }

    backupFiles.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return backupFiles;
  }

  /// Shares the backup file via standard OS share sheet.
  Future<void> shareBackup(File backupFile) async {
    if (!await backupFile.exists()) {
      throw const NotFoundException(
        entity: 'backup',
        message: 'ملف النسخة الاحتياطية غير موجود',
      );
    }
    // ignore: deprecated_member_use
    await Share.shareXFiles(
      [XFile(backupFile.path)],
      text: 'نسخة احتياطية لقاعدة بيانات يومية (Yomia POS)',
      subject: p.basename(backupFile.path),
    );
  }

  /// Verifies SQLite integrity of a given database file.
  Future<bool> verifyIntegrity(File file) async {
    try {
      final sqliteDb = sqlite.sqlite3.open(file.path, mode: sqlite.OpenMode.readOnly);
      try {
        final result = sqliteDb.select('PRAGMA integrity_check;');
        final status = result.isNotEmpty ? result.first.values.first as String? : null;
        return status == 'ok';
      } finally {
        sqliteDb.close();
      }
    } catch (_) {
      return false;
    }
  }

  /// Validates and inspects an external or existing backup file before restoring.
  /// If the backup is encrypted, [password] must be provided to decrypt and inspect.
  Future<BackupValidationSummary> inspectBackupFile(File file, {String? password}) async {
    if (!await file.exists()) {
      throw const InvalidBackupFileException('الملف غير موجود');
    }

    final length = await file.length();
    if (length < 64) {
      throw const InvalidBackupFileException('الملف تالف أو فارغ (حجمه غير كافٍ)');
    }

    // Read initial 16 bytes to check whether it's plain SQLite or encrypted YOMB
    final headerBytes = await file.openRead(0, 16).first;
    if (headerBytes.length < 16) {
      throw const InvalidBackupFileException('الملف تالف أو غير صالح');
    }

    final isEncrypted = isEncryptedBackupBytes(headerBytes);
    File effectiveDbFile = file;
    File? tempDecryptedFile;

    if (isEncrypted) {
      if (password == null || password.trim().isEmpty) {
        throw const PasswordRequiredForBackupException();
      }
      final encryptedBytes = await file.readAsBytes();
      final plainBytes = await decryptDatabaseBytes(encryptedBytes, password.trim());

      final tempDir = Directory(p.join(backupDirectory.path, 'temp_inspect'));
      if (!await tempDir.exists()) await tempDir.create(recursive: true);
      tempDecryptedFile = File(p.join(tempDir.path, 'decrypted_${DateTime.now().millisecondsSinceEpoch}.db'));
      await tempDecryptedFile.writeAsBytes(plainBytes, flush: true);
      effectiveDbFile = tempDecryptedFile;
    } else {
      // Verify 16-byte SQLite header
      for (int i = 0; i < 16; i++) {
        if (headerBytes[i] != sqliteHeaderBytes[i]) {
          throw const InvalidBackupFileException('الملف المحدد ليس قاعدة بيانات صالحة');
        }
      }
    }

    sqlite.Database? sqliteDb;
    try {
      sqliteDb = sqlite.sqlite3.open(effectiveDbFile.path, mode: sqlite.OpenMode.readOnly);

      // 1. Integrity check
      final integrityResult = sqliteDb.select('PRAGMA integrity_check;');
      final integrityStatus =
          integrityResult.isNotEmpty ? integrityResult.first.values.first as String? : null;
      if (integrityStatus != 'ok') {
        throw CorruptedBackupException('فشل فحص سلامة الملف: $integrityStatus');
      }

      // 2. User version / Schema version
      final userVerResult = sqliteDb.select('PRAGMA user_version;');
      final userVersion =
          userVerResult.isNotEmpty ? userVerResult.first.values.first as int : 0;

      if (userVersion > db.schemaVersion) {
        throw NewerSchemaException(
          'حدّث التطبيق: هذه النسخة تم إنشاؤها بإصدار أحدث من التطبيق (إصدار $userVersion > ${db.schemaVersion})',
        );
      }

      // 3. Verify core tables exist
      final tablesResult = sqliteDb.select(
        "SELECT name FROM sqlite_master WHERE type='table';",
      );
      final tableNames = tablesResult.map((row) => row['name'] as String).toSet();
      final requiredTables = {'users', 'settings', 'products', 'invoices'};
      final missing = requiredTables.difference(tableNames);
      if (missing.isNotEmpty) {
        throw InvalidBackupFileException('الملف يفتقر إلى جداول أساسية: ${missing.join(', ')}');
      }

      // 4. Extract business name
      var businessName = 'يومية / Yomia';
      try {
        final bNameResult = sqliteDb.select(
          "SELECT value FROM settings WHERE key = 'business_name' LIMIT 1;",
        );
        if (bNameResult.isNotEmpty) {
          businessName = bNameResult.first['value'] as String? ?? businessName;
        }
      } catch (_) {}

      // 5. Products count
      var productsCount = 0;
      try {
        final prodCountResult = sqliteDb.select("SELECT COUNT(*) FROM products;");
        if (prodCountResult.isNotEmpty) {
          productsCount = prodCountResult.first.values.first as int;
        }
      } catch (_) {}

      // 6. Invoices count
      var invoicesCount = 0;
      try {
        final invCountResult = sqliteDb.select("SELECT COUNT(*) FROM invoices;");
        if (invCountResult.isNotEmpty) {
          invoicesCount = invCountResult.first.values.first as int;
        }
      } catch (_) {}

      // 7. Last invoice date
      DateTime? lastInvoiceDate;
      try {
        final lastInvResult = sqliteDb.select("SELECT MAX(created_at) FROM invoices;");
        if (lastInvResult.isNotEmpty) {
          final val = lastInvResult.first.values.first;
          if (val is int) {
            lastInvoiceDate = DateTime.fromMillisecondsSinceEpoch(val, isUtc: true);
          } else if (val is String) {
            lastInvoiceDate = DateTime.tryParse(val);
          }
        }
      } catch (_) {}

      return BackupValidationSummary(
        businessName: businessName,
        productsCount: productsCount,
        invoicesCount: invoicesCount,
        lastInvoiceDate: lastInvoiceDate,
        schemaVersion: userVersion,
        isValid: true,
        isEncrypted: isEncrypted,
      );
    } finally {
      sqliteDb?.close();
      if (tempDecryptedFile != null && await tempDecryptedFile.exists()) {
        await tempDecryptedFile.delete().catchError((_) => tempDecryptedFile!);
      }
    }
  }

  /// Restores a backup file over the target live database.
  /// If the backup is encrypted, [password] must be provided.
  Future<BackupValidationSummary> restoreBackup({
    required File backupFile,
    required UserRole userRole,
    required String confirmationWord,
    File? destinationDbFile,
    String? password,
  }) async {
    // 1. Role check: owner only
    if (userRole != UserRole.owner) {
      throw const PermissionDeniedException(
        permission: 'backup.restore',
        message: 'استرجاع النسخة الاحتياطية مقتصر على مالك المحل فقط',
      );
    }

    // 2. Typed confirmation word
    if (confirmationWord.trim() != 'استرجاع') {
      throw const BackupConfirmationException();
    }

    // 3. Inspect backup file thoroughly (handling decryption if encrypted)
    final summary = await inspectBackupFile(backupFile, password: password);

    final targetFile = destinationDbFile ?? liveDbFile;
    if (targetFile == null) {
      throw const BackupDestinationException();
    }

    String? preRestoreSafetyFileName;

    // 4. Pre-restore safety copy with VACUUM INTO (capturing WAL data)
    if (await targetFile.exists()) {
      final now = clock.now();
      final tsStr = DateFormat('yyyyMMdd_HHmmss').format(now);
      final preRestoreDir = Directory(p.join(backupDirectory.path, 'pre_restore'));
      if (!await preRestoreDir.exists()) {
        await preRestoreDir.create(recursive: true);
      }
      final preRestoreFile = p.join(preRestoreDir.path, 'pre_restore_$tsStr.db');
      final escapedPreRestore = preRestoreFile.replaceAll("'", "''");

      final targetSqlite = sqlite.sqlite3.open(targetFile.path);
      try {
        targetSqlite.execute("VACUUM INTO '$escapedPreRestore';");
      } finally {
        targetSqlite.close();
      }

      preRestoreSafetyFileName = p.basename(preRestoreFile);

      // Rotate pre_restore: keep latest 3
      final preList = await preRestoreDir.list().toList();
      final preFiles = preList.whereType<File>().toList();
      preFiles.sort((a, b) => a.statSync().modified.compareTo(b.statSync().modified));
      while (preFiles.length > 3) {
        final oldest = preFiles.removeAt(0);
        await oldest.delete();
      }
    }

    // 5. If backup is encrypted, decrypt into a staging file
    File stagingFile = backupFile;
    File? tempStagingFile;
    if (summary.isEncrypted) {
      final encryptedBytes = await backupFile.readAsBytes();
      final plainBytes = await decryptDatabaseBytes(encryptedBytes, password!.trim());
      final tempDir = Directory(p.join(backupDirectory.path, 'temp_restore'));
      if (!await tempDir.exists()) await tempDir.create(recursive: true);
      tempStagingFile = File(p.join(tempDir.path, 'staging_${DateTime.now().millisecondsSinceEpoch}.db'));
      await tempStagingFile.writeAsBytes(plainBytes, flush: true);
      stagingFile = tempStagingFile;
    }

    try {
      // 6. Close database connections before replacing file
      await db.close();

      // Remove WAL & SHM files alongside live DB
      final walFile = File('${targetFile.path}-wal');
      if (await walFile.exists()) await walFile.delete();
      final shmFile = File('${targetFile.path}-shm');
      if (await shmFile.exists()) await shmFile.delete();

      // Replace live DB with staging file
      await stagingFile.copy(targetFile.path);

      // 7. Write audit log 'backup.restore' directly into the newly restored SQLite DB
      try {
        final restoredSqlite = sqlite.sqlite3.open(targetFile.path);
        try {
          final nowEpoch = clock.now().millisecondsSinceEpoch;
          restoredSqlite.execute(
            "INSERT INTO audit_logs (action, entity, user_id, details, created_at) "
            "VALUES ('backup.restore', 'backup', NULL, ?, ?);",
            [
              jsonEncode({
                'sourceBackup': p.basename(backupFile.path),
                'preRestoreSafetyCopy': preRestoreSafetyFileName,
                'isEncrypted': summary.isEncrypted,
                'restoredAt': clock.now().toIso8601String(),
              }),
              nowEpoch,
            ],
          );
        } finally {
          restoredSqlite.close();
        }
      } catch (_) {}
    } finally {
      if (tempStagingFile != null && await tempStagingFile.exists()) {
        await tempStagingFile.delete().catchError((_) => tempStagingFile!);
      }
    }

    return summary;
  }

  /// Retains at most 7 auto backups, deleting older ones.
  Future<void> _enforceRetention({required bool isAuto}) async {
    try {
      final backups = await listLocalBackups();
      final autoBackups = backups.where((b) => b.isAuto).toList();

      if (autoBackups.length > 7) {
        final toDelete = autoBackups.sublist(7);
        for (final item in toDelete) {
          if (await item.file.exists()) {
            await item.file.delete();
          }
        }
      }
    } catch (_) {}
  }
}
