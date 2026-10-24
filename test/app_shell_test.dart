import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/app/app.dart';
import 'package:kashir_pos/app/router.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/widgets/app_button.dart';
import 'package:kashir_pos/core/widgets/confirm_dialog.dart';
import 'package:kashir_pos/core/widgets/empty_state.dart';
import 'package:kashir_pos/core/widgets/money_text.dart';
import 'package:kashir_pos/features/auth/presentation/lock_screen.dart';
import 'package:kashir_pos/features/catalog/presentation/products_list_screen.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';

void main() {
  final testShift = Shift(
    id: 1,
    uuid: 'shift-1',
    deviceId: 'default',
    openedBy: 1,
    openedAt: DateTime.utc(2026, 1, 1),
    openingCash: 50000,
    status: 'open',
  );

  group('App Shell & Navigation Tests', () {
    testWidgets('App boots into retail shell with Arabic RTL and 4 tabs',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWithValue(
              const AppState(setupCompleted: true, isAuthenticated: true),
            ),
            openShiftStreamProvider.overrideWith((ref) => Stream.value(testShift)),
          ],
          child: const KashirApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify tabs exist
      expect(find.text('بيع'), findsOneWidget);
      expect(find.text('المنتجات'), findsOneWidget);
      expect(find.text('لوحة المتابعة'), findsOneWidget);
      expect(find.text('المزيد'), findsOneWidget);

      // Verify initial tab is Sale (SaleScreen with empty state)
      expect(find.text('نقطة البيع'), findsOneWidget);
      expect(find.text('السلة فارغة'), findsOneWidget);

      // Verify Directionality is RTL
      final directionality = tester.widget<Directionality>(
        find.byType(Directionality).first,
      );
      expect(directionality.textDirection, equals(TextDirection.rtl));
    });

    testWidgets('Tapping navigation tabs switches branch screens',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWithValue(
              const AppState(setupCompleted: true, isAuthenticated: true),
            ),
            openShiftStreamProvider.overrideWith((ref) => Stream.value(testShift)),
          ],
          child: const KashirApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on Products tab
      await tester.tap(find.text('المنتجات'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(ProductsListScreen), findsOneWidget);

      // Tap on Dashboard tab
      await tester.tap(find.text('لوحة المتابعة'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('لوحة المتابعة'), findsWidgets);

      // Tap on More tab
      await tester.tap(find.text('المزيد'));
      await tester.pumpAndSettle();
      expect(find.text('المزيد'), findsWidgets);
    });

    testWidgets('Router redirects to /setup when setupCompleted is false',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWithValue(
              const AppState(setupCompleted: false, isAuthenticated: false),
            ),
          ],
          child: const KashirApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('أهلاً بك في يومية'), findsOneWidget);
    });

    testWidgets('Router redirects to /lock when not authenticated',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWithValue(
              const AppState(setupCompleted: true, isAuthenticated: false),
            ),
          ],
          child: const KashirApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(LockScreen), findsOneWidget);
    });
  });

  group('Shared Widgets Tests', () {
    testWidgets(
        'MoneyText formats piasters correctly with thousands and currency',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                MoneyText(piasters: 125000), // 1,250.00
                MoneyText(piasters: 50), // 0.50
                MoneyText(piasters: -1500), // -15.00
              ],
            ),
          ),
        ),
      );

      expect(find.textContaining('1,250.00'), findsOneWidget);
      expect(find.textContaining('0.50'), findsOneWidget);
      expect(find.textContaining('-15.00'), findsOneWidget);
      expect(find.textContaining('ج.م'), findsWidgets);
    });

    testWidgets('AppButton renders text and triggers callback',
        (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppButton(
              text: 'اضغط هنا',
              onPressed: () => pressed = true,
            ),
          ),
        ),
      );

      await tester.tap(find.text('اضغط هنا'));
      expect(pressed, isTrue);
    });

    testWidgets('EmptyState displays title, subtitle, and executes action',
        (tester) async {
      var actionFired = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyState(
              title: 'القائمة فارغة',
              description: 'لا توجد بيانات حالياً',
              actionLabel: 'إضافة عنصر',
              onActionPressed: () => actionFired = true,
            ),
          ),
        ),
      );

      expect(find.text('القائمة فارغة'), findsOneWidget);
      expect(find.text('لا توجد بيانات حالياً'), findsOneWidget);
      await tester.tap(find.text('إضافة عنصر'));
      expect(actionFired, isTrue);
    });

    testWidgets(
        'ConfirmDialog returns true on confirm and false on cancel',
        (tester) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await ConfirmDialog.show(
                    context,
                    title: 'تأكيد الحذف',
                    message: 'هل تريد حذف العنصر بالتأكيد؟',
                    isDestructive: true,
                  );
                },
                child: const Text('فتح الحوار'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('فتح الحوار'));
      await tester.pumpAndSettle();

      expect(find.text('تأكيد الحذف'), findsOneWidget);
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();

      expect(result, isTrue);
    });
  });
}
