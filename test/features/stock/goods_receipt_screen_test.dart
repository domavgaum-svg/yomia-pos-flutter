import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/core/widgets/app_button.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/stock/data/stock_receipt_providers.dart';
import 'package:kashir_pos/features/stock/data/stock_receipt_repository.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_receipt_service.dart';
import 'package:kashir_pos/features/stock/presentation/receipts/goods_receipt_screen.dart';
import 'package:kashir_pos/features/stock/presentation/receipts/receipts_list_screen.dart';
import 'package:kashir_pos/features/suppliers/data/supplier_providers.dart';
import 'package:kashir_pos/features/suppliers/data/supplier_repository.dart';
import 'package:kashir_pos/features/suppliers/domain/services/supplier_service.dart';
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
  late CounterService counterService;
  late SupplierRepository supplierRepo;
  late SupplierService supplierService;
  late StockReceiptRepository stockReceiptRepo;
  late StockReceiptService stockReceiptService;
  late ProductRepository productRepo;
  late User testOwnerUser;
  late int testSupplierId;
  late Supplier testSupplier;

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 11, 4, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    auditService = AuditService(db: db, clock: clock);
    counterService = CounterService(db);
    await settingsRepo.init();
    await settingsRepo.setBool(SettingsKeys.suppliersEnabled, true);
    await settingsRepo.setBool(SettingsKeys.stockReceiptsEnabled, true);
    await settingsRepo.setString(SettingsKeys.costMethod, 'last');

    supplierRepo = SupplierRepository(db: db, clock: clock);
    supplierService = SupplierService(
      supplierRepository: supplierRepo,
      auditService: auditService,
      settingsRepository: settingsRepo,
      permissionService: const PermissionService(),
    );
    stockReceiptRepo = StockReceiptRepository(db: db, clock: clock);
    stockReceiptService = StockReceiptService(
      db: db,
      stockReceiptRepository: stockReceiptRepo,
      counterService: counterService,
      auditService: auditService,
      permissionService: const PermissionService(),
      settingsRepository: settingsRepo,
      clock: clock,
    );
    productRepo = ProductRepository(db: db, clock: clock);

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

    testSupplierId = await db.into(db.suppliers).insert(
          SuppliersCompanion.insert(
            uuid: 'sup-1',
            name: 'شركة الأهرام للمشروبات',
            phone: const drift.Value('01200000000'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    testSupplier = await (db.select(db.suppliers)..where((s) => s.id.equals(testSupplierId))).getSingle();
  });

  tearDown(() async {
    settingsRepo.dispose();
    await db.close();
  });

  Widget createWidget(Widget child) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        supplierRepositoryProvider.overrideWithValue(supplierRepo),
        supplierServiceProvider.overrideWithValue(supplierService),
        activeSuppliersStreamProvider.overrideWith((ref) => Stream.value([testSupplier])),
        stockReceiptRepositoryProvider.overrideWithValue(stockReceiptRepo),
        stockReceiptServiceProvider.overrideWithValue(stockReceiptService),
        receiptsStreamProvider.overrideWith((ref, supplierId) => Stream.value(<StockReceipt>[])),
        productRepositoryProvider.overrideWithValue(productRepo),
        currentUserProvider.overrideWith(() => _FakeCurrentUserNotifier(testOwnerUser)),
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

  group('GoodsReceiptScreen Tests', () {
    testWidgets('Renders empty goods receipt form with supplier selection', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget(const GoodsReceiptScreen()));
      await tester.pumpAndSettle();

      expect(find.text('استلام بضاعة'), findsOneWidget);
      expect(find.text('المورد:'), findsOneWidget);
      expect(find.text('لم يتم إضافة أصناف للإذن بعد'), findsOneWidget);
      expect(find.text('إضافة صنف'), findsWidgets);
      expect(find.text('حفظ إذن الاستلام'), findsOneWidget);
    });

    testWidgets('Initializes with initialSupplierId pre-selected', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget(GoodsReceiptScreen(initialSupplierId: testSupplierId)));
      await tester.pumpAndSettle();

      expect(find.text('شركة الأهرام للمشروبات'), findsWidgets);
    });

    testWidgets('Save button is disabled when no items are added', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget(const GoodsReceiptScreen()));
      await tester.pumpAndSettle();

      final button = tester.widget<AppButton>(find.widgetWithText(AppButton, 'حفظ إذن الاستلام'));
      expect(button.onPressed, isNull);
    });

    testWidgets('ReceiptsListScreen renders history and empty state', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget(const ReceiptsListScreen()));
      await tester.pumpAndSettle();

      expect(find.text('سجل أذونات الاستلام'), findsOneWidget);
      expect(find.text('لا توجد أذونات استلام سابقة'), findsOneWidget);
    });
  });
}
