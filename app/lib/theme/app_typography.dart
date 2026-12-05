import 'package:material_ui/material_ui.dart';

import 'editorial_palette.dart';

/// Shared typography configuration built on locally bundled Plus Jakarta Sans.
class AppTypography {
  const AppTypography._();

  static const String fontFamily = 'Plus Jakarta Sans';

  static const List<FontFeature> tabularFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// Returns [base] enhanced with [FontFeature.tabularFigures] and the app font family.
  static TextStyle tabularCurrency(TextStyle? base) {
    return (base ?? const TextStyle()).copyWith(
      fontFamily: fontFamily,
      fontFeatures: tabularFeatures,
    );
  }

  /// Builds the global editorial [TextTheme] with tight-tracked bold headings,
  /// comfortable body line-height, and tabular figures enabled for crisp euro alignment.
  static TextTheme textTheme(EditorialPalette palette) {
    final primary = palette.ink;
    final muted = palette.inkMuted;

    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 40,
        height: 1.12,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.9,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      displayMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 34,
        height: 1.15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      displaySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        height: 1.18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      headlineLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 26,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        height: 1.22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 19,
        height: 1.28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        height: 1.35,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        height: 1.35,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w400,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        height: 1.48,
        fontWeight: FontWeight.w400,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: muted,
        fontFeatures: tabularFeatures,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        height: 1.3,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.0,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        height: 1.3,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: primary,
        fontFeatures: tabularFeatures,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 11,
        height: 1.3,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.15,
        color: muted,
        fontFeatures: tabularFeatures,
      ),
    );
  }
}

extension EditorialTextStyleX on TextStyle {
  /// Returns a copy of this style with tabular numerals enabled.
  TextStyle get tabularFigures => AppTypography.tabularCurrency(this);
}
