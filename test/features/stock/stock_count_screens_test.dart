import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/role.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/reports/domain/services/report_pdf_builder.dart'
    show ReportPdfLayout;
import 'package:kashir_pos/features/sales/domain/services/receipt_pdf_builder.dart'
    show ReceiptBusinessInfo;
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
import 'package:kashir_pos/features/stock/data/stock_count_repository.dart';
import 'package:kashir_pos/features/stock/domain/models/stock_count_models.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_count_pdf_builder.dart';
import 'package:kashir_pos/features/stock/domain/services/stock_count_service.dart';
import 'package:kashir_pos/features/stock/presentation/counts/stock_count_review_screen.dart';
import 'package:kashir_pos/features/stock/presentation/counts/stock_counting_screen.dart';
import 'package:kashir_pos/features/stock/presentation/counts/stock_counts_list_screen.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';
import 'package:pdf/widgets.dart' as pw;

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
  late CounterService counterService;
  late StockCountRepository countRepo;
  late StockCountService countService;
  late pw.Font cairoFont;

  late User testOwner;
  late int unitId;
  late int prodId;

  setUpAll(() {
    final fontFile = File('assets/fonts/Cairo.ttf');
    final fontBytes = fontFile.readAsBytesSync();
    cairoFont = pw.Font.ttf(fontBytes.buffer.asByteData());
  });

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 10, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();
    auditService = AuditService(db: db, clock: clock);
    counterService = CounterService(db);
    countRepo = StockCountRepository(db: db, auditService: auditService, clock: clock);
    countService = StockCountService(
      countRepo: countRepo,
      counterService: counterService,
      permissionService: const PermissionService(),
      clock: clock,
    );

    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner-1',
            name: 'أحمد المالك',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 10,
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    testOwner = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    final units = await db.select(db.units).get();
    unitId = units.first.id;

    prodId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-1',
            name: 'جبنة بيضاء 500 جم',
            nameSearch: 'جبنة بيضاء 500 جم',
            unitId: unitId,
            costPrice: const drift.Value(1500),
            sellPrice: 2000,
            trackStock: const drift.Value(true),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Initial stock
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: 'sm-init',
            productId: prodId,
            qtyMilli: 50000, // 50 units
            type: 'opening',
            userId: testOwner.id,
            createdAt: clock.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  Widget createWidgetUnderTest(Widget child) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        clockProvider.overrideWithValue(clock),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(testOwner)),
        openShiftStreamProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  group('StockCountPdfBuilder', () {
    test('buildStockCountPdf produces valid PDF bytes for 80mm and A4', () async {
      final builder = StockCountPdfBuilder(font: cairoFont, fontBold: cairoFont);
      const businessInfo = ReceiptBusinessInfo(name: 'سوبرماركت البركة');

      final sampleCount = StockCount(
        id: 1,
        uuid: 'c-uuid-1',
        number: 'C-000001',
        userId: testOwner.id,
        scope: StockCountScope.full.value,
        status: StockCountStatus.confirmed.value,
        startedAt: clock.now(),
        confirmedAt: clock.now(),
        confirmedBy: testOwner.id,
      );

      final reviewData = StockCountReviewData(
        count: sampleCount,
        startedByName: 'أحمد المالك',
        confirmedByName: 'أحمد المالك',
        countedItems: [
          StockCountItemDetail(
            id: 1,
            countId: 1,
            productId: prodId,
            productName: 'جبنة بيضاء 500 جم',
            unitName: 'قطعة',
            systemQtyMilli: 50000,
            countedQtyMilli: 48000,
            unitCost: 1500,
            updatedAt: clock.now(),
          ),
        ],
        uncountedProducts: [],
      );

      final thermalBytes = await builder.buildStockCountPdf(
        data: reviewData,
        businessInfo: businessInfo,
        layout: ReportPdfLayout.thermal80mm,
      );
      expect(thermalBytes, isNotEmpty);
      expect(thermalBytes.sublist(0, 5), equals([0x25, 0x50, 0x44, 0x46, 0x2D]));

      final a4Bytes = await builder.buildStockCountPdf(
        data: reviewData,
        businessInfo: businessInfo,
        layout: ReportPdfLayout.a4,
      );
      expect(a4Bytes, isNotEmpty);
      expect(a4Bytes.sublist(0, 5), equals([0x25, 0x50, 0x44, 0x46, 0x2D]));
    });
  });

  group('StockCountsListScreen', () {
    testWidgets('renders active count card and list of past counts', (tester) async {
      // Create a draft count
      await countService.startCount(
        userId: testOwner.id,
        userRole: UserRole.owner,
        scope: StockCountScope.full,
      );

      await tester.pumpWidget(createWidgetUnderTest(const StockCountsListScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('سجل جرد المخزن'), findsOneWidget);
      expect(find.textContaining('يوجد جرد قيد التنفيذ'), findsOneWidget);
      expect(find.text('متابعة الجرد'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });

  group('StockCountingScreen', () {
    testWidgets('renders counting screen with items and blind mode toggle', (tester) async {
      final count = await countService.startCount(
        userId: testOwner.id,
        userRole: UserRole.owner,
        scope: StockCountScope.full,
      );

      await countService.recordItemCount(
        countId: count.id,
        productId: prodId,
        countedQtyMilli: 48000, // 48 units
      );

      await tester.pumpWidget(createWidgetUnderTest(StockCountingScreen(countId: count.id)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('جرد المخزن: #${count.number}'), findsOneWidget);
      expect(find.text('جبنة بيضاء 500 جم'), findsOneWidget);
      expect(find.text('48 قطعة'), findsOneWidget);
      expect(find.text('مراجعة واعتماد الجرد'), findsOneWidget);

      // Toggle blind mode
      final blindToggle = find.byIcon(Icons.visibility_off);
      expect(blindToggle, findsOneWidget);
      await tester.tap(blindToggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Blind mode turned off -> shows system stock
      expect(find.textContaining('رصيد النظام: 50'), findsOneWidget);
      expect(find.textContaining('الفارق: -2'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });

  group('StockCountReviewScreen', () {
    testWidgets('renders review screen with difference metrics and tabs', (tester) async {
      final count = await countService.startCount(
        userId: testOwner.id,
        userRole: UserRole.owner,
        scope: StockCountScope.full,
      );

      await countService.recordItemCount(
        countId: count.id,
        productId: prodId,
        countedQtyMilli: 48000, // 48 units (shortage 2 units = 30.00 EGP)
      );

      await tester.pumpWidget(createWidgetUnderTest(StockCountReviewScreen(countId: count.id)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('مراجعة نتائج الجرد'), findsOneWidget);
      expect(find.textContaining('الفروقات'), findsWidgets);
      expect(find.text('اعتماد وترحيل التسويات'), findsOneWidget);
      expect(find.text('إلغاء الجرد'), findsOneWidget);

      // Tap confirm button -> opens dialog
      await tester.tap(find.text('اعتماد وترحيل التسويات'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('تأكيد اعتماد وترحيل الجرد'), findsOneWidget);
      expect(find.text('تأكيد الترحيل النهائي'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
