import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// Flat editorial [Card] that renders a crisp `2px` [EditorialPalette.focusRing]
/// border whenever it receives keyboard focus.
///
/// By default, focus is tracked automatically via a non-focusable ancestor
/// [Focus] listener around [child]. Pass [isFocused] to control focus state
/// explicitly (for example, when only a card header [InkWell] should trigger
/// the focus ring).
class EditorialInteractiveCard extends StatefulWidget {
  const EditorialInteractiveCard({
    super.key,
    this.cardKey,
    this.color,
    this.borderSide,
    this.borderRadius = AppTheme.cardRadius,
    this.clipBehavior = Clip.antiAlias,
    this.isFocused,
    required this.child,
  });

  final Key? cardKey;
  final Color? color;
  final BorderSide? borderSide;
  final double borderRadius;
  final Clip clipBehavior;
  final bool? isFocused;
  final Widget child;

  @override
  State<EditorialInteractiveCard> createState() =>
      _EditorialInteractiveCardState();
}

class _EditorialInteractiveCardState extends State<EditorialInteractiveCard> {
  bool _hasDescendantFocus = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.editorialPalette;
    final focused = widget.isFocused ?? _hasDescendantFocus;
    final restingSide =
        widget.borderSide ?? BorderSide(color: palette.border, width: 1);
    final effectiveSide = focused
        ? BorderSide(
            color: palette.focusRing,
            width: restingSide.color == palette.focusRing &&
                    restingSide.width >= 2
                ? 3
                : 2,
          )
        : restingSide;

    final card = Card(
      key: widget.cardKey,
      elevation: 0,
      color: widget.color ?? palette.surface,
      clipBehavior: widget.clipBehavior,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        side: effectiveSide,
      ),
      child: widget.child,
    );

    if (widget.isFocused != null) {
      return card;
    }

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (hasFocus) {
        if (_hasDescendantFocus != hasFocus) {
          setState(() {
            _hasDescendantFocus = hasFocus;
          });
        }
      },
      child: card,
    );
  }
}
