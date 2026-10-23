import 'package:flutter/material.dart';

/// Design tokens for Yomia (يومية) visual identity (docs/12_BRAND_IDENTITY.md).
abstract final class BrandColors {
  /// Primary brand green ("أخضر النخيل"). Contrast 6.4:1 on white.
  static const Color brandGreen = Color(0xFF0B6B5C);

  /// Brand amber ("شمس"). Used for the sun, highlights, badges. Never for small text on light backgrounds.
  static const Color brandAmber = Color(0xFFF5A623);

  /// Ink — primary text color.
  static const Color ink = Color(0xFF14201D);

  /// Paper — warm ledger paper background.
  static const Color paper = Color(0xFFF7F5EF);

  /// Card / Surface white.
  static const Color card = Color(0xFFFFFFFF);

  // Light Theme M3 Roles
  static const Color primary = brandGreen;
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFBFEBDF);
  static const Color onPrimaryContainer = Color(0xFF00201A);

  static const Color secondary = brandAmber;
  static const Color onSecondary = Color(0xFF3A2400);
  static const Color secondaryContainer = Color(0xFFFFE2A8);
  static const Color onSecondaryContainer = Color(0xFF2B1B00);

  static const Color surface = Color(0xFFFFFFFF);
  static const Color onSurface = ink;
  static const Color onSurfaceVariant = Color(0xFF4A5B56);

  static const Color outline = Color(0xFF8A9A95);
  static const Color outlineVariant = Color(0xFFD5DDD9);

  static const Color error = Color(0xFFC73A3A);
  static const Color onError = Color(0xFFFFFFFF);

  // Semantics
  static const Color success = Color(0xFF1B7F3B);
  static const Color onSuccess = Color(0xFFFFFFFF);
  static const Color successContainer = Color(0xFFD6F2DD);
  static const Color onSuccessContainer = Color(0xFF00210B);

  static const Color warning = Color(0xFF8A5A00);
  static const Color onWarning = Color(0xFFFFFFFF);
  static const Color warningContainer = Color(0xFFFFF1CF);
  static const Color onWarningContainer = Color(0xFF2C1A00);

  static const Color info = Color(0xFF1F5FA8);
  static const Color onInfo = Color(0xFFFFFFFF);
  static const Color infoContainer = Color(0xFFD7E3F8);
  static const Color onInfoContainer = Color(0xFF001B3E);
}

abstract final class BrandRadii {
  static const double card = 16.0;
  static const double input = 14.0;
  static const double button = 16.0;
  static const double bottomSheet = 28.0;
  static const double pill = 999.0;
}

abstract final class BrandSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
}

/// ThemeExtension for semantic domain colors (success, warning, info) per docs/12 §9.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
    required this.onInfoContainer,
  });

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  final Color info;
  final Color onInfo;
  final Color infoContainer;
  final Color onInfoContainer;

  static const light = AppSemanticColors(
    success: BrandColors.success,
    onSuccess: BrandColors.onSuccess,
    successContainer: BrandColors.successContainer,
    onSuccessContainer: BrandColors.onSuccessContainer,
    warning: BrandColors.warning,
    onWarning: BrandColors.onWarning,
    warningContainer: BrandColors.warningContainer,
    onWarningContainer: BrandColors.onWarningContainer,
    info: BrandColors.info,
    onInfo: BrandColors.onInfo,
    infoContainer: BrandColors.infoContainer,
    onInfoContainer: BrandColors.onInfoContainer,
  );

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
    Color? onInfoContainer,
  }) {
    return AppSemanticColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer: Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      info: Color.lerp(info, other.info, t)!,
      onInfo: Color.lerp(onInfo, other.onInfo, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t)!,
    );
  }
}
