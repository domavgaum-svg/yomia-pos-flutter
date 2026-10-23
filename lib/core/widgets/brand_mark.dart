import 'package:flutter/material.dart';
import '../../app/theme/brand_tokens.dart';

/// The official Yomia (يومية) brand mark painter and widget (docs/12_BRAND_IDENTITY.md §5).
///
/// Draws:
/// - A rising half sun with 5 rays in brand amber
/// - Two ledger lines in brand green (or white when inverted)
/// - A check mark over the sun in brand green
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 48.0,
    this.inverted = false,
    this.mono = false,
    this.color,
  });

  /// Size (width) of the mark. Height will be size * (270 / 392).
  final double size;

  /// Inverted for dark or brandGreen surfaces (ledger lines drawn in white).
  final bool inverted;

  /// Monochrome mode for thermal receipts / stamps (pure black).
  final bool mono;

  /// Optional override for the primary line color.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    const aspectRatio = 392.0 / 270.0;
    final width = size;
    final height = size / aspectRatio;

    return Semantics(
      label: 'شعار يومية',
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          size: Size(width, height),
          painter: _BrandMarkPainter(
            inverted: inverted,
            mono: mono,
            customColor: color,
          ),
        ),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter({
    required this.inverted,
    required this.mono,
    this.customColor,
  });

  final bool inverted;
  final bool mono;
  final Color? customColor;

  static const double vbX = 60.0;
  static const double vbY = 118.0;
  static const double vbW = 392.0;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / vbW;

    canvas.save();
    canvas.scale(scale);
    canvas.translate(-vbX, -vbY);

    final amberColor = mono ? Colors.black : BrandColors.brandAmber;
    final lineColor = mono
        ? Colors.black
        : (customColor ?? (inverted ? Colors.white : BrandColors.brandGreen));
    final checkColor = mono ? Colors.white : BrandColors.brandGreen;

    // 1. Half Sun (centre 256, 313, radius 120, upper half only)
    final sunPaint = Paint()
      ..color = amberColor
      ..style = PaintingStyle.fill;

    final sunPath = Path()
      ..moveTo(136, 313)
      ..arcToPoint(
        const Offset(376, 313),
        radius: const Radius.circular(120),
        largeArc: false,
        clockwise: true,
      )
      ..close();
    canvas.drawPath(sunPath, sunPaint);

    // 2. 5 Rays (stroke 20, round cap)
    final rayPaint = Paint()
      ..color = amberColor
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Ray 1: 30°
    canvas.drawLine(const Offset(382.4, 240.0), const Offset(408.4, 225.0), rayPaint);
    // Ray 2: 60°
    canvas.drawLine(const Offset(329.0, 186.6), const Offset(344.0, 160.6), rayPaint);
    // Ray 3: 90°
    canvas.drawLine(const Offset(256.0, 167.0), const Offset(256.0, 137.0), rayPaint);
    // Ray 4: 120°
    canvas.drawLine(const Offset(183.0, 186.6), const Offset(168.0, 160.6), rayPaint);
    // Ray 5: 150°
    canvas.drawLine(const Offset(129.6, 240.0), const Offset(103.6, 225.0), rayPaint);

    // 3. Ledger line 1: (84, 313) -> (428, 313), stroke 30
    final line1Paint = Paint()
      ..color = lineColor
      ..strokeWidth = 30
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(84, 313), const Offset(428, 313), line1Paint);

    // 4. Ledger line 2: (160, 373) -> (352, 373), stroke 22, 55% opacity
    final line2Paint = Paint()
      ..color = lineColor.withValues(alpha: 0.55)
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(160, 373), const Offset(352, 373), line2Paint);

    // 5. Check mark: (220, 256) -> (240, 278) -> (290, 228), stroke 24
    final checkPaint = Paint()
      ..color = checkColor
      ..strokeWidth = 24
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final checkPath = Path()
      ..moveTo(220, 256)
      ..lineTo(240, 278)
      ..lineTo(290, 228);
    canvas.drawPath(checkPath, checkPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter oldDelegate) {
    return oldDelegate.inverted != inverted ||
        oldDelegate.mono != mono ||
        oldDelegate.customColor != customColor;
  }
}
