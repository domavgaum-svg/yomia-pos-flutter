import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/core/utils/clock.dart';
import 'package:kashir_pos/features/catalog/presentation/widgets/hardware_scanner_listener.dart';

void main() {
  group('HardwareScannerBuffer (Pure Dart Timing Tests)', () {
    late FakeClock clock;
    late HardwareScannerBuffer buffer;

    setUp(() {
      clock = FakeClock(DateTime(2026, 10, 23, 12, 0, 0));
      buffer = HardwareScannerBuffer(
        maxInterKeyInterval: const Duration(milliseconds: 50),
        minBarcodeLength: 4,
        clock: clock,
      );
    });

    KeyDownEvent createEvent(String char, LogicalKeyboardKey logicalKey) {
      return KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.keyA,
        logicalKey: logicalKey,
        character: char,
        timeStamp: Duration.zero,
      );
    }

    test('rapid keystrokes (< 50ms) terminated by Enter returns full barcode', () {
      const barcode = '6221234567';
      String? result;

      for (var i = 0; i < barcode.length; i++) {
        clock.advance(const Duration(milliseconds: 15)); // rapid keystrokes (15ms gap)
        final char = barcode[i];
        final event = createEvent(char, LogicalKeyboardKey.keyA);
        result = buffer.processKeyEvent(event);
        expect(result, isNull);
      }

      // Scanner sends Enter key within 15ms
      clock.advance(const Duration(milliseconds: 15));
      final enterEvent = createEvent('\n', LogicalKeyboardKey.enter);
      result = buffer.processKeyEvent(enterEvent);

      expect(result, '6221234567');
      expect(buffer.currentBuffer, isEmpty);
    });

    test('slow human typing (> 50ms) resets the buffer and rejects the barcode', () {
      // Type '622' rapidly
      buffer.processKeyEvent(createEvent('6', LogicalKeyboardKey.digit6));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('2', LogicalKeyboardKey.digit2));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('2', LogicalKeyboardKey.digit2));

      // Pause for 120ms (human delay)
      clock.advance(const Duration(milliseconds: 120));

      // Type '123' and Enter
      buffer.processKeyEvent(createEvent('1', LogicalKeyboardKey.digit1));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('2', LogicalKeyboardKey.digit2));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('3', LogicalKeyboardKey.digit3));
      clock.advance(const Duration(milliseconds: 10));

      final enterResult = buffer.processKeyEvent(createEvent('\n', LogicalKeyboardKey.enter));

      // Because '622' was wiped after 120ms, only '123' remained.
      // But min length is 4, so '123' (< 4) is discarded!
      expect(enterResult, isNull);
    });

    test('short barcodes (< 4 characters) are discarded', () {
      buffer.processKeyEvent(createEvent('1', LogicalKeyboardKey.digit1));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('2', LogicalKeyboardKey.digit2));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('3', LogicalKeyboardKey.digit3));
      clock.advance(const Duration(milliseconds: 10));

      final result = buffer.processKeyEvent(createEvent('\n', LogicalKeyboardKey.enter));
      expect(result, isNull);
      expect(buffer.currentBuffer, isEmpty);
    });

    test('preserves leading zeros intact', () {
      const barcode = '000456789';
      String? result;

      for (var i = 0; i < barcode.length; i++) {
        clock.advance(const Duration(milliseconds: 20));
        result = buffer.processKeyEvent(createEvent(barcode[i], LogicalKeyboardKey.digit0));
      }

      clock.advance(const Duration(milliseconds: 20));
      result = buffer.processKeyEvent(createEvent('\n', LogicalKeyboardKey.enter));

      expect(result, '000456789');
    });

    test('ignores non-printable control keys without breaking buffer', () {
      buffer.processKeyEvent(createEvent('6', LogicalKeyboardKey.digit6));
      clock.advance(const Duration(milliseconds: 10));
      // Shift pressed (no character)
      buffer.processKeyEvent(createEvent('', LogicalKeyboardKey.shiftLeft));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('2', LogicalKeyboardKey.digit2));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('2', LogicalKeyboardKey.digit2));
      clock.advance(const Duration(milliseconds: 10));
      buffer.processKeyEvent(createEvent('1', LogicalKeyboardKey.digit1));
      clock.advance(const Duration(milliseconds: 10));

      final result = buffer.processKeyEvent(createEvent('\n', LogicalKeyboardKey.enter));
      expect(result, '6221');
    });
  });

  group('HardwareScannerListener Widget Tests', () {
    testWidgets('fires onBarcodeScanned on rapid synthetic keyboard input', (tester) async {
      String? scannedBarcode;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HardwareScannerListener(
              onBarcodeScanned: (code) => scannedBarcode = code,
              child: const Text('Listener Active'),
            ),
          ),
        ),
      );
      await tester.pump();

      // Send rapid synthetic key events via WidgetTester
      await tester.sendKeyEvent(LogicalKeyboardKey.digit6, character: '6');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2, character: '2');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2, character: '2');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1, character: '1');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(scannedBarcode, '6221');
    });

    testWidgets('does not intercept when an editable text field is focused', (tester) async {
      String? scannedBarcode;
      final textController = TextEditingController();
      final focusNode = FocusNode();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HardwareScannerListener(
              onBarcodeScanned: (code) => scannedBarcode = code,
              child: Column(
                children: [
                  const Text('Hardware Scanner Screen'),
                  TextField(
                    focusNode: focusNode,
                    controller: textController,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Explicitly request focus on the TextField
      focusNode.requestFocus();
      await tester.pump();

      expect(focusNode.hasFocus, isTrue);

      // Now send key events
      await tester.sendKeyEvent(LogicalKeyboardKey.digit6, character: '6');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2, character: '2');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2, character: '2');
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1, character: '1');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      // HardwareScannerListener should NOT emit barcode because TextField has focus
      expect(scannedBarcode, isNull);
    });
  });
}
