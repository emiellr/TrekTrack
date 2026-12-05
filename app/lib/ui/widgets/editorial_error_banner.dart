import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// Flat editorial negative-tone error banner.
class EditorialErrorBanner extends StatelessWidget {
  const EditorialErrorBanner({
    super.key,
    this.textKey,
    required this.message,
    this.padding = const EdgeInsets.all(12),
    this.borderRadius = AppTheme.inputRadius,
    this.textAlign,
    this.textStyle,
  });

  final Key? textKey;
  final String message;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final TextAlign? textAlign;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.negative.surface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: palette.negative.mid, width: 1),
      ),
      child: Text(
        message,
        key: textKey,
        textAlign: textAlign,
        style: textStyle ??
            theme.textTheme.bodyMedium?.copyWith(
              color: palette.negative.ink,
              fontWeight: FontWeight.w500,
            ),
      ),
    );
  }
}
