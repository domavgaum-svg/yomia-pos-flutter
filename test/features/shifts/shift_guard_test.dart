import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/uuid_generator.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_guard.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';
import 'package:kashir_pos/features/shifts/presentation/widgets/shift_guard_widget.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late SettingsRepository settingsRepo;
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late ShiftGuard shiftGuard;
  late int cashierId;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 10, 0, 0));
    auditService = AuditService(db: db, clock: clock);
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    shiftRepo = ShiftRepository(db: db);
    shiftService = ShiftService(
      db: db,
      shiftRepo: shiftRepo,
      settingsRepo: settingsRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
      clock: clock,
      uuidGenerator: const UuidGenerator(),
    );
    shiftGuard = ShiftGuard(shiftService: shiftService);

    cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier-1',
            name: 'كاشير أحمد',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            role: 'cashier',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('ShiftGuard (Domain)', () {
    test('requireOpenShift throws NoOpenShiftException when no shift is open', () async {
      expect(
        () => shiftGuard.requireOpenShift(),
        throwsA(isA<NoOpenShiftException>()),
      );
    });

    test('requireOpenShift returns Shift when a shift is currently open', () async {
      final opened = await shiftService.openShift(
        userId: cashierId,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      final result = await shiftGuard.requireOpenShift();
      expect(result.id, opened.id);
      expect(result.status, 'open');
    });

    test('requireOpenShift throws NoOpenShiftException after shift is closed', () async {
      final opened = await shiftService.openShift(
        userId: cashierId,
        userRole: UserRole.cashier,
        openingCash: 50000,
      );

      await shiftService.closeShift(
        shiftId: opened.id,
        userId: cashierId,
        userRole: UserRole.cashier,
        countedCash: 50000,
      );

      expect(
        () => shiftGuard.requireOpenShift(),
        throwsA(isA<NoOpenShiftException>()),
      );
    });

    test('check throws NoOpenShiftException on null or closed shift', () {
      expect(() => shiftGuard.check(null), throwsA(isA<NoOpenShiftException>()));

      final closedShift = Shift(
        id: 1,
        uuid: 'uuid-1',
        deviceId: 'default',
        openedBy: 1,
        openedAt: DateTime.utc(2026, 1, 1),
        openingCash: 0,
        status: 'closed',
      );
      expect(() => shiftGuard.check(closedShift), throwsA(isA<NoOpenShiftException>()));
    });

    test('check returns shift if status is open', () {
      final openShift = Shift(
        id: 1,
        uuid: 'uuid-1',
        deviceId: 'default',
        openedBy: 1,
        openedAt: DateTime.utc(2026, 1, 1),
        openingCash: 0,
        status: 'open',
      );
      expect(shiftGuard.check(openShift), openShift);
    });
  });

  group('ShiftGuardWidget (Presentation)', () {
    Widget buildTestWidget({Shift? currentShift}) {
      return ProviderScope(
        overrides: [
          openShiftStreamProvider.overrideWith((ref) => Stream.value(currentShift)),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ShiftGuardWidget(
              child: Text('محتوى نقطة البيع المحمي'),
            ),
          ),
        ),
      );
    }

    testWidgets('shows shift closed message and CTA when shift is null', (tester) async {
      await tester.pumpWidget(buildTestWidget(currentShift: null));
      await tester.pumpAndSettle();

      expect(find.text('الوردية مغلقة'), findsOneWidget);
      expect(find.text('فتح وردية الآن'), findsOneWidget);
      expect(find.text('محتوى نقطة البيع المحمي'), findsNothing);
    });

    testWidgets('shows child widget when shift is open', (tester) async {
      final openShift = Shift(
        id: 1,
        uuid: 'uuid-open',
        deviceId: 'default',
        openedBy: 1,
        openedAt: DateTime.utc(2026, 1, 1),
        openingCash: 20000,
        status: 'open',
      );

      await tester.pumpWidget(buildTestWidget(currentShift: openShift));
      await tester.pumpAndSettle();

      expect(find.text('محتوى نقطة البيع المحمي'), findsOneWidget);
      expect(find.text('الوردية مغلقة'), findsNothing);
    });
  });
}
