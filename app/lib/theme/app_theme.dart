import 'package:material_ui/material_ui.dart';

import 'app_button_styles.dart';
import 'app_typography.dart';
import 'editorial_palette.dart';

export 'app_button_styles.dart';
export 'app_typography.dart';
export 'editorial_palette.dart';

class AppTheme {
  const AppTheme._();

  static const double cardRadius = 14;
  static const double inputRadius = 12;
  static const double dialogRadius = 16;

  static ThemeData get light => _buildTheme(
        brightness: Brightness.light,
        palette: EditorialPalette.light,
        colorScheme: _lightColorScheme,
      );

  static ThemeData get dark => _buildTheme(
        brightness: Brightness.dark,
        palette: EditorialPalette.dark,
        colorScheme: _darkColorScheme,
      );

  static const ColorScheme _lightColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF080B13),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFFDECCB),
    onPrimaryContainer: Color(0xFF080B13),
    secondary: Color(0xFF05AC9E),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE7F5FE),
    onSecondaryContainer: Color(0xFF080B13),
    tertiary: Color(0xFFFAB50A),
    onTertiary: Color(0xFF080B13),
    tertiaryContainer: Color(0xFFFFF4DF),
    onTertiaryContainer: Color(0xFFAC5106),
    error: Color(0xFFE32844),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFBEEF4),
    onErrorContainer: Color(0xFFE32844),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF080B13),
    onSurfaceVariant: Color(0xFF333F52),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF8FAFC),
    surfaceContainer: Color(0xFFFFF4DF),
    surfaceContainerHigh: Color(0xFFFDECCB),
    surfaceContainerHighest: Color(0xFFF2F4F8),
    outline: Color(0xFFD9DEE8),
    outlineVariant: Color(0xFFE5E9F0),
    shadow: Colors.transparent,
    surfaceTint: Colors.transparent,
    scrim: Color(0x80080B13),
    inverseSurface: Color(0xFF080B13),
    onInverseSurface: Color(0xFFFFFFFF),
    inversePrimary: Color(0xFFFAB50A),
  );

  static const ColorScheme _darkColorScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFFFF4DF),
    onPrimary: Color(0xFF080B13),
    primaryContainer: Color(0xFF191F30),
    onPrimaryContainer: Color(0xFFF7F4EC),
    secondary: Color(0xFF5EEAD4),
    onSecondary: Color(0xFF080B13),
    secondaryContainer: Color(0xFF232A3E),
    onSecondaryContainer: Color(0xFFF7F4EC),
    tertiary: Color(0xFFFAB50A),
    onTertiary: Color(0xFF080B13),
    tertiaryContainer: Color(0xFF2A200D),
    onTertiaryContainer: Color(0xFFFCD34D),
    error: Color(0xFFFDA4AF),
    onError: Color(0xFF080B13),
    errorContainer: Color(0xFF2D141C),
    onErrorContainer: Color(0xFFFDA4AF),
    surface: Color(0xFF080B13),
    onSurface: Color(0xFFF7F4EC),
    onSurfaceVariant: Color(0xFFB4BCCB),
    surfaceContainerLowest: Color(0xFF080B13),
    surfaceContainerLow: Color(0xFF111624),
    surfaceContainer: Color(0xFF191F30),
    surfaceContainerHigh: Color(0xFF232A3E),
    surfaceContainerHighest: Color(0xFF2B3347),
    outline: Color(0xFF2B3347),
    outlineVariant: Color(0xFF232A3E),
    shadow: Colors.transparent,
    surfaceTint: Colors.transparent,
    scrim: Color(0xB3000000),
    inverseSurface: Color(0xFFFFF4DF),
    onInverseSurface: Color(0xFF080B13),
    inversePrimary: Color(0xFF080B13),
  );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required EditorialPalette palette,
    required ColorScheme colorScheme,
  }) {
    final textTheme = AppTypography.textTheme(palette);
    final inputBorderRadius = BorderRadius.circular(inputRadius);

    OutlineInputBorder inputBorder(Color color, double width) {
      return OutlineInputBorder(
        borderRadius: inputBorderRadius,
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppTypography.fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      textTheme: textTheme,
      shadowColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: palette.ink.withValues(alpha: 0.05),
      focusColor: palette.focusRing.withValues(alpha: 0.16),
      dividerColor: palette.border,
      extensions: <ThemeExtension<dynamic>>[palette],
      filledButtonTheme: FilledButtonThemeData(
        style: AppButtonStyles.primaryFor(palette, textTheme),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: AppButtonStyles.primaryFor(palette, textTheme),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: AppButtonStyles.outlinedFor(palette, textTheme),
      ),
      textButtonTheme: TextButtonThemeData(
        style: AppButtonStyles.textFor(palette, textTheme),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        backgroundColor: palette.canvas,
        foregroundColor: palette.ink,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: palette.ink),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        color: palette.surface,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(dialogRadius),
          side: BorderSide(color: palette.border, width: 1),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 0,
        modalElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(dialogRadius),
          ),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        backgroundColor: palette.surface,
        indicatorColor: palette.warmCream,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            color: selected ? palette.ink : palette.inkMuted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? palette.ink : palette.inkMuted,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        elevation: 0,
        backgroundColor: palette.surface,
        indicatorColor: palette.warmCream,
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: IconThemeData(color: palette.ink),
        unselectedIconTheme: IconThemeData(color: palette.inkMuted),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: palette.ink,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: palette.inkMuted,
          fontWeight: FontWeight.w500,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        disabledElevation: 0,
        backgroundColor: palette.spotlight,
        foregroundColor: palette.onSpotlight,
        shape: const StadiumBorder(),
        extendedTextStyle: textTheme.labelLarge?.copyWith(
          color: palette.onSpotlight,
          fontWeight: FontWeight.w700,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(color: palette.inkMuted),
        floatingLabelStyle: textTheme.labelMedium?.copyWith(
          color: palette.ink,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: palette.inkMuted.withValues(alpha: 0.7),
        ),
        helperStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall?.copyWith(
          color: palette.negative.ink,
          fontWeight: FontWeight.w500,
        ),
        border: inputBorder(palette.border, 1),
        enabledBorder: inputBorder(palette.border, 1),
        disabledBorder: inputBorder(palette.border.withValues(alpha: 0.6), 1),
        focusedBorder: inputBorder(palette.focusRing, 2),
        errorBorder: inputBorder(palette.negative.ink, 1),
        focusedErrorBorder: inputBorder(palette.negative.ink, 2),
      ),
      chipTheme: ChipThemeData(
        elevation: 0,
        pressElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        backgroundColor: palette.surface,
        selectedColor: palette.warmCream,
        disabledColor: palette.surfaceSubtle,
        checkmarkColor: palette.ink,
        shape: const StadiumBorder(),
        side: BorderSide(color: palette.border, width: 1),
        labelStyle: textTheme.labelMedium?.copyWith(color: palette.ink),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: palette.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
        ),
        side: BorderSide(color: palette.inkMuted, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.structuralCta;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(palette.onStructuralCta),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.structuralCta,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: palette.onStructuralCta,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(inputRadius),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(palette.ink),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return palette.ink.withValues(alpha: 0.08);
            }
            if (states.contains(WidgetState.focused)) {
              return palette.focusRing.withValues(alpha: 0.16);
            }
            return Colors.transparent;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: palette.focusRing, width: 2);
            }
            return BorderSide.none;
          }),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
        ),
      ),
    );
  }
}
