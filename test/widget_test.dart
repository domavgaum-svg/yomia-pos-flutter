import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/app/app.dart';
import 'package:kashir_pos/app/router.dart';

void main() {
  testWidgets('KashirApp boots into Setup Wizard on fresh run', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: KashirApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أهلاً بك في كاشير'), findsOneWidget);
  });

  testWidgets('KashirApp boots into Sale screen when setup is completed',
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
