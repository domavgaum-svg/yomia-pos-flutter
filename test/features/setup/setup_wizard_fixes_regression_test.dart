import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/app/app.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/pin_hasher.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/auth/presentation/lock_screen.dart';
import 'package:kashir_pos/features/setup/presentation/setup_screen.dart';
import 'package:kashir_pos/features/setup/setup_service.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

void main() {
  group('Regression Tests — Setup Wizard Bottom Button Visibility & Persistence Fixes', () {
    testWidgets('Issue 2 Fix: Setup completion persists across app restarts (cold start)', (tester) async {
      final db = TestDb.create();
      final clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
      final repo1 = SettingsRepository(db: db, clock: clock);
      await repo1.init();

      final pinHasher = PinHasher(iterations: 10);
      final setupService = SetupService(
        db: db,
        settingsRepo: repo1,
        auditService: AuditService(db: db, clock: clock),
        clock: clock,
        pinHasher: pinHasher,
      );

      // Verify initially not setup
      expect(repo1.getBool(SettingsKeys.setupCompleted), isFalse);

      // Complete setup
      await setupService.completeSetup(
        businessName: 'سوبر ماركت البركة',
        mode: AppMode.retail,
        ownerName: 'أحمد التاجر',
        ownerPin: '8361',
        recoveryCode: 'REC-TEST-1234',
      );

      // Verify completed in repo1
      expect(repo1.getBool(SettingsKeys.setupCompleted), isTrue);

      // Simulate killing the app process: new SettingsRepository instance on the same DB
      final repo2 = SettingsRepository(db: db, clock: clock);
      // Cold start initialization (same as in main.dart)
      await repo2.init();

      // Must be immediately true on cold start!
      expect(repo2.getBool(SettingsKeys.setupCompleted), isTrue);

      // Test GoRouter redirection logic with cold started repo2
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            pinHasherProvider.overrideWithValue(pinHasher),
            settingsRepositoryProvider.overrideWithValue(repo2),
          ],
          child: const KashirApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Initial screen on cold start must be LockScreen, NOT SetupScreen!
      expect(find.byType(LockScreen), findsOneWidget);
      expect(find.byType(SetupScreen), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const SizedBox());
      await db.close();
    });

    testWidgets('Issue 1 Fix: Recovery code screen button is visible and scrollable on small screens', (tester) async {
      // Simulate a small screen with system navigation bar constraints (height: 580dp)
      tester.view.physicalSize = const Size(360, 580);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = TestDb.create();
      final clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
      final settingsRepo = SettingsRepository(db: db, clock: clock);
      await settingsRepo.init();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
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
            home: SetupScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Welcome -> click 'بدء الإعداد'
      expect(find.text('بدء الإعداد'), findsOneWidget);
      await tester.tap(find.text('بدء الإعداد'));
      await tester.pumpAndSettle();

      // Step 2: Mode -> scroll to and click 'التالي: بيانات المحل'
      final modeBtn = find.text('التالي: بيانات المحل');
      await tester.ensureVisible(modeBtn);
      await tester.pumpAndSettle();
      expect(modeBtn, findsOneWidget);
      await tester.tap(modeBtn);
      await tester.pumpAndSettle();

      // Step 3: Business Info -> fill name and click 'التالي: بيانات المالك'
      await tester.enterText(find.byType(TextFormField).first, 'محل الأمل التجاري');
      await tester.pumpAndSettle();
      final ownerBtn = find.text('التالي: بيانات المالك');
      await tester.ensureVisible(ownerBtn);
      await tester.pumpAndSettle();
      await tester.tap(ownerBtn);
      await tester.pumpAndSettle();

      // Step 4: Owner -> fill name, PIN and click 'التالي: كود الاسترداد'
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'محمد علي');
      await tester.enterText(fields.at(1), '8361');
      await tester.enterText(fields.at(2), '8361');
      await tester.pumpAndSettle();
      final recoveryBtn = find.text('التالي: كود الاسترداد');
      await tester.ensureVisible(recoveryBtn);
      await tester.pumpAndSettle();
      await tester.tap(recoveryBtn);
      await tester.pumpAndSettle();

      // Step 5: Recovery Code screen
      expect(find.text('كود استرداد الحساب'), findsOneWidget);

      // Verify checkbox and next button exist and can be scrolled into view
      final checkboxFinder = find.text('كتبت الكود واحتفظت به في مكان آمن');
      final buttonFinder = find.text('التالي: المراجعة والإنهاء');

      await tester.ensureVisible(checkboxFinder);
      await tester.pumpAndSettle();
      expect(checkboxFinder, findsOneWidget);

      await tester.ensureVisible(buttonFinder);
      await tester.pumpAndSettle();
      expect(buttonFinder, findsOneWidget);

      // Tap checkbox and next button
      await tester.tap(checkboxFinder);
      await tester.pumpAndSettle();

      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();

      // Step 6: Confirmation screen reached without overflow!
      expect(find.text('جاهز للبدء!'), findsOneWidget);
      expect(find.text('تأكيد وبدء استخدام يومية'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  });
}
