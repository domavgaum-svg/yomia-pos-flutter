import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/uuid_generator.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';
import 'package:kashir_pos/features/shifts/presentation/shift_screen.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

class FakeCurrentUserNotifier extends CurrentUserNotifier {
  FakeCurrentUserNotifier(this._user);
  final User? _user;

  @override
  User? build() => _user;
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late AuditService auditService;
  late SettingsRepository settingsRepo;
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late User testUser;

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

    final userId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-screen-test',
            name: 'أحمد كاشير',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 1000,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    testUser = await (db.select(db.users)..where((u) => u.id.equals(userId))).getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestWidget() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testUser)),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        shiftRepositoryProvider.overrideWithValue(shiftRepo),
        shiftServiceProvider.overrideWithValue(shiftService),
      ],
      child: const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: [Locale('ar')],
        locale: Locale('ar'),
        home: ShiftScreen(),
      ),
    );
  }

  testWidgets('Renders No Shift view initially with open card', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('إدارة الوردية والدرج'), findsOneWidget);
    expect(find.text('الوردية الحالية'), findsOneWidget);
    expect(find.text('سجل الورديات السابقة'), findsOneWidget);
    expect(find.text('لا توجد وردية مفتوحة حالياً'), findsOneWidget);
    expect(find.text('فتح الوردية الآن'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('Opens shift, records cash movement, and closes shift showing Z-Report', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    // 1. Enter opening cash
    final openingCashField = find.widgetWithText(TextField, 'مبلغ بداية الوردية (رصيد الدرج)');
    expect(openingCashField, findsOneWidget);
    await tester.enterText(openingCashField, '500.00');
    await tester.pumpAndSettle();

    // 2. Tap Open Shift
    final openButton = find.text('فتح الوردية الآن');
    await tester.tap(openButton);
    await tester.pumpAndSettle();

    // Verify Active Shift screen is displayed
    expect(find.text('مفتوحة حالياً'), findsOneWidget);
    expect(find.text('النقدية المتوقعة في الدرج'), findsOneWidget);
    expect(find.text('500.00 ج.م'), findsNWidgets(2)); // opening and expected
    expect(find.text('تسجيل حركة نقدية'), findsOneWidget);
    expect(find.text('إغلاق الوردية'), findsOneWidget);

    // 3. Record an expense cash movement
    await tester.tap(find.text('تسجيل حركة نقدية'));
    await tester.pumpAndSettle();

    expect(find.text('تسجيل حركة نقدية في الدرج'), findsOneWidget);
    // Enter amount 50.00
    final amountField = find.widgetWithText(TextFormField, 'المبلغ (جنيه مصري) *');
    await tester.enterText(amountField, '50.00');

    // Enter reason
    final reasonField = find.widgetWithText(TextFormField, 'السبب أو البيان *');
    await tester.enterText(reasonField, 'شراء أدوات نظافة');
    await tester.pumpAndSettle();

    // Submit movement
    await tester.tap(find.text('تسجيل الحركة الآن'));
    await tester.pumpAndSettle();

    // Verify movement appears in the list
    expect(find.text('شراء أدوات نظافة'), findsOneWidget);
    expect(find.text('-50.00 ج.م'), findsOneWidget);

    // Expected cash should now be 450.00 ج.م
    expect(find.text('450.00 ج.م'), findsOneWidget);

    // 4. Close Shift Flow
    await tester.tap(find.text('إغلاق الوردية'));
    await tester.pumpAndSettle();

    expect(find.text('إغلاق الوردية وحساب الدرج'), findsOneWidget);
    expect(find.text('النقدية المتوقعة في الدرج:'), findsOneWidget);

    // Enter counted cash: 450.00 (exact match)
    final countedField = find.widgetWithText(TextFormField, 'الفلوس اللي في الدرج فعلاً (ج.م) *');
    await tester.enterText(countedField, '450.00');
    await tester.pumpAndSettle();

    expect(find.text('الدرج متطابق تماماً'), findsOneWidget);

    // Confirm close
    await tester.tap(find.text('تأكيد إغلاق الوردية والترحيل'));
    await tester.pumpAndSettle();

    // 5. Verify Z-Report is shown on screen
    expect(find.text('تقرير الوردية (Z-Report)'), findsOneWidget);
    expect(find.text('الدرج متطابق تماماً'), findsOneWidget);
    expect(find.text('إغلاق التقرير'), findsOneWidget);

    // Close report
    await tester.tap(find.text('إغلاق التقرير'));
    await tester.pumpAndSettle();

    // Screen returns to No Shift view
    expect(find.text('لا توجد وردية مفتوحة حالياً'), findsOneWidget);

    // 6. Check Past Shifts tab
    await tester.tap(find.text('سجل الورديات السابقة'));
    await tester.pumpAndSettle();

    expect(find.text('متطابق'), findsOneWidget);
    expect(find.textContaining('المحصي في الدرج: 450.00 ج.م'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
