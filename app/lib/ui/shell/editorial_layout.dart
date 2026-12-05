import 'package:material_ui/material_ui.dart';

/// Shared responsive layout constants and helpers for the editorial shell.
class EditorialLayout {
  const EditorialLayout._();

  /// Width at or above which the desktop horizontal editorial shell is active.
  static const double desktopBreakpoint = 840;

  /// Maximum width of the centered desktop editorial content column.
  static const double maxContentWidth = 920;

  /// Returns `true` when the current viewport is at or above [desktopBreakpoint].
  static bool isDesktop(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= desktopBreakpoint;
  }
}

/// Constrains [child] to a centered editorial reading column (default `920px`).
class EditorialContentColumn extends StatelessWidget {
  const EditorialContentColumn({
    super.key,
    required this.child,
    this.maxWidth = EditorialLayout.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
