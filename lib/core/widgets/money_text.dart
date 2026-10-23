import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import '../money/money.dart';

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

  factory MoneyText.fromMoney(
    Money money, {
    Key? key,
    TextStyle? style,
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.bold,
    Color? color,
    bool showCurrency = true,
  }) {
    return MoneyText(
      key: key,
      piasters: money.piasters,
      style: style,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      showCurrency: showCurrency,
    );
  }

  final int piasters;
  final TextStyle? style;
  final double fontSize;
  final FontWeight fontWeight;
  final Color? color;
  final bool showCurrency;

  @override
  Widget build(BuildContext context) {
    final money = Money(piasters);
    final formattedNumber = money.formatPounds();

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
}
