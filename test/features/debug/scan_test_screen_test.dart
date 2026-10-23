import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/data/product_repository.dart';
import 'package:kashir_pos/features/catalog/domain/models/product_models.dart';
import 'package:kashir_pos/features/catalog/domain/services/barcode_service.dart';
import 'package:kashir_pos/features/debug/presentation/scan_test_screen.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settingsRepo;
  late ProductRepository productRepo;
  late BarcodeService barcodeService;
  late FakeClock clock;
  late int defaultCategoryId;
  late int defaultUnitId;

  setUp(() async {
    db = TestDb.create();
    settingsRepo = SettingsRepository(db: db);
    clock = FakeClock(DateTime.utc(2026, 10, 23, 10, 0, 0));
    productRepo = ProductRepository(db: db, clock: clock);
    barcodeService = BarcodeService(productRepository: productRepo);

    final categories = await db.select(db.categories).get();
    defaultCategoryId = categories.first.id;

    final units = await db.select(db.units).get();
    defaultUnitId = units.first.id;

    // Seed a product for testing
    await productRepo.createProduct(
      ProductInput(
        name: 'زبادي بلدي طازج',
        categoryId: defaultCategoryId,
        unitId: defaultUnitId,
        sellPrice: 1000, // 10 EGP
        costPrice: 750,
        barcodes: const ['6223334445556'],
      ),
      userId: 1,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestWidget() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        productRepositoryProvider.overrideWithValue(productRepo),
        barcodeServiceProvider.overrideWithValue(barcodeService),
      ],
      child: const MaterialApp(
        home: ScanTestScreen(),
      ),
    );
  }

  testWidgets('renders empty state initially', (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pump();

    expect(find.text('اختبار قارئ الباركود'), findsOneWidget);
    expect(find.text('جاهز للمسح'), findsOneWidget);
    expect(find.text('أدخل الباركود يدوياً أو بالسكانر...'), findsOneWidget);
  });

  testWidgets('manual barcode lookup finds product and displays card', (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pump();

    final inputFinder = find.byType(TextField);
    final arrowFinder = find.byIcon(Icons.arrow_forward);

    await tester.enterText(inputFinder, '6223334445556');
    await tester.tap(arrowFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('زبادي بلدي طازج'), findsOneWidget);
    expect(find.text('6223334445556'), findsOneWidget);
    expect(find.text('✍️ يدوي'), findsOneWidget);
    expect(find.text('جاهز للمسح'), findsNothing);
  });

  testWidgets('manual barcode lookup of unknown code displays not found state', (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pump();

    final inputFinder = find.byType(TextField);
    final arrowFinder = find.byIcon(Icons.arrow_forward);

    await tester.enterText(inputFinder, '9999999999999');
    await tester.tap(arrowFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('منتج غير مسجل'), findsOneWidget);
    expect(find.text('9999999999999'), findsOneWidget);
    expect(find.text('إضافة الآن'), findsOneWidget);
  });

  testWidgets('toggling camera switches between viewfinder and power-saver placeholder', (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pump();

    // Initially camera active
    expect(find.text('الكاميرا متوقفة لتوفير البطارية'), findsNothing);

    // Tap camera toggle in app bar
    final cameraToggle = find.byTooltip('إيقاف الكاميرا');
    expect(cameraToggle, findsOneWidget);
    await tester.tap(cameraToggle);
    await tester.pump();

    expect(find.text('الكاميرا متوقفة لتوفير البطارية'), findsOneWidget);
    expect(find.text('تشغيل'), findsOneWidget);

    // Turn camera back on
    await tester.tap(find.text('تشغيل'));
    await tester.pump();

    expect(find.text('الكاميرا متوقفة لتوفير البطارية'), findsNothing);
  });

  testWidgets('toggling sound updates settings repository', (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pump();

    expect(settingsRepo.getBool(SettingsKeys.scanSound, defaultValue: true), isTrue);

    final soundToggle = find.byTooltip('صوت المسح مفعل');
    expect(soundToggle, findsOneWidget);
    await tester.tap(soundToggle);
    await tester.pump();

    expect(settingsRepo.getBool(SettingsKeys.scanSound, defaultValue: true), isFalse);
  });
}
