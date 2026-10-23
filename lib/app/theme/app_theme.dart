import 'package:flutter/material.dart';
import 'brand_tokens.dart';

export 'brand_tokens.dart';

/// Legacy AppColors alias class for backwards compatibility across existing widgets.
/// Maps directly to the official BrandColors tokens in docs/12.
abstract final class AppColors {
  static const Color primary = BrandColors.primary;
  static const Color onPrimary = BrandColors.onPrimary;
  static const Color primaryContainer = BrandColors.primaryContainer;
  static const Color onPrimaryContainer = BrandColors.onPrimaryContainer;

  static const Color secondary = BrandColors.secondary;
  static const Color onSecondary = BrandColors.onSecondary;

  static const Color success = BrandColors.success;
  static const Color warning = BrandColors.warning;
  static const Color danger = BrandColors.error;

  static const Color background = BrandColors.paper;
  static const Color surface = BrandColors.surface;
  static const Color onSurface = BrandColors.onSurface;
  static const Color border = BrandColors.outlineVariant;

  static const Color textPrimary = BrandColors.ink;
  static const Color textSecondary = BrandColors.onSurfaceVariant;
}

class AppTheme {
  AppTheme._();

  /// Primary Arabic font family per docs/12 §4 (bundled OFL).
  static const String fontFamily = 'Cairo';

  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: BrandColors.primary,
      onPrimary: BrandColors.onPrimary,
      primaryContainer: BrandColors.primaryContainer,
      onPrimaryContainer: BrandColors.onPrimaryContainer,
      secondary: BrandColors.secondary,
      onSecondary: BrandColors.onSecondary,
      secondaryContainer: BrandColors.secondaryContainer,
      onSecondaryContainer: BrandColors.onSecondaryContainer,
      error: BrandColors.error,
      onError: BrandColors.onError,
      surface: BrandColors.surface,
      onSurface: BrandColors.onSurface,
      onSurfaceVariant: BrandColors.onSurfaceVariant,
      outline: BrandColors.outline,
      outlineVariant: BrandColors.outlineVariant,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: BrandColors.paper,
      extensions: const [AppSemanticColors.light],
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: BrandColors.ink,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: BrandColors.ink,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: BrandColors.ink,
        ),
        headlineMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: BrandColors.ink,
        ),
        titleLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: BrandColors.ink,
        ),
        titleMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: BrandColors.ink,
        ),
        bodyLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          height: 1.5,
          fontWeight: FontWeight.w400,
          color: BrandColors.ink,
        ),
        bodyMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: BrandColors.ink,
        ),
        labelLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      cardTheme: CardThemeData(
        color: BrandColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandRadii.card),
          side: const BorderSide(color: BrandColors.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrandRadii.input),
          borderSide: const BorderSide(color: BrandColors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrandRadii.input),
          borderSide: const BorderSide(color: BrandColors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrandRadii.input),
          borderSide: const BorderSide(color: BrandColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(BrandRadii.input),
          borderSide: const BorderSide(color: BrandColors.error),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: BrandColors.primary,
          foregroundColor: BrandColors.onPrimary,
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.button),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: BrandColors.primary,
          minimumSize: const Size.fromHeight(56),
          side: const BorderSide(color: BrandColors.primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandRadii.button),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: Colors.white,
        elevation: 3,
        indicatorColor: BrandColors.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontFamily: fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: BrandColors.onPrimaryContainer,
            );
          }
          return const TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            color: BrandColors.onSurfaceVariant,
          );
        }),
      ),
    );
  }
}
