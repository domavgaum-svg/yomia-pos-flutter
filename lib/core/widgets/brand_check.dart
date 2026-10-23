import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/brand_tokens.dart';

/// Animated brand check mark for success moments (docs/12 §6, §8).
///
/// Animates the brand check polyline over 220ms with ease-out curve + haptic impact.
class BrandCheck extends StatefulWidget {
  const BrandCheck({
    super.key,
    this.size = 64.0,
    this.showLabel = true,
    this.label = 'تمام',
    this.color = BrandColors.brandGreen,
    this.onComplete,
  });

  final double size;
  final bool showLabel;
  final String label;
  final Color color;
  final VoidCallback? onComplete;

  @override
  State<BrandCheck> createState() => _BrandCheckState();
}

class _BrandCheckState extends State<BrandCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );

    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    unawaited(HapticFeedback.mediumImpact());
    _controller.forward().then((_) {
      if (mounted) {
        widget.onComplete?.call();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return CustomPaint(
                painter: _CheckPainter(
                  progress: _animation.value,
                  color: widget.color,
                ),
              );
            },
          ),
        ),
        if (widget.showLabel) ...[
          const SizedBox(height: 8),
          Text(
            widget.label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: widget.size * 0.35,
              fontWeight: FontWeight.w800,
              color: widget.color,
            ),
          ),
        ],
      ],
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.12;

    // Outer circle
    final circlePaint = Paint()
      ..color = color.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 2,
      circlePaint,
    );

    // Check mark polyline: 3 points mapped to 0..1 bounding box
    // (0.28, 0.52) -> (0.45, 0.68) -> (0.74, 0.34)
    final p1 = Offset(size.width * 0.28, size.height * 0.52);
    final p2 = Offset(size.width * 0.44, size.height * 0.68);
    final p3 = Offset(size.width * 0.74, size.height * 0.34);

    final path = Path();
    final firstSegLength = (p2 - p1).distance;
    final secondSegLength = (p3 - p2).distance;
    final totalLength = firstSegLength + secondSegLength;
    final currentDist = totalLength * progress;

    if (progress > 0) {
      path.moveTo(p1.dx, p1.dy);
      if (currentDist <= firstSegLength) {
        final t = currentDist / firstSegLength;
        path.lineTo(
          p1.dx + (p2.dx - p1.dx) * t,
          p1.dy + (p2.dy - p1.dy) * t,
        );
      } else {
        path.lineTo(p2.dx, p2.dy);
        final t = (currentDist - firstSegLength) / secondSegLength;
        path.lineTo(
          p2.dx + (p3.dx - p2.dx) * t,
          p2.dy + (p3.dy - p2.dy) * t,
        );
      }
    }

    final checkPaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(path, checkPaint);
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
