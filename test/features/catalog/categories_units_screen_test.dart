import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:kashir_pos/features/catalog/presentation/categories_units_screen.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/category_form_sheet.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/unit_form_sheet.dart';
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
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late PinHasher pinHasher;
  late UserRepository userRepo;
  late AuthService authService;
  late User ownerUser;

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

    await settingsRepo.init();

    // Create and login as owner with non-trivial PIN
    final ownerId = await userRepo.createUser(
      name: 'المالك',
      role: UserRole.owner,
      pin: '8524',
    );
    ownerUser = (await userRepo.getUserById(ownerId))!;
    await authService.login(userId: ownerId, pin: '8524');
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  Widget buildTestWidget() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        authServiceProvider.overrideWithValue(authService),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(ownerUser)),
      ],
      child: const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: [
          Locale('ar'),
          Locale('en'),
        ],
        locale: Locale('ar'),
        home: CategoriesUnitsScreen(),
      ),
    );
  }

  testWidgets('Renders categories tab with seeded category "عام"', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('الأقسام ووحدات القياس'), findsOneWidget);
    expect(find.text('الأقسام'), findsOneWidget);
    expect(find.text('وحدات القياس'), findsOneWidget);

    expect(find.text('عام'), findsOneWidget);
    expect(find.text('0 منتج'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('Switches to units tab and displays system units', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    await tester.tap(find.text('وحدات القياس'));
    await tester.pumpAndSettle();

    expect(find.text('قطعة'), findsOneWidget);
    expect(find.text('كيلو'), findsOneWidget);
    expect(find.text('وحدة أساسية'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('Adds a new category via bottom sheet', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    final fab = find.byKey(const Key('add_catalog_item_fab'));
    expect(fab, findsOneWidget);
    await tester.tap(fab);
    await tester.pumpAndSettle();

    expect(find.byType(CategoryFormSheet), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'مخبوزات');
    await tester.pumpAndSettle();

    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(find.text('مخبوزات'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('Adds a new unit via bottom sheet', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    await tester.tap(find.text('وحدات القياس'));
    await tester.pumpAndSettle();

    final fab = find.byKey(const Key('add_catalog_item_fab'));
    await tester.tap(fab);
    await tester.pumpAndSettle();

    expect(find.byType(UnitFormSheet), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'طن');
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(find.text('طن'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
