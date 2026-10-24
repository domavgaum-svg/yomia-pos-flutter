import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/app/app.dart';
import 'package:kashir_pos/app/router.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/features/shifts/data/shift_providers.dart';

void main() {
  final testUser = User(
    id: 1,
    uuid: 'user-uuid-1',
    name: 'المالك طارق',
    pinHash: Uint8List(32),
    pinSalt: Uint8List(16),
    pinIterations: 10,
    role: 'owner',
    isActive: true,
    failedAttempts: 0,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final testShift = Shift(
    id: 1,
    uuid: 'shift-uuid-1',
    deviceId: 'default',
    openedBy: 1,
    openedAt: DateTime.utc(2026, 1, 1),
    openingCash: 50000,
    status: 'open',
  );

  testWidgets('KashirApp boots into Setup Wizard on fresh run', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: KashirApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أهلاً بك في يومية'), findsOneWidget);
  });

  testWidgets('KashirApp boots into Lock screen when setup is completed but not authenticated',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStateProvider.overrideWithValue(
            const AppState(setupCompleted: true, isAuthenticated: false),
          ),
          allUsersProvider.overrideWith((ref) => [testUser]),
        ],
        child: const KashirApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تسجيل الدخول'), findsOneWidget);
  });

  testWidgets('KashirApp shows ShiftGuard on Sale screen when authenticated with no open shift',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStateProvider.overrideWithValue(
            const AppState(setupCompleted: true, isAuthenticated: true),
          ),
          openShiftStreamProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: const KashirApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الوردية مغلقة'), findsOneWidget);
    expect(find.text('فتح وردية الآن'), findsOneWidget);
  });

  testWidgets('KashirApp boots into Sale screen when setup is completed, authenticated, and shift is open',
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

    expect(find.text('نقطة البيع'), findsOneWidget);
    expect(find.text('السلة فارغة'), findsOneWidget);
  });
}
