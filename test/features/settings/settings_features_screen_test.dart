import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/mode_switch_service.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/customers/data/ledger_repository.dart';
import 'package:kashir_pos/features/settings/presentation/settings_features_screen.dart';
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
  late LedgerRepository ledgerRepo;
  late AuditService auditService;
  late ModeSwitchService modeSwitchService;
  late User testOwner;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 10, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    ledgerRepo = LedgerRepository(db: db, clock: clock);
    auditService = AuditService(db: db, clock: clock);
    modeSwitchService = ModeSwitchService(
      settingsRepo: settingsRepo,
      ledgerRepo: ledgerRepo,
      auditService: auditService,
    );

    testOwner = User(
      id: 1,
      uuid: 'owner-u1',
      name: 'مالك التطبيق',
      role: 'owner',
      pinHash: Uint8List(0),
      pinSalt: Uint8List(0),
      pinIterations: 10,
      failedAttempts: 0,
      isActive: true,
      createdAt: clock.now(),
      updatedAt: clock.now(),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Widget createWidgetUnderTest() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        modeSwitchServiceProvider.overrideWithValue(modeSwitchService),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testOwner)),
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
        home: SettingsFeaturesScreen(),
      ),
    );
  }

  group('Step 8.1 — SettingsFeaturesScreen UI Tests', () {
    testWidgets('Renders mode card, section headers, dropdowns and feature switches',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // Screen Header
      expect(find.text('الميزات وأنماط العمل'), findsOneWidget);

      // Mode Card
      expect(find.text('نمط العمل النشط حالياً'), findsOneWidget);
      expect(find.text('نمط التجزئة والمحلات'), findsOneWidget);
      expect(find.text('تغيير النمط'), findsOneWidget);

      // Section Headers
      expect(find.text('الخيارات الأساسية والتسعير'), findsOneWidget);
      expect(find.text('العملاء وحسابات الآجل'), findsOneWidget);
      expect(find.text('الأسعار والخصومات'), findsOneWidget);
      expect(find.text('المخزن والتوريد'), findsOneWidget);
      expect(find.text('الورديات والتشغيل'), findsOneWidget);

      // Switch options present
      expect(find.text('تفعيل نظام العملاء'), findsOneWidget);
      expect(find.text('تفعيل البيع الآجل (الشكك)'), findsOneWidget);
      expect(find.text('تفعيل سعر الجملة للمنتجات'), findsOneWidget);
      expect(find.text('تفعيل العبوات والكرتونة'), findsOneWidget);
    });

    testWidgets('Tapping "تغيير النمط" displays mode switch dialog and confirms switch to wholesale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // Tap change mode button
      final switchBtn = find.text('تغيير النمط');
      expect(switchBtn, findsOneWidget);
      await tester.tap(switchBtn);
      await tester.pumpAndSettle();

      // Verify dialog is open
      expect(find.textContaining('تغيير نمط العمل إلى: نمط الجملة والموزعين'), findsOneWidget);
      expect(find.text('تأكيد التحويل'), findsOneWidget);

      // Tap confirm
      await tester.tap(find.text('تأكيد التحويل'));
      await tester.pumpAndSettle();

      // Verify settings updated to wholesale
      expect(settingsRepo.getFeatureFlags().mode, AppMode.wholesale);
      expect(find.text('نمط الجملة والموزعين'), findsOneWidget);
    });

    testWidgets('Toggling a switch setting directly updates the repository',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pumpAndSettle();

      // Initially allowNegativeStock is true in retail
      expect(settingsRepo.getFeatureFlags().allowNegativeStock, isTrue);

      // Find switch for allowNegativeStock
      final switchFinder = find.widgetWithText(SwitchListTile, 'السماح بالبيع بالسالب (دون رصيد مخزن)');
      expect(switchFinder, findsOneWidget);

      await tester.tap(switchFinder);
      await tester.pumpAndSettle();

      // Should now be false
      expect(settingsRepo.getFeatureFlags().allowNegativeStock, isFalse);
    });
  });
}
