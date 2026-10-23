import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_providers.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/errors/app_exception.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/setup/presentation/setup_screen.dart';
import 'package:kashir_pos/features/setup/setup_service.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late SetupService setupService;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    auditService = AuditService(db: db, clock: clock);
    setupService = SetupService(
      db: db,
      settingsRepo: settingsRepo,
      auditService: auditService,
      clock: clock,
    );
    await db.customSelect('SELECT 1;').get();
    await settingsRepo.init();
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  group('SetupService Domain Logic Tests', () {
    test('successfully completes setup for retail mode', () async {
      final ownerId = await setupService.completeSetup(
        businessName: 'سوبرماركت النور',
        businessPhone: '01012345678',
        businessAddress: 'القاهرة، المعادي',
        receiptFooter: 'شكراً لتعاملكم معنا',
        mode: AppMode.retail,
        ownerName: 'محمود عبد الله',
        ownerPin: '8520',
        recoveryCode: 'KSHR-1234-5678',
      );

      expect(ownerId, isPositive);

      // Verify owner user in database
      final users = await db.select(db.users).get();
      expect(users.length, equals(1));
      final owner = users.first;
      expect(owner.name, equals('محمود عبد الله'));
      expect(owner.role, equals('owner'));
      expect(owner.isActive, isTrue);
      expect(owner.pinHash, isNotEmpty);
      expect(owner.pinSalt, isNotEmpty);

      // Verify settings & flags
      expect(settingsRepo.getString(SettingsKeys.businessName),
          equals('سوبرماركت النور'));
      expect(settingsRepo.getString(SettingsKeys.setupCompleted), equals('1'));
      expect(settingsRepo.getString(SettingsKeys.mode), equals('retail'));
      expect(settingsRepo.getBool(SettingsKeys.customersEnabled), isFalse);
      expect(settingsRepo.getBool(SettingsKeys.allowNegativeStock), isTrue);
      expect(settingsRepo.getString(SettingsKeys.receiptFormat),
          equals('thermal80'));

      // Verify recovery code saved
      expect(
          settingsRepo.getString(SettingsKeys.recoveryCodeHash), isNotEmpty);
      expect(
          settingsRepo.getString(SettingsKeys.recoveryCodeSalt), isNotEmpty);

      // Verify audit logs written
      final auditLogs = await db.select(db.auditLogs).get();
      expect(auditLogs.length, equals(2));
      final actions = auditLogs.map((l) => l.action).toList();
      expect(actions, contains('user.create'));
      expect(actions, contains('settings.update'));
    });

    test('successfully completes setup for wholesale mode', () async {
      final ownerId = await setupService.completeSetup(
        businessName: 'شركة الهدى للتوريدات',
        mode: AppMode.wholesale,
        ownerName: 'إبراهيم حسن',
        ownerPin: '9632',
        recoveryCode: 'KSHR-9999-8888',
      );

      expect(ownerId, isPositive);

      expect(settingsRepo.getString(SettingsKeys.mode), equals('wholesale'));
      expect(settingsRepo.getBool(SettingsKeys.customersEnabled), isTrue);
      expect(settingsRepo.getBool(SettingsKeys.wholesalePriceEnabled), isTrue);
      expect(settingsRepo.getBool(SettingsKeys.allowNegativeStock), isFalse);
      expect(settingsRepo.getString(SettingsKeys.receiptFormat), equals('a4'));
    });

    test('rejects empty business name or owner name', () async {
      expect(
        () => setupService.completeSetup(
          businessName: '   ',
          mode: AppMode.retail,
          ownerName: 'علي',
          ownerPin: '8520',
          recoveryCode: 'KSHR-1111-2222',
        ),
        throwsA(isA<ValidationException>().having(
            (e) => e.field, 'field', equals('business_name'))),
      );

      expect(
        () => setupService.completeSetup(
          businessName: 'محل البركة',
          mode: AppMode.retail,
          ownerName: '',
          ownerPin: '8520',
          recoveryCode: 'KSHR-1111-2222',
        ),
        throwsA(isA<ValidationException>().having(
            (e) => e.field, 'field', equals('owner_name'))),
      );
    });

    test('rejects trivial or invalid length PINs', () async {
      // Trivial PIN 1234
      expect(
        () => setupService.completeSetup(
          businessName: 'محل البركة',
          mode: AppMode.retail,
          ownerName: 'علي',
          ownerPin: '1234',
          recoveryCode: 'KSHR-1111-2222',
        ),
        throwsA(isA<ValidationException>().having(
            (e) => e.key, 'key', equals('trivial_pin'))),
      );

      // Short PIN
      expect(
        () => setupService.completeSetup(
          businessName: 'محل البركة',
          mode: AppMode.retail,
          ownerName: 'علي',
          ownerPin: '12',
          recoveryCode: 'KSHR-1111-2222',
        ),
        throwsA(isA<ValidationException>().having(
            (e) => e.key, 'key', equals('invalid_pin_length'))),
      );
    });
  });

  group('SetupScreen UI Flow Tests', () {
    testWidgets('Walks through wizard steps and completes successfully',
        (tester) async {
      // Set larger surface size to prevent keyboard overflow in test
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            auditServiceProvider.overrideWithValue(auditService),
            setupServiceProvider.overrideWithValue(setupService),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            home: SetupScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Page 0: Welcome
      expect(find.text('أهلاً بك في يومية'), findsOneWidget);
      await tester.tap(find.text('بدء الإعداد'));
      await tester.pumpAndSettle();

      // 2. Page 1: Mode Choice
      expect(find.text('اختر نوع النشاط التجاري'), findsOneWidget);
      // Select retail mode
      await tester.tap(find.text('سوبر ماركت / محل تجزئة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي: بيانات المحل'));
      await tester.pumpAndSettle();

      // 3. Page 2: Business Info
      expect(find.text('بيانات المحل أو النشاط'), findsOneWidget);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'اسم المحل / النشاط *'),
          'سوبرماركت التوفيق');
      await tester.tap(find.text('التالي: بيانات المالك'));
      await tester.pumpAndSettle();

      // 4. Page 3: Owner info & PIN
      expect(find.text('بيانات المالك والرقم السري'), findsOneWidget);
      await tester.enterText(
          find.widgetWithText(TextFormField, 'اسم المالك *'), 'أحمد مصطفى');
      await tester.enterText(
          find.widgetWithText(
              TextFormField, 'الرقم السري للمالك (4 إلى 6 أرقام) *'),
          '7418');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'تأكيد الرقم السري *'), '7418');
      await tester.tap(find.text('التالي: كود الاسترداد'));
      await tester.pumpAndSettle();

      // 5. Page 4: Recovery Code
      expect(find.text('كود استرداد الحساب'), findsOneWidget);
      // Button is disabled until checkbox is checked
      expect(
          tester
              .widget<ElevatedButton>(find.widgetWithText(
                  ElevatedButton, 'التالي: المراجعة والإنهاء'))
              .enabled,
          isFalse);

      // Check the checkbox
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<ElevatedButton>(find.widgetWithText(
                  ElevatedButton, 'التالي: المراجعة والإنهاء'))
              .enabled,
              isTrue);

      await tester.tap(find.text('التالي: المراجعة والإنهاء'));
      await tester.pumpAndSettle();

      // 6. Page 5: Summary & Submit
      expect(find.text('جاهز للبدء!'), findsOneWidget);
      expect(find.text('سوبرماركت التوفيق'), findsOneWidget);
      expect(find.text('أحمد مصطفى'), findsOneWidget);

      await tester.tap(find.text('تأكيد وبدء استخدام يومية'));
      await tester.pumpAndSettle();

      // Verify persistence in DB
      final users = await db.select(db.users).get();
      expect(users.length, equals(1));
      expect(users.first.name, equals('أحمد مصطفى'));
      expect(settingsRepo.getString(SettingsKeys.setupCompleted), equals('1'));
      expect(settingsRepo.getString(SettingsKeys.businessName),
          equals('سوبرماركت التوفيق'));
    });
  });
}
