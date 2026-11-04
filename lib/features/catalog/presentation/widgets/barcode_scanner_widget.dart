import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/feedback/scan_feedback.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../sales/data/sales_providers.dart';

/// Camera barcode scanner widget powered by [MobileScanner].
///
/// Features:
/// - Supports standard retail and wholesale formats (EAN-13, EAN-8, Code 128, QR, UPC-A, UPC-E).
/// - Debounces repeated scans of the same code within [sameCodeDebounceDuration] (default 1200 ms).
/// - Emits acoustic/tactile feedback on valid scans.
/// - Includes flashlight (torch) and camera flip toggles.
/// - Built-in permission-denied and error states with Arabic copy.
class BarcodeScannerWidget extends ConsumerStatefulWidget {
  const BarcodeScannerWidget({
    required this.onBarcodeScanned,
    super.key,
    this.sameCodeDebounceDuration = const Duration(milliseconds: 1200),
    this.controller,
    this.overlayBuilder,
    this.showControls = true,
    this.onManualEntryPressed,
  });

  /// Callback fired when a barcode is detected and passes the debounce filter.
  final ValueChanged<String> onBarcodeScanned;

  /// Cooldown window before the exact same barcode can be emitted again.
  final Duration sameCodeDebounceDuration;

  /// Optional external controller. If null, an internal one is managed.
  final MobileScannerController? controller;

  /// Optional custom overlay builder.
  final Widget Function(BuildContext context, BoxConstraints constraints)? overlayBuilder;

  /// Whether to show the top controls bar (torch, camera flip).
  final bool showControls;

  /// Optional callback when user taps "Manual entry" on permission failure.
  final VoidCallback? onManualEntryPressed;

  /// Opens a camera scanner dialog and returns the first scanned barcode.
  static Future<String?> showScanner(BuildContext context, {String? title}) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final controller = TextEditingController();
      return showDialog<String>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: Text(title ?? 'مسح أو إدخال الباركود'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'امسح بالباركود اليدوي (USB) أو اكتب الرقم...',
              prefixIcon: Icon(Icons.qr_code),
            ),
            onSubmitted: (val) {
              if (val.trim().isNotEmpty) {
                Navigator.of(dialogCtx).pop(val.trim());
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final val = controller.text.trim();
                if (val.isNotEmpty) {
                  Navigator.of(dialogCtx).pop(val);
                }
              },
              child: const Text('تأكيد'),
            ),
          ],
        ),
      );
    }

    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final wasExpanded = container.read(saleCameraExpandedProvider);
      if (wasExpanded) {
        container.read(saleCameraExpandedProvider.notifier).setExpanded(false);
        await Future<void>.delayed(const Duration(milliseconds: 650));
      }
    } catch (_) {}

    if (!context.mounted) return null;

    return showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Container(
            color: Colors.black,
            height: 440,
            child: Stack(
              children: [
                BarcodeScannerWidget(
                  onBarcodeScanned: (code) {
                    if (dialogCtx.mounted) {
                      Navigator.of(dialogCtx).pop(code);
                    }
                  },
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                    ),
                  ),
                ),
                if (title != null)
                  Positioned(
                    top: 18,
                    left: 20,
                    right: 64,
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  ConsumerState<BarcodeScannerWidget> createState() => _BarcodeScannerWidgetState();
}

class _BarcodeScannerWidgetState extends ConsumerState<BarcodeScannerWidget>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _controller;
  bool _ownsController = false;
  int _autoRetryCount = 0;

  String? _lastScannedBarcode;
  DateTime? _lastScannedTime;

  late final AnimationController _animController;
  late final Animation<double> _scanLineAnimation;

  @override
  void initState() {
    super.initState();
    if (defaultTargetPlatform != TargetPlatform.windows) {
      if (widget.controller != null) {
        _controller = widget.controller!;
      } else {
        _ownsController = true;
        _controller = MobileScannerController(
          autoStart: true,
          detectionSpeed: DetectionSpeed.normal,
          detectionTimeoutMs: 200,
          facing: CameraFacing.back,
          formats: const [
            BarcodeFormat.ean13,
            BarcodeFormat.ean8,
            BarcodeFormat.code128,
            BarcodeFormat.qrCode,
            BarcodeFormat.upcA,
            BarcodeFormat.upcE,
          ],
        );
      }
    }

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _scanLineAnimation = Tween<double>(begin: 0.1, end: 0.9).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    if (_ownsController && defaultTargetPlatform != TargetPlatform.windows) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (capture.barcodes.isEmpty) return;

    final raw = capture.barcodes.first.rawValue?.trim();
    if (raw == null || raw.isEmpty) return;

    final now = DateTime.now();
    if (_lastScannedBarcode == raw && _lastScannedTime != null) {
      final elapsed = now.difference(_lastScannedTime!);
      if (elapsed < widget.sameCodeDebounceDuration) {
        // Debounced duplicate scan
        return;
      }
    }

    _lastScannedBarcode = raw;
    _lastScannedTime = now;

    // Physical haptic vibration and acoustic scanner beep feedback
    try {
      ref.read(scanFeedbackProvider).playSuccess();
    } catch (_) {
      HapticFeedback.vibrate();
      SystemSound.play(SystemSoundType.click);
    }

    // Notify listener
    widget.onBarcodeScanned(raw);
  }

  Widget _buildPermissionDenied(BuildContext context) {
    return Container(
      color: Colors.black87,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              size: 56,
              color: BrandColors.error,
            ),
            const SizedBox(height: 16),
            const Text(
              'الكاميرا غير مفعلة',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'يحتاج التطبيق لإذن الكاميرا لقراءة باركود المنتجات بسرعة.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.onManualEntryPressed != null) ...[
                  OutlinedButton(
                    onPressed: widget.onManualEntryPressed,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    child: const Text('إدخال يدوي'),
                  ),
                  const SizedBox(width: 12),
                ],
                AppButton(
                  text: 'إعادة المحاولة',
                  onPressed: () => _controller.start(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, MobileScannerException error) {
    if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
      return _buildPermissionDenied(context);
    }

    if (_autoRetryCount < 2 &&
        (error.errorCode == MobileScannerErrorCode.controllerUninitialized ||
            error.errorCode == MobileScannerErrorCode.genericError)) {
      _autoRetryCount++;
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) _controller.start();
      });
      return Container(
        color: Colors.black87,
        padding: const EdgeInsets.all(24),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: BrandColors.primary),
              SizedBox(height: 16),
              Text(
                'جاري تهيئة الكاميرا والاتصال بالحساس...',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      color: Colors.black87,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off_outlined, size: 48, color: BrandColors.error),
            const SizedBox(height: 12),
            const Text(
              'تعذر تشغيل الكاميرا',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              error.errorCode == MobileScannerErrorCode.controllerUninitialized
                  ? 'الكاميرا مشغولة في شاشة أخرى أو جاري تهيئتها'
                  : 'حدث خطأ: ${error.errorCode.name}',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                _autoRetryCount = 0;
                _controller.start();
              },
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverlay(BuildContext context, BoxConstraints constraints) {
    if (widget.overlayBuilder != null) {
      return widget.overlayBuilder!(context, constraints);
    }

    final cutoutSize = constraints.maxWidth * 0.72;

    return Stack(
      children: [
        // Cutout Frame
        Center(
          child: Container(
            width: cutoutSize,
            height: cutoutSize * 0.75,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white24, width: 2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              children: [
                // Animated scan line
                AnimatedBuilder(
                  animation: _scanLineAnimation,
                  builder: (context, _) {
                    return Align(
                      alignment: Alignment(0, (_scanLineAnimation.value * 2) - 1),
                      child: Container(
                        height: 2,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: BrandColors.brandGreen,
                          boxShadow: [
                            BoxShadow(
                              color: BrandColors.brandGreen.withValues(alpha: 0.8),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                // Corner Brackets
                const Positioned(
                  top: 0,
                  left: 0,
                  child: _CornerBracket(corner: _Corner.topLeft),
                ),
                const Positioned(
                  top: 0,
                  right: 0,
                  child: _CornerBracket(corner: _Corner.topRight),
                ),
                const Positioned(
                  bottom: 0,
                  left: 0,
                  child: _CornerBracket(corner: _Corner.bottomLeft),
                ),
                const Positioned(
                  bottom: 0,
                  right: 0,
                  child: _CornerBracket(corner: _Corner.bottomRight),
                ),
              ],
            ),
          ),
        ),

        // Controls bar (Torch & Flip)
        if (widget.showControls)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Camera Flip
                IconButton.filledTonal(
                  icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black45,
                  ),
                  onPressed: () => _controller.switchCamera(),
                ),

                // Flashlight / Torch
                ValueListenableBuilder<MobileScannerState>(
                  valueListenable: _controller,
                  builder: (context, state, _) {
                    final isTorchOn = state.torchState == TorchState.on;
                    return IconButton.filledTonal(
                      icon: Icon(
                        isTorchOn ? Icons.flash_on : Icons.flash_off,
                        color: isTorchOn ? Colors.amber : Colors.white,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: isTorchOn
                            ? Colors.amber.withValues(alpha: 0.3)
                            : Colors.black45,
                      ),
                      onPressed: () => _controller.toggleTorch(),
                    );
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return Container(
        decoration: BoxDecoration(
          color: BrandColors.paper,
          borderRadius: BorderRadius.circular(BrandRadii.card),
          border: Border.all(color: BrandColors.outlineVariant),
        ),
        padding: const EdgeInsets.all(16),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.qr_code_scanner, size: 36, color: BrandColors.primary),
              SizedBox(height: 8),
              Text(
                'المسح بالباركود اليدوي (USB)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              SizedBox(height: 4),
              Text(
                'وجه القارئ نحو السلعة وسيقوم التطبيق بالتعرف عليها فوراً',
                style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(BrandRadii.card),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                errorBuilder: (context, error) => _buildError(context, error),
                placeholderBuilder: (context) => const ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: CircularProgressIndicator(color: BrandColors.brandGreen),
                  ),
                ),
              ),
              _buildOverlay(context, constraints),
            ],
          );
        },
      ),
    );
  }
}

enum _Corner { topLeft, topRight, bottomLeft, bottomRight }

class _CornerBracket extends StatelessWidget {
  const _CornerBracket({required this.corner});

  final _Corner corner;

  @override
  Widget build(BuildContext context) {
    const size = 20.0;
    const stroke = 3.5;
    const color = BrandColors.brandGreen;

    const border = BorderSide(color: color, width: stroke);

    Border boxBorder;
    BorderRadius radius;

    switch (corner) {
      case _Corner.topLeft:
        boxBorder = const Border(top: border, left: border);
        radius = const BorderRadius.only(topLeft: Radius.circular(12));
        break;
      case _Corner.topRight:
        boxBorder = const Border(top: border, right: border);
        radius = const BorderRadius.only(topRight: Radius.circular(12));
        break;
      case _Corner.bottomLeft:
        boxBorder = const Border(bottom: border, left: border);
        radius = const BorderRadius.only(bottomLeft: Radius.circular(12));
        break;
      case _Corner.bottomRight:
        boxBorder = const Border(bottom: border, right: border);
        radius = const BorderRadius.only(bottomRight: Radius.circular(12));
        break;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        border: boxBorder,
        borderRadius: radius,
      ),
    );
  }
}
