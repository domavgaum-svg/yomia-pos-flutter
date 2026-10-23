import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/app/app.dart';
import 'package:kashir_pos/app/router.dart';
import 'package:kashir_pos/core/auth/auth_providers.dart';
import 'package:kashir_pos/core/db/app_database.dart';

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

  testWidgets('KashirApp boots into Sale screen when setup is completed and authenticated',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appStateProvider.overrideWithValue(
            const AppState(setupCompleted: true, isAuthenticated: true),
          ),
        ],
        child: const KashirApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('نقطة البيع (Sale)'), findsOneWidget);
  });
}
