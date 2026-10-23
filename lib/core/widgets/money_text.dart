import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

class MoneyText extends StatelessWidget {
  const MoneyText({
    required this.piasters,
    super.key,
    this.style,
    this.fontSize = 20,
    this.fontWeight = FontWeight.bold,
    this.color,
    this.showCurrency = true,
  });

  final int piasters;
  final TextStyle? style;
  final double fontSize;
  final FontWeight fontWeight;
  final Color? color;
  final bool showCurrency;

  @override
  Widget build(BuildContext context) {
    final isNegative = piasters < 0;
    final absPiasters = piasters.abs();
    final pounds = absPiasters ~/ 100;
    final remainingPiasters = absPiasters % 100;

    // Format with thousands separator
    final poundStr = _formatThousands(pounds);
    final piasterStr = remainingPiasters.toString().padLeft(2, '0');
    final formattedNumber = '${isNegative ? '-' : ''}$poundStr.$piasterStr';

    final textStyle = style ??
        TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color ?? AppColors.onSurface,
        );

    final currencyStyle = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: fontSize * 0.75,
      fontWeight: FontWeight.normal,
      color: color ?? AppColors.onSurface.withValues(alpha: 0.8),
    );

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: formattedNumber, style: textStyle),
          if (showCurrency) ...[
            const TextSpan(text: ' '),
            TextSpan(text: 'ج.م', style: currencyStyle),
          ],
        ],
      ),
      textDirection: TextDirection.rtl,
    );
  }

  static String _formatThousands(int number) {
    final str = number.toString();
    final buffer = StringBuffer();
    final len = str.length;
    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(str[i]);
    }
    return buffer.toString();
  }
}
