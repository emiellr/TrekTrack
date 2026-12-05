import 'package:material_ui/material_ui.dart';

import 'app_typography.dart';
import 'editorial_palette.dart';

/// Two-tier full-pill editorial button styles.
class AppButtonStyles {
  const AppButtonStyles._();

  static const EdgeInsets _defaultPadding = EdgeInsets.symmetric(
    horizontal: 20,
    vertical: 12,
  );

  static const Size _defaultMinSize = Size(0, 44);

  /// Structural primary full-pill CTA (`#080B13` in light, `#FFF4DF` in dark).
  static ButtonStyle primary(BuildContext context) {
    final theme = Theme.of(context);
    return primaryFor(theme.editorialPalette, theme.textTheme);
  }

  static ButtonStyle primaryFor(
    EditorialPalette palette,
    TextTheme textTheme,
  ) {
    final isDark = palette.canvas.computeLuminance() < 0.5;
    final hoverBg = isDark
        ? const Color(0xFFFDECCB)
        : const Color(0xFF1F2636);
    final disabledBg = palette.structuralCta.withValues(alpha: 0.35);
    final disabledFg = palette.onStructuralCta.withValues(alpha: 0.65);

    return ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      surfaceTintColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(_defaultPadding),
      minimumSize: const WidgetStatePropertyAll<Size>(_defaultMinSize),
      textStyle: WidgetStatePropertyAll<TextStyle?>(
        textTheme.labelLarge?.copyWith(
          fontFamily: AppTypography.fontFamily,
          fontWeight: FontWeight.w700,
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return disabledBg;
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)) {
          return hoverBg;
        }
        return palette.structuralCta;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return disabledFg;
        return palette.onStructuralCta;
      }),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: palette.spotlight, width: 2);
        }
        return BorderSide.none;
      }),
    );
  }

  /// Spotlight golden-amber full-pill CTA (`#FAB50A` fill + `#080B13` ink).
  static ButtonStyle spotlight(BuildContext context) {
    final theme = Theme.of(context);
    return spotlightFor(theme.editorialPalette, theme.textTheme);
  }

  static ButtonStyle spotlightFor(
    EditorialPalette palette,
    TextTheme textTheme,
  ) {
    final isDark = palette.canvas.computeLuminance() < 0.5;
    const hoverBg = Color(0xFFE5A300);

    return ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      surfaceTintColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(_defaultPadding),
      minimumSize: const WidgetStatePropertyAll<Size>(_defaultMinSize),
      textStyle: WidgetStatePropertyAll<TextStyle?>(
        textTheme.labelLarge?.copyWith(
          fontFamily: AppTypography.fontFamily,
          fontWeight: FontWeight.w700,
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return palette.spotlight.withValues(alpha: 0.4);
        }
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)) {
          return hoverBg;
        }
        return palette.spotlight;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return palette.onSpotlight.withValues(alpha: 0.55);
        }
        return palette.onSpotlight;
      }),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(
            color: isDark ? palette.structuralCta : palette.ink,
            width: 2,
          );
        }
        return BorderSide.none;
      }),
    );
  }

  /// Secondary `2px` outlined full-pill CTA that inverts fill and foreground on hover.
  static ButtonStyle outlined(BuildContext context) {
    final theme = Theme.of(context);
    return outlinedFor(theme.editorialPalette, theme.textTheme);
  }

  static ButtonStyle outlinedFor(
    EditorialPalette palette,
    TextTheme textTheme,
  ) {
    return ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      surfaceTintColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(_defaultPadding),
      minimumSize: const WidgetStatePropertyAll<Size>(_defaultMinSize),
      textStyle: WidgetStatePropertyAll<TextStyle?>(
        textTheme.labelLarge?.copyWith(
          fontFamily: AppTypography.fontFamily,
          fontWeight: FontWeight.w700,
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return Colors.transparent;
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)) {
          return palette.structuralCta;
        }
        return Colors.transparent;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return palette.structuralCta.withValues(alpha: 0.4);
        }
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)) {
          return palette.onStructuralCta;
        }
        return palette.structuralCta;
      }),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return BorderSide(
            color: palette.structuralCta.withValues(alpha: 0.35),
            width: 2,
          );
        }
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: palette.focusRing, width: 2);
        }
        return BorderSide(color: palette.structuralCta, width: 2);
      }),
    );
  }

  /// Clean editorial text button with subtle pill hover background and focus ring.
  static ButtonStyle text(BuildContext context) {
    final theme = Theme.of(context);
    return textFor(theme.editorialPalette, theme.textTheme);
  }

  static ButtonStyle textFor(
    EditorialPalette palette,
    TextTheme textTheme,
  ) {
    return ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      surfaceTintColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 40)),
      textStyle: WidgetStatePropertyAll<TextStyle?>(
        textTheme.labelLarge?.copyWith(
          fontFamily: AppTypography.fontFamily,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return Colors.transparent;
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)) {
          return palette.ink.withValues(alpha: 0.08);
        }
        return Colors.transparent;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return palette.inkMuted.withValues(alpha: 0.45);
        }
        return palette.ink;
      }),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: palette.focusRing, width: 2);
        }
        return BorderSide.none;
      }),
    );
  }
}
