import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/features/catalog/data/catalog_providers.dart';
import 'package:kashir_pos/features/catalog/domain/services/csv_import_service.dart';
import 'package:kashir_pos/features/catalog/domain/services/csv_parser_service.dart';
import 'package:kashir_pos/features/catalog/presentation/product_csv_import_screen.dart';
import 'package:kashir_pos/l10n/app_localizations.dart';

import '../../helpers/test_db.dart';

/// Fake notifier that returns a fixed user without touching the DB.
class FakeCurrentUserNotifier extends CurrentUserNotifier {
  FakeCurrentUserNotifier(this._user);
  final User? _user;

  @override
  User? build() => _user;
}

void main() {
  late AppDatabase db;
  late AuditService auditService;
  late CsvParserService parserService;
  late CsvImportService importService;
  late User testOwner;

  setUp(() async {
    db = TestDb.create();
    auditService = AuditService(db: db);
    parserService = const CsvParserService();
    importService = CsvImportService(
      db: db,
      auditService: auditService,
      parserService: parserService,
    );

    final userId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner-import',
            name: 'Test Owner',
            role: 'owner',
            pinHash: Uint8List(32),
            pinSalt: Uint8List(16),
            pinIterations: 100000,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );

    testOwner = await (db.select(db.users)..where((u) => u.id.equals(userId))).getSingle();
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestWidget({User? currentUser}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(currentUser ?? testOwner)),
        auditServiceProvider.overrideWithValue(auditService),
        csvParserServiceProvider.overrideWithValue(parserService),
        csvImportServiceProvider.overrideWithValue(importService),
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
        home: ProductCsvImportScreen(),
      ),
    );
  }

  testWidgets('ProductCsvImportScreen initial state renders intro card and action buttons', (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('استيراد المنتجات من CSV'), findsOneWidget);
    expect(find.text('إضافة كميات كبيرة بملف إكسل / CSV'), findsOneWidget);
    expect(find.text('تحميل نموذج إكسل / CSV التجريبي'), findsOneWidget);
    expect(find.text('اختيار ملف CSV من الجهاز'), findsOneWidget);
  });
}
