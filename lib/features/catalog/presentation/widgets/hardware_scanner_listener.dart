import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/utils/clock.dart';

/// Pure Dart state buffer for detecting rapid keystroke bursts from
/// hardware barcode scanners (USB / Bluetooth HID keyboard wedges).
class HardwareScannerBuffer {
  HardwareScannerBuffer({
    this.maxInterKeyInterval = const Duration(milliseconds: 50),
    this.minBarcodeLength = 4,
    this.clock = const SystemClock(),
  });

  final Duration maxInterKeyInterval;
  final int minBarcodeLength;
  final Clock clock;

  final StringBuffer _buffer = StringBuffer();
  DateTime? _lastKeystrokeTime;

  /// Current buffer content (for inspection/testing).
  String get currentBuffer => _buffer.toString();

  /// Processes a single [KeyEvent]. Returns the scanned barcode string if an Enter key
  /// completed a valid rapid burst, otherwise returns `null`.
  String? processKeyEvent(KeyEvent event, [DateTime? simulatedNow]) {
    // Only process key-down events
    if (event is! KeyDownEvent) return null;

    final now = simulatedNow ?? clock.now();

    // Check if inter-key interval was exceeded (slow human typing)
    if (_lastKeystrokeTime != null && _buffer.isNotEmpty) {
      final elapsed = now.difference(_lastKeystrokeTime!);
      if (elapsed > maxInterKeyInterval) {
        _buffer.clear();
      }
    }

    // Check for Enter key (terminator)
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (_buffer.length >= minBarcodeLength) {
        final result = _buffer.toString();
        _buffer.clear();
        _lastKeystrokeTime = null;
        return result;
      } else {
        _buffer.clear();
        _lastKeystrokeTime = null;
        return null;
      }
    }

    // Collect printable character
    final char = event.character;
    if (char != null && char.isNotEmpty && char.codeUnitAt(0) >= 32) {
      _buffer.write(char);
      _lastKeystrokeTime = now;
    }

    return null;
  }

  /// Resets the buffer manually.
  void clear() {
    _buffer.clear();
    _lastKeystrokeTime = null;
  }
}

/// Widget that listens for rapid hardware barcode scanner keystrokes
/// (HID keyboard wedge) and notifies [onBarcodeScanned].
class HardwareScannerListener extends StatefulWidget {
  const HardwareScannerListener({
    required this.child,
    required this.onBarcodeScanned,
    super.key,
    this.maxInterKeyInterval = const Duration(milliseconds: 50),
    this.minBarcodeLength = 4,
    this.ignoreWhenTextFieldFocused = true,
    this.enabled = true,
  });

  final Widget child;
  final ValueChanged<String> onBarcodeScanned;
  final Duration maxInterKeyInterval;
  final int minBarcodeLength;
  final bool ignoreWhenTextFieldFocused;
  final bool enabled;

  @override
  State<HardwareScannerListener> createState() => _HardwareScannerListenerState();
}

class _HardwareScannerListenerState extends State<HardwareScannerListener> {
  late final HardwareScannerBuffer _scannerBuffer;
  final FocusNode _focusNode = FocusNode(debugLabel: 'HardwareScannerListenerFocus');

  @override
  void initState() {
    super.initState();
    _scannerBuffer = HardwareScannerBuffer(
      maxInterKeyInterval: widget.maxInterKeyInterval,
      minBarcodeLength: widget.minBarcodeLength,
    );
  }

  @override
  void didUpdateWidget(HardwareScannerListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.maxInterKeyInterval != widget.maxInterKeyInterval ||
        oldWidget.minBarcodeLength != widget.minBarcodeLength) {
      _scannerBuffer.clear();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _handleKeyEvent(KeyEvent event) {
    if (!widget.enabled) return;

    // Check if an editable text field is currently focused
    if (widget.ignoreWhenTextFieldFocused) {
      final primaryFocus = FocusManager.instance.primaryFocus;
      if (primaryFocus != null && primaryFocus.context != null) {
        final ctx = primaryFocus.context!;
        final isEditable = ctx.findAncestorStateOfType<EditableTextState>() != null ||
            ctx.findAncestorWidgetOfExactType<EditableText>() != null;
        if (isEditable) {
          _scannerBuffer.clear();
          return;
        }
      }
    }

    final barcode = _scannerBuffer.processKeyEvent(event);
    if (barcode != null) {
      widget.onBarcodeScanned(barcode);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: widget.child,
    );
  }
}
