import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_providers.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/pin_hasher.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/auth/user_repository.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/auth/presentation/lock_screen.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late PinHasher pinHasher;
  late UserRepository userRepo;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    auditService = AuditService(db: db, clock: clock);
    pinHasher = PinHasher(iterations: 10);
    userRepo = UserRepository(
      db: db,
      auditService: auditService,
      clock: clock,
      pinHasher: pinHasher,
    );

    await db.customSelect('SELECT 1;').get();
    await settingsRepo.init();
    await settingsRepo.setString(SettingsKeys.businessName, 'سوبرماركت الأمل');
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  Widget createTestWidget() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        auditServiceProvider.overrideWithValue(auditService),
        pinHasherProvider.overrideWithValue(pinHasher),
        userRepositoryProvider.overrideWithValue(userRepo),
      ],
      child: const MaterialApp(
        home: LockScreen(),
      ),
    );
  }

  group('LockScreen Widget Tests', () {
    testWidgets('Renders business name, user name, and numeric keypad', (tester) async {
      await userRepo.createUser(
        name: 'المالك حسام',
        role: UserRole.owner,
        pin: '8392',
      );

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('سوبرماركت الأمل'), findsOneWidget);
      expect(find.text('المالك حسام'), findsOneWidget);
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      expect(find.text('نسيت الرقم السري؟'), findsOneWidget);

      // Verify digits 0..9 are on keypad
      for (var i = 0; i <= 9; i++) {
        expect(find.text('$i'), findsOneWidget);
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('Entering digits, backspacing, and clearing works as expected', (tester) async {
      await userRepo.createUser(
        name: 'كاشير',
        role: UserRole.cashier,
        pin: '1234',
      );

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      // Submit button should be disabled initially (0 digits)
      final submitButtonBefore = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(submitButtonBefore.onPressed, isNull);

      // Tap 1, 2, 3
      await tester.tap(find.text('1'));
      await tester.pump();
      await tester.tap(find.text('2'));
      await tester.pump();
      await tester.tap(find.text('3'));
      await tester.pump();

      // Still disabled (3 digits < 4)
      final submitButton3 = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(submitButton3.onPressed, isNull);

      // Tap Backspace
      await tester.tap(find.byIcon(Icons.backspace_outlined));
      await tester.pump();

      // Tap Clear
      await tester.tap(find.text('مسح'));
      await tester.pump();

      // Tap 1, 2, 3, 4 -> Now button is enabled
      await tester.tap(find.text('1'));
      await tester.pump();
      await tester.tap(find.text('2'));
      await tester.pump();
      await tester.tap(find.text('3'));
      await tester.pump();
      await tester.tap(find.text('4'));
      await tester.pump();

      final submitButton4 = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(submitButton4.onPressed, isNotNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('Incorrect PIN shows error message', (tester) async {
      await userRepo.createUser(
        name: 'كاشير',
        role: UserRole.cashier,
        pin: '5678',
      );

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      // Enter wrong PIN: 1, 2, 3, 4
      await tester.tap(find.text('1'));
      await tester.pump();
      await tester.tap(find.text('2'));
      await tester.pump();
      await tester.tap(find.text('3'));
      await tester.pump();
      await tester.tap(find.text('4'));
      await tester.pump();

      await tester.tap(find.text('تسجيل الدخول'));
      await tester.pumpAndSettle();

      expect(find.text('الرقم السري غير صحيح.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('Shows lockout banner when user is locked', (tester) async {
      final userId = await userRepo.createUser(
        name: 'المالك',
        role: UserRole.owner,
        pin: '8392',
      );

      // Seed lockout
      await userRepo.updateLockout(
        id: userId,
        failedAttempts: 5,
        lockedUntil: clock.now().add(const Duration(seconds: 30)),
      );

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('الحساب مقفول مؤقتاً'), findsOneWidget);
      // Keypad should not accept input while locked
      await tester.tap(find.text('1'));
      await tester.pump();
      final submitButton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(submitButton.onPressed, isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 35));
    });
  });
}
