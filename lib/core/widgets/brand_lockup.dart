import 'package:flutter/material.dart';
import '../../app/theme/brand_tokens.dart';
import 'brand_mark.dart';

/// The official Yomia (يومية) lockup (mark + wordmark + optional tagline) per docs/12 §5 & §7.
class BrandLockup extends StatelessWidget {
  const BrandLockup({
    super.key,
    this.markSize = 48.0,
    this.showTagline = false,
    this.inverted = false,
    this.mono = false,
  });

  /// The width of the mark icon in the lockup.
  final double markSize;

  /// Whether to display the official brand tagline ("كل يوم تمام").
  final bool showTagline;

  /// Inverted colors for dark/green surfaces.
  final bool inverted;

  /// Monochrome for thermal receipt printing.
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final markHeight = markSize / (392.0 / 270.0);
    final wordmarkFontSize = markHeight * 0.58;
    final gap = markHeight * 0.16;

    final wordmarkColor = mono
        ? Colors.black
        : (inverted ? Colors.white : BrandColors.brandGreen);
    final taglineColor = mono
        ? Colors.black87
        : (inverted ? Colors.white70 : BrandColors.onSurfaceVariant);

    final wordmark = Text(
      isRtl ? 'يومية' : 'Yomia',
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: wordmarkFontSize,
        fontWeight: FontWeight.w800,
        color: wordmarkColor,
        height: 1.1,
      ),
    );

    final titleColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: isRtl ? CrossAxisAlignment.start : CrossAxisAlignment.start,
      children: [
        wordmark,
        if (showTagline) ...[
          const SizedBox(height: 2),
          Text(
            isRtl ? 'كل يوم تمام' : 'Every day in order',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: wordmarkFontSize * 0.44,
              fontWeight: FontWeight.w500,
              color: taglineColor,
            ),
          ),
        ],
      ],
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        BrandMark(
          size: markSize,
          inverted: inverted,
          mono: mono,
        ),
        SizedBox(width: gap),
        titleColumn,
      ],
    );
  }
}
