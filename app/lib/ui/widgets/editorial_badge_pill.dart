import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// Flat full-pill editorial badge for status labels, roles, and count chips.
class EditorialBadgePill extends StatelessWidget {
  const EditorialBadgePill({
    super.key,
    this.containerKey,
    this.textKey,
    required this.label,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    this.textStyle,
  });

  EditorialBadgePill.tone(
    EditorialTone tone, {
    super.key,
    this.containerKey,
    this.textKey,
    required this.label,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    this.textStyle,
  })  : backgroundColor = tone.surface,
        borderColor = tone.mid,
        foregroundColor = tone.ink;

  final Key? containerKey;
  final Key? textKey;
  final String label;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final EdgeInsetsGeometry padding;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: containerKey,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Text(
        label,
        key: textKey,
        style: textStyle ??
            theme.textTheme.labelSmall?.copyWith(
              color: foregroundColor,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
