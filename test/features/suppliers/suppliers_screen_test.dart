import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/suppliers/data/supplier_providers.dart';
import 'package:kashir_pos/features/suppliers/data/supplier_repository.dart';
import 'package:kashir_pos/features/suppliers/domain/models/supplier_models.dart';
import 'package:kashir_pos/features/suppliers/domain/services/supplier_service.dart';
import 'package:kashir_pos/features/suppliers/presentation/suppliers_screen.dart';
import 'package:kashir_pos/features/suppliers/presentation/widgets/supplier_form_sheet.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

class _FakeCurrentUserNotifier extends CurrentUserNotifier {
  _FakeCurrentUserNotifier(this._user);
  final User? _user;

  @override
  User? build() => _user;
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settingsRepo;
  late AuditService auditService;
  late SupplierRepository supplierRepo;
  late SupplierService supplierService;
  late User testOwnerUser;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    auditService = AuditService(db: db, clock: clock);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.suppliersEnabled, true);

    supplierRepo = SupplierRepository(db: db, clock: clock);
    supplierService = SupplierService(
      supplierRepository: supplierRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );

    final now = clock.now();
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'owner-uuid',
            name: 'المالك سامح',
            pinHash: Uint8List.fromList([1, 2, 3, 4]),
            pinSalt: Uint8List.fromList([5, 6, 7, 8]),
            pinIterations: 10,
            role: 'owner',
            createdAt: now,
            updatedAt: now,
          ),
        );
    testOwnerUser = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  Widget createWidget(Widget child, {List<SupplierWithStats>? suppliersOverride}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        supplierRepositoryProvider.overrideWithValue(supplierRepo),
        supplierServiceProvider.overrideWithValue(supplierService),
        currentUserProvider.overrideWith(() => _FakeCurrentUserNotifier(testOwnerUser)),
        if (suppliersOverride != null)
          suppliersWithStatsStreamProvider.overrideWith(
            (ref) => Stream.value(suppliersOverride),
          ),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ar'), Locale('en')],
        home: child,
      ),
    );
  }

  group('SuppliersScreen UI Tests', () {
    testWidgets('SuppliersScreen renders empty state when no suppliers exist', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        createWidget(
          const SuppliersScreen(),
          suppliersOverride: <SupplierWithStats>[],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الموردين'), findsOneWidget);
      expect(find.text('لا يوجد موردين'), findsOneWidget);
      expect(find.text('إضافة مورد'), findsWidgets);
    });

    testWidgets('SuppliersScreen renders supplier cards with name, phone, and stats', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      final dummySupplier = Supplier(
        id: 1,
        uuid: 'sup-1',
        name: 'شركة جهينة للألبان والعصائر',
        phone: '01011122233',
        address: 'مدينة 6 أكتوبر',
        notes: 'موزع رئيسي',
        isActive: true,
        createdAt: clock.now(),
        updatedAt: clock.now(),
      );

      final stats = SupplierWithStats(
        supplier: dummySupplier,
        receiptsCount: 12,
        totalPurchasesPiasters: 8500000, // 85,000.00 EGP
      );

      await tester.pumpWidget(
        createWidget(
          const SuppliersScreen(),
          suppliersOverride: [stats],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('شركة جهينة للألبان والعصائر'), findsOneWidget);
      expect(find.text('01011122233'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('أذونات استلام: '), findsOneWidget);
      expect(find.text('إجمالي المشتريات: '), findsOneWidget);
    });

    testWidgets('Tapping FAB opens SupplierFormSheet', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        createWidget(
          const SuppliersScreen(),
          suppliersOverride: <SupplierWithStats>[],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byType(SupplierFormSheet), findsOneWidget);
      expect(find.text('إضافة مورد'), findsWidgets);
      expect(find.text('اسم المورد *'), findsOneWidget);
      expect(find.text('حفظ المورد'), findsOneWidget);
    });
  });
}
