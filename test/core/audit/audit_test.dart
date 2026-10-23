import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_actions.dart';
import 'package:kashir_pos/core/audit/audit_providers.dart';
import 'package:kashir_pos/core/audit/audit_repository.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late AuditRepository auditRepository;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    auditRepository = AuditRepository(db);
    // Initialize DB
    await db.customSelect('SELECT 1;').get();
  });

  tearDown(() async {
    await db.close();
  });

  group('AuditService logging & transaction rollback', () {
    test('writes audit log and preserves non-sensitive details', () async {
      final id = await auditService.log(
        action: AuditActions.productPriceChange,
        entity: 'product',
        entityId: 42,
        details: {
          'old_price': 1000,
          'new_price': 1200,
        },
      );

      expect(id, isPositive);

      final logs = await auditRepository.getLogs();
      expect(logs.length, equals(1));

      final log = logs.first;
      expect(log.action, equals(AuditActions.productPriceChange));
      expect(log.entity, equals('product'));
      expect(log.entityId, equals(42));
      expect(log.createdAt, equals(clock.now().toUtc()));

      final decoded = jsonDecode(log.details!) as Map<String, dynamic>;
      expect(decoded['old_price'], equals(1000));
      expect(decoded['new_price'], equals(1200));
    });

    test('strips sensitive keys (PIN, password, secret, recovery code) from details', () async {
      await auditService.log(
        action: AuditActions.userUpdate,
        details: {
          'user_name': 'Ahmed',
          'pin': '1234',
          'pin_hash': 'abcdef',
          'pin_salt': 'salt123',
          'recovery_code': 'REC-9999',
          'password': 'pass',
        },
      );

      final logs = await auditRepository.getLogs();
      final decoded = jsonDecode(logs.first.details!) as Map<String, dynamic>;

      expect(decoded['user_name'], equals('Ahmed'));
      expect(decoded.containsKey('pin'), isFalse);
      expect(decoded.containsKey('pin_hash'), isFalse);
      expect(decoded.containsKey('pin_salt'), isFalse);
      expect(decoded.containsKey('recovery_code'), isFalse);
      expect(decoded.containsKey('password'), isFalse);
    });

    test('rolls back audit log when outer transaction rolls back', () async {
      // 1. Log committed outside transaction
      await auditService.log(action: AuditActions.shiftOpen);
      expect(await auditRepository.countLogs(), equals(1));

      // 2. Log inside a transaction that fails
      try {
        await db.transaction(() async {
          await auditService.log(
            action: AuditActions.invoiceVoid,
            entity: 'invoice',
            entityId: 101,
          );
          // Deliberate error to trigger rollback
          throw Exception('Aborted invoice void!');
        });
      } catch (_) {
        // Expected exception
      }

      // Count MUST still be 1 because invoice.void was rolled back
      expect(await auditRepository.countLogs(), equals(1));

      final logs = await auditRepository.getLogs();
      expect(logs.single.action, equals(AuditActions.shiftOpen));
    });

    test('persists audit log when outer transaction commits', () async {
      await db.transaction(() async {
        await auditService.log(
          action: AuditActions.invoiceCreate,
          entity: 'invoice',
          entityId: 200,
        );
      });

      expect(await auditRepository.countLogs(), equals(1));
      final logs = await auditRepository.getLogs();
      expect(logs.single.action, equals(AuditActions.invoiceCreate));
    });
  });

  group('AuditRepository Querying, Filtering & Pagination', () {
    setUp(() async {
      // Seed several logs with advancing clock
      final actions = [
        (AuditActions.shiftOpen, 'shift', 1),
        (AuditActions.productCreate, 'product', 10),
        (AuditActions.productPriceChange, 'product', 10),
        (AuditActions.invoiceCreate, 'invoice', 101),
        (AuditActions.shiftClose, 'shift', 1),
      ];

      for (final a in actions) {
        clock.advance(const Duration(minutes: 10));
        await auditService.log(
          action: a.$1,
          entity: a.$2,
          entityId: a.$3,
        );
      }
    });

    test('retrieves all logs sorted newest first', () async {
      final logs = await auditRepository.getLogs();
      expect(logs.length, equals(5));
      expect(logs[0].action, equals(AuditActions.shiftClose));
      expect(logs[4].action, equals(AuditActions.shiftOpen));
    });

    test('filters by action and entity', () async {
      final shiftLogs = await auditRepository.getLogs(entity: 'shift');
      expect(shiftLogs.length, equals(2));
      expect(shiftLogs.map((l) => l.action),
          containsAll([AuditActions.shiftOpen, AuditActions.shiftClose]));

      final priceLogs =
          await auditRepository.getLogs(action: AuditActions.productPriceChange);
      expect(priceLogs.length, equals(1));
      expect(priceLogs.first.entityId, equals(10));
    });

    test('supports pagination (limit and offset)', () async {
      final page1 = await auditRepository.getLogs(limit: 2, offset: 0);
      final page2 = await auditRepository.getLogs(limit: 2, offset: 2);
      final page3 = await auditRepository.getLogs(limit: 2, offset: 4);

      expect(page1.length, equals(2));
      expect(page2.length, equals(2));
      expect(page3.length, equals(1));

      expect(page1[0].action, equals(AuditActions.shiftClose));
      expect(page2[0].action, equals(AuditActions.productPriceChange));
      expect(page3[0].action, equals(AuditActions.shiftOpen));
    });

    test('countLogs respects active filters', () async {
      expect(await auditRepository.countLogs(), equals(5));
      expect(await auditRepository.countLogs(entity: 'product'), equals(2));
      expect(await auditRepository.countLogs(action: AuditActions.shiftOpen),
          equals(1));
    });

    test('watchRecent emits updates when new log is added', () async {
      final stream = auditRepository.watchRecent(limit: 2);

      final expectation = expectLater(
        stream,
        emitsThrough(
          predicate<List<AuditLog>>((list) =>
              list.isNotEmpty && list.first.action == AuditActions.backupCreate),
        ),
      );

      await auditService.log(action: AuditActions.backupCreate);
      await expectation;
    });
  });

  group('Audit Providers integration', () {
    test('providers read correctly from container', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(auditServiceProvider);
      final repo = container.read(auditRepositoryProvider);

      await service.log(action: AuditActions.settingsUpdate);
      final count = await repo.countLogs();
      expect(count, equals(1));
    });
  });
}
