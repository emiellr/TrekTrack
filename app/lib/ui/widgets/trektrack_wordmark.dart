import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// Bold lowercase editorial typographic wordmark (`trektrack`).
///
/// Renders in locally bundled Plus Jakarta Sans and adapts automatically to the
/// active light or dark [EditorialPalette]. When [onTap] is provided, wraps the
/// wordmark in a flat, keyboard-focusable button.
class TrekTrackWordmark extends StatelessWidget {
  const TrekTrackWordmark({
    super.key,
    this.fontSize = 22,
    this.color,
    this.onTap,
    this.semanticLabel = 'trektrack, ga naar dashboard',
  });

  final double fontSize;
  final Color? color;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.editorialPalette;
    final textColor = color ?? palette.ink;

    final wordmark = Text(
      'trektrack',
      style: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -(fontSize * 0.045),
        height: 1.0,
        color: textColor,
      ),
    );

    if (onTap == null) {
      return wordmark;
    }

    return Semantics(
      button: true,
      label: semanticLabel,
      child: TextButton(
        onPressed: onTap,
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll<double>(0),
          shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
          surfaceTintColor:
              const WidgetStatePropertyAll<Color>(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          ),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 36)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return palette.ink.withValues(alpha: 0.06);
            }
            return Colors.transparent;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: palette.focusRing, width: 2);
            }
            return BorderSide.none;
          }),
        ),
        child: wordmark,
      ),
    );
  }
}
