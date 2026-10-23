import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_providers.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/auth_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/pin_hasher.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/auth/user_repository.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/users/presentation/users_screen.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late PinHasher pinHasher;
  late UserRepository userRepo;
  late AuthService authService;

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
    authService = AuthService(
      userRepository: userRepo,
      settingsRepo: settingsRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
      clock: clock,
      pinHasher: pinHasher,
    );

    await db.customSelect('SELECT 1;').get();
    await settingsRepo.init();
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
        authServiceProvider.overrideWithValue(authService),
      ],
      child: const MaterialApp(
        home: UsersScreen(),
      ),
    );
  }

  group('UsersScreen Widget Tests', () {
    testWidgets('Non-owner role is denied access', (tester) async {
      final cashierId = await userRepo.createUser(
        name: 'كاشير أحمد',
        role: UserRole.cashier,
        pin: '1234',
      );

      await authService.login(userId: cashierId, pin: '1234');

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      expect(find.textContaining('ليس لديك صلاحية'), findsOneWidget);
      expect(find.text('مستخدم جديد'), findsNothing);
    });

    testWidgets('Owner can view users, add new user, and view badges', (tester) async {
      final ownerId = await userRepo.createUser(
        name: 'المالك طارق',
        role: UserRole.owner,
        pin: '8392',
      );

      await authService.login(userId: ownerId, pin: '8392');

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('المالك طارق'), findsOneWidget);
      expect(find.text('مالك'), findsOneWidget);
      expect(find.text('حساب نشط'), findsOneWidget);
      expect(find.text('مستخدم جديد'), findsOneWidget);

      // Tap Add user
      await tester.tap(find.text('مستخدم جديد'));
      await tester.pumpAndSettle();

      expect(find.text('إضافة مستخدم جديد'), findsOneWidget);

      // Fill in cashier name and pin
      await tester.enterText(find.widgetWithText(TextField, 'الاسم'), 'كاشير سارة');
      await tester.enterText(find.widgetWithText(TextField, 'الرقم السري (4-6 أرقام)'), '4321');
      await tester.enterText(find.widgetWithText(TextField, 'تأكيد الرقم السري'), '4321');

      await tester.tap(find.text('إضافة'));
      await tester.pumpAndSettle();

      // Verify new user appears in list
      expect(find.text('كاشير سارة'), findsOneWidget);
      expect(find.text('كاشير'), findsOneWidget);
    });

    testWidgets('Cannot deactivate the last active owner shows error SnackBar', (tester) async {
      final ownerId = await userRepo.createUser(
        name: 'المالك طارق',
        role: UserRole.owner,
        pin: '8392',
      );

      await authService.login(userId: ownerId, pin: '8392');

      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      // Open popup menu on the owner card
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();

      // Tap deactivate
      await tester.tap(find.text('تعطيل الحساب'));
      await tester.pumpAndSettle();

      expect(find.text('لا يمكن تعطيل آخر مالك نشط في النظام'), findsOneWidget);
    });
  });
}
