import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/features/sales/presentation/invoices_screen.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/invoice_detail_sheet.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';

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
  late User ownerUser;
  late User cashierUser;

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
  });

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    // Insert owner and cashier
    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner',
            name: 'صاحب العمل',
            role: 'owner',
            pinHash: drift.Uint8List(32),
            pinSalt: drift.Uint8List(16),
            pinIterations: 100,
            failedAttempts: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier',
            name: 'أحمد الكاشير',
            role: 'cashier',
            pinHash: drift.Uint8List(32),
            pinSalt: drift.Uint8List(16),
            pinIterations: 100,
            failedAttempts: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(cashierId))).getSingle();

    // Insert a shift
    final shiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-1',
            deviceId: 'A',
            openedBy: cashierId,
            openedAt: clock.now(),
            openingCash: 10000,
            status: 'open',
          ),
        );

    // Seed unit
    final unit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();

    // Insert product
    final prodId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-1',
            name: 'بسكويت شاي',
            nameSearch: 'بسكويت شاي',
            unitId: unit.id,
            sellPrice: 1500,
            minStockMilli: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Insert invoice 1 (cash)
    final invoiceId1 = await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-uuid-1',
            number: 'INV-000001',
            type: 'sale',
            shiftId: shiftId,
            userId: cashierId,
            status: const drift.Value('completed'),
            subtotal: 3000,
            discountAmount: const drift.Value(0),
            taxAmount: const drift.Value(0),
            total: 3000,
            paidAmount: 3000,
            paymentMethod: const drift.Value('cash'),
            creditAmount: 0,
            createdAt: clock.now(),
          ),
        );

    await db.into(db.invoiceItems).insert(
          InvoiceItemsCompanion.insert(
            invoiceId: invoiceId1,
            productId: prodId,
            productName: 'بسكويت شاي',
            unitName: 'قطعة',
            qtyMilli: 2000,
            baseQtyMilli: 2000,
            unitPrice: 1500,
            unitCost: 1000,
            lineTotal: 3000,
          ),
        );

    // Insert a test customer
    final custId = await db.into(db.customers).insert(
          CustomersCompanion.insert(
            uuid: 'cust-1',
            name: 'عميل آجل تجريبي',
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Insert a second closed shift for owner
    final shiftId2 = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-2',
            deviceId: 'A',
            openedBy: ownerId,
            openedAt: clock.now().subtract(const Duration(hours: 5)),
            openingCash: 5000,
            status: 'closed',
          ),
        );

    // Insert invoice 2 (credit in shift 2)
    await db.into(db.invoices).insert(
          InvoicesCompanion.insert(
            uuid: 'inv-uuid-2',
            number: 'INV-000002',
            type: 'sale',
            shiftId: shiftId2,
            userId: ownerId,
            customerId: drift.Value(custId),
            status: const drift.Value('completed'),
            subtotal: 5000,
            discountAmount: const drift.Value(0),
            taxAmount: const drift.Value(0),
            total: 5000,
            paidAmount: 2000,
            paymentMethod: const drift.Value('cash'),
            creditAmount: 3000,
            createdAt: clock.now().subtract(const Duration(hours: 2)),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp({
    required User user,
    Shift? openShift,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(user)),
        openShiftStreamProvider.overrideWith((ref) => Stream.value(openShift)),
      ],
      child: const MaterialApp(
        home: InvoicesScreen(),
      ),
    );
  }

  group('InvoicesScreen Widget Tests', () {
    testWidgets('Manager sees all invoices with numbers, amounts, and day grouping', (tester) async {
      await tester.pumpWidget(buildTestApp(user: ownerUser));
      await tester.pumpAndSettle();

      expect(find.text('سجل الفواتير'), findsOneWidget);

      // Both invoices should be visible to manager
      expect(find.text('INV-000001'), findsOneWidget);
      expect(find.text('INV-000002'), findsOneWidget);

      // Totals
      expect(find.textContaining('30.00'), findsWidgets);
      expect(find.textContaining('50.00'), findsWidgets);

      // Payment chips
      expect(find.text('نقداً'), findsWidgets);
      expect(find.text('آجل'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Cashier only sees invoices from their open shift', (tester) async {
      final activeShift = await (db.select(db.shifts)..where((s) => s.id.equals(1))).getSingle();

      await tester.pumpWidget(buildTestApp(user: cashierUser, openShift: activeShift));
      await tester.pumpAndSettle();

      // Cashier chip "الوردية الحالية" visible in AppBar
      expect(find.text('الوردية الحالية'), findsOneWidget);

      // Shift 1 invoice visible
      expect(find.text('INV-000001'), findsOneWidget);

      // Shift 2 invoice should NOT be visible
      expect(find.text('INV-000002'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Tapping invoice opens InvoiceDetailSheet with line items and reprint button', (tester) async {
      await tester.pumpWidget(buildTestApp(user: ownerUser));
      await tester.pumpAndSettle();

      // Tap on INV-000001 card
      await tester.tap(find.text('INV-000001'));
      await tester.pumpAndSettle();

      // Sheet opens
      expect(find.byType(InvoiceDetailSheet), findsOneWidget);
      expect(find.text('بنود الفاتورة'), findsOneWidget);
      expect(find.text('بسكويت شاي'), findsOneWidget);
      expect(find.text('الصافي المطلوب'), findsOneWidget);
      expect(find.text('إعادة طباعة (نسخة)'), findsOneWidget);
      expect(find.text('مشاركة PDF'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Search query filters invoice list dynamically', (tester) async {
      await tester.pumpWidget(buildTestApp(user: ownerUser));
      await tester.pumpAndSettle();

      // Search for "000002"
      await tester.enterText(find.byType(TextField), '000002');
      await tester.pumpAndSettle();

      expect(find.text('INV-000002'), findsOneWidget);
      expect(find.text('INV-000001'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
