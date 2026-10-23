import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/app/app.dart';

void main() {
  testWidgets('KashirApp smoke test', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: KashirApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('نقطة البيع (Sale)'), findsOneWidget);
  });
}
