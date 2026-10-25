import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kashir_pos/core/audit/audit_service.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/auth/auth_service.dart';
import 'package:kashir_pos/core/auth/permission_service.dart';
import 'package:kashir_pos/core/auth/pin_hasher.dart';
import 'package:kashir_pos/core/auth/user_repository.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/money/money.dart';
import 'package:kashir_pos/core/quantity/qty.dart';
import 'package:kashir_pos/core/services/counter_service.dart';
import 'package:kashir_pos/core/settings/settings_providers.dart';
import 'package:kashir_pos/core/settings/settings_repository.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/core/utils/providers.dart';
import 'package:kashir_pos/core/utils/uuid_generator.dart';
import 'package:kashir_pos/features/sales/data/invoice_repository.dart';
import 'package:kashir_pos/features/sales/data/sales_providers.dart';
import 'package:kashir_pos/features/sales/domain/models/cart.dart';
import 'package:kashir_pos/features/sales/domain/models/cart_line.dart';
import 'package:kashir_pos/features/sales/domain/models/invoice_with_details.dart';
import 'package:kashir_pos/features/sales/domain/services/cart_calculator.dart';
import 'package:kashir_pos/features/sales/domain/services/invoice_service.dart';
import 'package:kashir_pos/features/sales/presentation/returns_screen.dart';
import 'package:kashir_pos/features/sales/presentation/widgets/void_invoice_dialog.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';
import 'package:kashir_pos/features/shifts/data/shift_repository.dart';
import 'package:kashir_pos/features/shifts/domain/services/shift_service.dart';
import 'package:kashir_pos/features/stock/data/stock_repository.dart';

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
  late ShiftRepository shiftRepo;
  late ShiftService shiftService;
  late StockRepository stockRepo;
  late CounterService counterService;
  late InvoiceRepository invoiceRepo;
  late InvoiceService invoiceService;
  late AuthService authService;

  late User ownerUser;
  late User cashierUser;
  late Shift activeShift;
  late InvoiceWithDetails testInvoice;

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
  });

  setUp(() async {
    db = TestDb.create();
    clock = FakeClock(DateTime.utc(2026, 10, 24, 12, 0, 0));
    settingsRepo = SettingsRepository(db: db, clock: clock);
    await settingsRepo.init();

    auditService = AuditService(db: db, clock: clock);
    shiftRepo = ShiftRepository(db: db);
    shiftService = ShiftService(
      db: db,
      shiftRepo: shiftRepo,
      settingsRepo: settingsRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
      clock: clock,
      uuidGenerator: const UuidGenerator(),
    );
    stockRepo = StockRepository(db: db);
    counterService = CounterService(db);
    invoiceRepo = InvoiceRepository(db: db, clock: clock);
    invoiceService = InvoiceService(
      db: db,
      invoiceRepo: invoiceRepo,
      stockRepo: stockRepo,
      shiftService: shiftService,
      counterService: counterService,
      cartCalculator: const CartCalculator(),
      settingsRepo: settingsRepo,
      auditService: auditService,
      permissionService: const PermissionService(),
      clock: clock,
    );

    // Hash for PIN "1234"
    final pinHasher = PinHasher();
    final ownerSalt = Uint8List(16);
    final ownerHash = await pinHasher.hashPin('1234', ownerSalt);

    final userRepo = UserRepository(db: db, auditService: auditService);
    authService = AuthService(
      userRepository: userRepo,
      settingsRepo: settingsRepo,
      auditService: auditService,
      clock: clock,
      pinHasher: pinHasher,
    );

    final ownerId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-owner',
            name: 'صاحب المتجر',
            role: 'owner',
            pinHash: ownerHash,
            pinSalt: ownerSalt,
            pinIterations: 100,
            failedAttempts: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    ownerUser = await (db.select(db.users)..where((u) => u.id.equals(ownerId))).getSingle();

    final cashierSalt = Uint8List(16);
    final cashierHash = await pinHasher.hashPin('0000', cashierSalt);
    final cashierId = await db.into(db.users).insert(
          UsersCompanion.insert(
            uuid: 'user-cashier',
            name: 'أحمد الكاشير',
            role: 'cashier',
            pinHash: cashierHash,
            pinSalt: cashierSalt,
            pinIterations: 100,
            failedAttempts: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );
    cashierUser = await (db.select(db.users)..where((u) => u.id.equals(cashierId))).getSingle();

    // Shift
    final shiftId = await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            uuid: 'shift-1',
            deviceId: 'A',
            openedBy: ownerId,
            openedAt: clock.now(),
            openingCash: 50000,
            status: 'open',
          ),
        );
    activeShift = await (db.select(db.shifts)..where((s) => s.id.equals(shiftId))).getSingle();

    final unit = await (db.select(db.units)..where((u) => u.name.equals('قطعة'))).getSingle();

    final prodId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            uuid: 'prod-ret-1',
            name: 'شيبسي عائلي',
            nameSearch: 'شيبسي عائلي',
            unitId: unit.id,
            sellPrice: 2000, // 20.00 EGP
            costPrice: const drift.Value(1200),
            trackStock: const drift.Value(true),
            minStockMilli: const drift.Value(0),
            createdAt: clock.now(),
            updatedAt: clock.now(),
          ),
        );

    // Initial stock
    await db.into(db.stockMovements).insert(
          StockMovementsCompanion.insert(
            uuid: 'init-stock-chips',
            productId: prodId,
            qtyMilli: 20000,
            type: 'opening',
            userId: ownerId,
            createdAt: clock.now(),
          ),
        );

    // Sale of 3 bags
    final sale = await invoiceService.createSale(
      CreateSaleParams(
        cart: Cart(
          id: 'cart-test-ret',
          lines: [
            CartLine(
              id: 'l1',
              productId: prodId,
              productName: 'شيبسي عائلي',
              unitName: 'قطعة',
              qty: const Qty(3000),
              unitPrice: const Money(2000),
              unitCost: const Money(1200),
            ),
          ],
          createdAt: clock.now(),
        ),
        userId: ownerId,
        shiftId: activeShift.id,
        paidAmountPiasters: 6000,
      ),
    );

    testInvoice = sale;
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp({
    required Widget child,
    required User user,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        currentUserProvider.overrideWith(() => FakeCurrentUserNotifier(user)),
        openShiftStreamProvider.overrideWith((ref) => Stream.value(activeShift)),
        invoiceServiceProvider.overrideWithValue(invoiceService),
        invoiceRepositoryProvider.overrideWithValue(invoiceRepo),
        authServiceProvider.overrideWithValue(authService),
      ],
      child: MaterialApp(
        home: child,
      ),
    );
  }

  group('ReturnsScreen Widget Tests', () {
    testWidgets('Displays returnable items with sold, remaining, and live refund calculation', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          child: ReturnsScreen(initialInvoice: testInvoice),
          user: ownerUser,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مرتجع المبيعات'), findsOneWidget);
      expect(find.textContaining('فاتورة: ${testInvoice.invoice.number}'), findsOneWidget);
      expect(find.text('شيبسي عائلي'), findsOneWidget);
      expect(find.textContaining('المتاح للإرجاع: 3 قطعة'), findsOneWidget);

      // Increment return quantity to 1
      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();

      // Total refund should show 20.00 EGP
      expect(find.textContaining('20.00'), findsWidgets);

      // Increment to 2
      await tester.tap(find.byIcon(Icons.add_circle_outline));
      await tester.pumpAndSettle();

      // Total refund should show 40.00 EGP
      expect(find.textContaining('40.00'), findsWidgets);

      // Confirm return
      await tester.tap(find.text('تأكيد المرتجع'));
      await tester.pumpAndSettle();

      // Return success dialog should open
      expect(find.text('تم عمل المرتجع بنجاح'), findsOneWidget);
      expect(find.textContaining('R-'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('ReturnsScreen without initialInvoice displays tabs and recent sales', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          child: const ReturnsScreen(),
          user: ownerUser,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مرتجع المبيعات'), findsOneWidget);
      expect(find.text('سجل المرتجعات'), findsOneWidget);
      expect(find.text('عمل مرتجع'), findsOneWidget);

      // Initially on history tab
      expect(find.text('لا توجد مرتجعات مسجلة'), findsOneWidget);

      // Switch to new return tab
      await tester.tap(find.text('عمل مرتجع'));
      await tester.pumpAndSettle();

      // Recent sales section is visible with our test invoice
      expect(find.textContaining('أحدث فواتير البيع'), findsOneWidget);
      expect(find.text(testInvoice.invoice.number), findsOneWidget);
      expect(find.text('إرجاع'), findsOneWidget);

      // Tapping "إرجاع" selects the invoice and loads its items
      await tester.tap(find.text('إرجاع'));
      await tester.pumpAndSettle();

      expect(find.text('شيبسي عائلي'), findsOneWidget);
      expect(find.textContaining('المتاح للإرجاع: 3 قطعة'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 200));
    });
  });

  group('VoidInvoiceDialog Widget Tests', () {
    testWidgets('Manager can void invoice with reason', (tester) async {
      bool successCalled = false;

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: VoidInvoiceDialog(
              details: testInvoice,
              onSuccess: () => successCalled = true,
            ),
          ),
          user: ownerUser,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تأكيد إلغاء الفاتورة'), findsOneWidget);
      expect(find.text(testInvoice.invoice.number), findsOneWidget);

      // Try confirm without reason -> Validation error
      await tester.tap(find.text('تأكيد الإلغاء'));
      await tester.pumpAndSettle();

      expect(find.text('يرجى كتابة سبب الإلغاء'), findsOneWidget);
      expect(successCalled, isFalse);

      // Enter reason and confirm
      await tester.enterText(find.byType(TextFormField).first, 'خطأ في الأصناف');
      await tester.pumpAndSettle();

      await tester.tap(find.text('تأكيد الإلغاء'));
      await tester.pumpAndSettle();

      expect(successCalled, isTrue);

      // Check DB
      final updated = await invoiceRepo.getInvoiceById(testInvoice.invoice.id);
      expect(updated!.status, 'voided');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Cashier requires manager PIN approval in VoidInvoiceDialog', (tester) async {
      bool successCalled = false;

      await tester.pumpWidget(
        buildTestApp(
          child: Scaffold(
            body: VoidInvoiceDialog(
              details: testInvoice,
              onSuccess: () => successCalled = true,
            ),
          ),
          user: cashierUser,
        ),
      );
      await tester.pumpAndSettle();

      // Manager PIN field visible for Cashier
      expect(find.text('رقم PIN للمدير للموافقة *'), findsOneWidget);

      // Enter reason and WRONG PIN
      await tester.enterText(find.widgetWithText(TextFormField, 'رقم PIN للمدير للموافقة *'), '9999');
      await tester.enterText(find.widgetWithText(TextFormField, 'سبب الإلغاء (إجباري) *'), 'سبب تجريبي');
      await tester.pumpAndSettle();

      await tester.tap(find.text('تأكيد الإلغاء'));
      await tester.pumpAndSettle();

      expect(find.text('رقم PIN غير صحيح أو ليس لديه صلاحية المدير'), findsOneWidget);
      expect(successCalled, isFalse);

      // Enter CORRECT manager PIN (1234)
      await tester.enterText(find.widgetWithText(TextFormField, 'رقم PIN للمدير للموافقة *'), '1234');
      await tester.pumpAndSettle();

      await tester.tap(find.text('تأكيد الإلغاء'));
      await tester.pumpAndSettle();

      expect(successCalled, isTrue);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
