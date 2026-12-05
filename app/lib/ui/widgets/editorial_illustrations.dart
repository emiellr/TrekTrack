import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// Available original black-and-white editorial vector illustrations.
enum EditorialIllustrationKind {
  /// Hero lunch-run basket, baguette, apple, and grocery receipt illustration
  /// designed to straddle a horizontal color-band boundary (e.g. Login screen).
  loginHero,

  /// Compact spot illustration for an empty Members list on the Dashboard.
  emptyMembers,

  /// Compact spot illustration for an empty Receipts list on History.
  emptyReceipts,

  /// Compact spot illustration for an empty Fruit Reimbursements month.
  emptyFruit,
}

/// Renders an original black-and-white hand-drawn editorial vector illustration
/// whose ink and paper fills adapt automatically to the active light/dark theme.
class EditorialIllustration extends StatelessWidget {
  const EditorialIllustration({
    super.key,
    required this.kind,
    required this.width,
    required this.height,
    this.inkColor,
    this.paperColor,
    this.semanticLabel,
  });

  const EditorialIllustration.loginHero({
    super.key,
    this.width = 260,
    this.height = 160,
    this.inkColor,
    this.paperColor,
    this.semanticLabel,
  }) : kind = EditorialIllustrationKind.loginHero;

  const EditorialIllustration.emptyMembers({
    super.key,
    double size = 120,
    this.inkColor,
    this.paperColor,
    this.semanticLabel,
  })  : kind = EditorialIllustrationKind.emptyMembers,
        width = size,
        height = size;

  const EditorialIllustration.emptyReceipts({
    super.key,
    double size = 120,
    this.inkColor,
    this.paperColor,
    this.semanticLabel,
  })  : kind = EditorialIllustrationKind.emptyReceipts,
        width = size,
        height = size;

  const EditorialIllustration.emptyFruit({
    super.key,
    double size = 120,
    this.inkColor,
    this.paperColor,
    this.semanticLabel,
  })  : kind = EditorialIllustrationKind.emptyFruit,
        width = size,
        height = size;

  final EditorialIllustrationKind kind;
  final double width;
  final double height;

  /// Optional ink override; defaults to [EditorialPalette.ink].
  final Color? inkColor;

  /// Optional interior knockout fill override; defaults to [EditorialPalette.canvas].
  final Color? paperColor;

  /// Optional accessibility label; omitted by default so decorative artwork
  /// stays quiet for screen readers.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.editorialPalette;
    final resolvedInk = inkColor ?? palette.ink;
    final resolvedPaper = paperColor ?? palette.canvas;

    final paint = RepaintBoundary(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: EditorialIllustrationPainter(
            kind: kind,
            inkColor: resolvedInk,
            paperColor: resolvedPaper,
          ),
        ),
      ),
    );

    if (semanticLabel != null) {
      return Semantics(
        image: true,
        label: semanticLabel,
        child: paint,
      );
    }

    return ExcludeSemantics(child: paint);
  }
}

/// Reusable centered empty-state block pairing an [EditorialIllustration] with
/// clear editorial typography and an optional action button.
class EditorialEmptyState extends StatelessWidget {
  const EditorialEmptyState({
    super.key,
    required this.illustration,
    required this.title,
    this.subtitle,
    this.action,
    this.illustrationSize = 120,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
  });

  final EditorialIllustrationKind illustration;
  final String title;
  final String? subtitle;
  final Widget? action;
  final double illustrationSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    return Center(
      child: Padding(
        padding: padding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EditorialIllustration(
                kind: illustration,
                width: illustrationSize,
                height: illustrationSize,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: palette.ink,
                ),
                textAlign: TextAlign.center,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.inkMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              if (action != null) ...[
                const SizedBox(height: 20),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Vector painter for [EditorialIllustration]. Exposed publicly so callers and
/// tests can inspect the resolved theme-adaptive ink and paper colors.
class EditorialIllustrationPainter extends CustomPainter {
  const EditorialIllustrationPainter({
    required this.kind,
    required this.inkColor,
    required this.paperColor,
  });

  final EditorialIllustrationKind kind;
  final Color inkColor;
  final Color paperColor;

  @override
  void paint(Canvas canvas, Size size) {
    final designSize = switch (kind) {
      EditorialIllustrationKind.loginHero => const Size(260, 160),
      EditorialIllustrationKind.emptyMembers ||
      EditorialIllustrationKind.emptyReceipts ||
      EditorialIllustrationKind.emptyFruit =>
        const Size(120, 120),
    };

    final scale = math.min(
      size.width / designSize.width,
      size.height / designSize.height,
    );
    final dx = (size.width - designSize.width * scale) / 2;
    final dy = (size.height - designSize.height * scale) / 2;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);

    switch (kind) {
      case EditorialIllustrationKind.loginHero:
        _paintLoginHero(canvas);
      case EditorialIllustrationKind.emptyMembers:
        _paintEmptyMembers(canvas);
      case EditorialIllustrationKind.emptyReceipts:
        _paintEmptyReceipts(canvas);
      case EditorialIllustrationKind.emptyFruit:
        _paintEmptyFruit(canvas);
    }

    canvas.restore();
  }

  Paint _stroke(double width) => Paint()
    ..color = inkColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _fillInk() => Paint()
    ..color = inkColor
    ..style = PaintingStyle.fill;

  Paint _fillPaper() => Paint()
    ..color = paperColor
    ..style = PaintingStyle.fill;

  Paint _strokePaper(double width) => Paint()
    ..color = paperColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _paintSparkle(Canvas canvas, Offset center, double radius) {
    final p = _stroke(1.8);
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      p,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      p,
    );
  }

  void _paintLoginHero(Canvas canvas) {
    final strokeMain = _stroke(2.6);
    final strokeFine = _stroke(1.9);
    final fillInk = _fillInk();
    final fillPaper = _fillPaper();

    // 1. Playful editorial sparkles, dots & aroma wisps in the upper band
    _paintSparkle(canvas, const Offset(36, 40), 5.5);
    _paintSparkle(canvas, const Offset(224, 42), 5.0);
    canvas.drawCircle(const Offset(54, 24), 2.1, fillInk);
    canvas.drawCircle(const Offset(208, 25), 2.0, fillInk);
    canvas.drawCircle(const Offset(234, 68), 1.8, fillInk);

    // Subtle aroma wisps above the baguette
    final wisp1 = Path()
      ..moveTo(76, 30)
      ..quadraticBezierTo(72, 22, 78, 15);
    final wisp2 = Path()
      ..moveTo(88, 26)
      ..quadraticBezierTo(84, 18, 90, 11);
    canvas.drawPath(wisp1, strokeFine);
    canvas.drawPath(wisp2, strokeFine);

    // 2. Crusty French baguette leaning up-left out of the basket
    canvas.save();
    canvas.translate(82, 64);
    canvas.rotate(-0.68);
    final baguetteRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-46, -13, 92, 26),
      const Radius.circular(13),
    );
    canvas.drawRRect(baguetteRect, fillPaper);
    canvas.drawRRect(baguetteRect, strokeMain);
    // Diagonal crust score marks
    for (final x in [-26.0, -8.0, 10.0]) {
      final score = Path()
        ..moveTo(x - 4, -7)
        ..quadraticBezierTo(x + 2, -1, x + 7, 5);
      canvas.drawPath(score, strokeFine);
    }
    canvas.restore();

    // 3. Folded lunch sandwich peeking out center-left
    final sandwich = Path()
      ..moveTo(96, 84)
      ..lineTo(116, 44)
      ..lineTo(140, 84)
      ..close();
    canvas.drawPath(sandwich, fillPaper);
    canvas.drawPath(sandwich, strokeMain);
    // Crust edge accent
    canvas.drawLine(
      const Offset(116, 44),
      const Offset(122, 84),
      strokeFine,
    );
    canvas.drawCircle(const Offset(109, 70), 1.6, fillInk);
    canvas.drawCircle(const Offset(115, 62), 1.5, fillInk);

    // 4. Fluttering grocery receipt ("bonnetje") peeking out center-right
    final receipt = Path()
      ..moveTo(132, 86)
      ..lineTo(134, 24)
      ..lineTo(140, 18)
      ..lineTo(146, 24)
      ..lineTo(152, 18)
      ..lineTo(158, 24)
      ..lineTo(164, 18)
      ..lineTo(170, 24)
      ..lineTo(174, 20)
      ..lineTo(176, 86)
      ..close();
    canvas.drawPath(receipt, fillPaper);
    canvas.drawPath(receipt, strokeMain);

    // Receipt line items & bold ink total bar
    canvas.drawLine(const Offset(141, 34), const Offset(164, 34), strokeFine);
    canvas.drawLine(const Offset(141, 43), const Offset(158, 43), strokeFine);
    canvas.drawLine(const Offset(141, 52), const Offset(166, 52), strokeFine);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(141, 61, 26, 6),
        const Radius.circular(3),
      ),
      fillInk,
    );

    // 5. Crisp office apple peeking out on the right
    final apple = Path()
      ..moveTo(186, 54)
      ..cubicTo(174, 48, 160, 58, 162, 74)
      ..cubicTo(164, 86, 174, 92, 186, 90)
      ..cubicTo(198, 92, 208, 86, 210, 74)
      ..cubicTo(212, 58, 198, 48, 186, 54)
      ..close();
    canvas.drawPath(apple, fillPaper);
    canvas.drawPath(apple, strokeMain);

    // Apple stem + solid ink leaf
    final stem = Path()
      ..moveTo(186, 54)
      ..quadraticBezierTo(188, 42, 194, 37);
    canvas.drawPath(stem, strokeMain);

    final leaf = Path()
      ..moveTo(189, 46)
      ..quadraticBezierTo(202, 36, 210, 44)
      ..quadraticBezierTo(202, 52, 189, 46)
      ..close();
    canvas.drawPath(leaf, fillInk);

    // Apple shine arc
    final shine = Path()
      ..moveTo(171, 63)
      ..quadraticBezierTo(169, 69, 172, 74);
    canvas.drawPath(shine, strokeFine);

    // 6. Side loop handles of the lunch basket
    final leftHandle = Path()
      ..moveTo(70, 92)
      ..cubicTo(52, 92, 52, 114, 74, 114);
    final rightHandle = Path()
      ..moveTo(190, 92)
      ..cubicTo(208, 92, 208, 114, 186, 114);
    canvas.drawPath(leftHandle, strokeMain);
    canvas.drawPath(rightHandle, strokeMain);

    // 7. Basket body straddling the horizontal white-to-cream boundary
    final basketBody = Path()
      ..moveTo(68, 84)
      ..lineTo(192, 84)
      ..lineTo(181, 130)
      ..quadraticBezierTo(179, 138, 170, 138)
      ..lineTo(90, 138)
      ..quadraticBezierTo(81, 138, 79, 130)
      ..close();
    canvas.drawPath(basketBody, fillPaper);
    canvas.drawPath(basketBody, strokeMain);

    // Bold solid-ink top rim band with crisp paper stitch accent
    final rimRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(62, 78, 136, 11),
      const Radius.circular(5.5),
    );
    canvas.drawRRect(rimRect, fillInk);
    canvas.drawLine(
      const Offset(74, 83.5),
      const Offset(104, 83.5),
      _strokePaper(1.8),
    );
    canvas.drawLine(
      const Offset(112, 83.5),
      const Offset(118, 83.5),
      _strokePaper(1.8),
    );

    // Subtle woven ribs on left and right edges of the basket
    canvas.drawLine(const Offset(84, 94), const Offset(89, 132), strokeFine);
    canvas.drawLine(const Offset(176, 94), const Offset(171, 132), strokeFine);
    canvas.drawLine(const Offset(76, 124), const Offset(184, 124), strokeFine);

    // Playful winking character face on the front of the basket
    // Left eye (solid ink dot)
    canvas.drawCircle(const Offset(116, 105), 3.1, fillInk);
    // Right eye (happy winking arc)
    final wink = Path()
      ..moveTo(138, 106)
      ..quadraticBezierTo(143, 100, 148, 106);
    canvas.drawPath(wink, strokeMain);
    // Warm cheerful grin
    final smile = Path()
      ..moveTo(122, 113)
      ..quadraticBezierTo(130, 120, 138, 113);
    canvas.drawPath(smile, strokeMain);

    // 8. Ground shadow strokes resting in the warm cream lower band
    canvas.drawLine(
      const Offset(56, 145),
      const Offset(204, 145),
      strokeMain,
    );
    canvas.drawLine(
      const Offset(90, 151),
      const Offset(170, 151),
      strokeFine,
    );
    canvas.drawCircle(const Offset(46, 145), 1.8, fillInk);
    canvas.drawCircle(const Offset(214, 145), 1.8, fillInk);
  }

  void _paintEmptyMembers(Canvas canvas) {
    final strokeMain = _stroke(2.4);
    final strokeFine = _stroke(1.7);
    final fillInk = _fillInk();
    final fillPaper = _fillPaper();

    // Small editorial sparkle & dots above the table
    _paintSparkle(canvas, const Offset(60, 22), 4.5);
    canvas.drawCircle(const Offset(42, 30), 1.7, fillInk);
    canvas.drawCircle(const Offset(78, 28), 1.7, fillInk);

    // Left bistro chair (side profile)
    final leftChair = Path()
      ..moveTo(22, 52)
      ..lineTo(22, 96)
      ..moveTo(22, 74)
      ..lineTo(40, 74)
      ..lineTo(40, 96);
    canvas.drawPath(leftChair, strokeMain);

    // Right bistro chair (side profile)
    final rightChair = Path()
      ..moveTo(98, 52)
      ..lineTo(98, 96)
      ..moveTo(98, 74)
      ..lineTo(80, 74)
      ..lineTo(80, 96);
    canvas.drawPath(rightChair, strokeMain);

    // Round lunch table pedestal & base
    canvas.drawLine(const Offset(60, 62), const Offset(60, 96), strokeMain);
    canvas.drawLine(const Offset(46, 96), const Offset(74, 96), strokeMain);

    // Table top
    final tableTop = RRect.fromRectAndRadius(
      const Rect.fromLTWH(34, 56, 52, 8),
      const Radius.circular(4),
    );
    canvas.drawRRect(tableTop, fillInk);

    // Single plate + cutlery resting on the table
    final plate = Path()
      ..moveTo(47, 55)
      ..quadraticBezierTo(60, 48, 73, 55);
    canvas.drawPath(plate, fillPaper);
    canvas.drawPath(plate, strokeMain);
    canvas.drawLine(const Offset(53, 52), const Offset(67, 52), strokeFine);

    // Ground line
    canvas.drawLine(const Offset(16, 96), const Offset(104, 96), strokeFine);
  }

  void _paintEmptyReceipts(Canvas canvas) {
    final strokeMain = _stroke(2.4);
    final strokeFine = _stroke(1.7);
    final fillInk = _fillInk();
    final fillPaper = _fillPaper();

    // Small editorial sparkles
    _paintSparkle(canvas, const Offset(24, 30), 4.5);
    canvas.drawCircle(const Offset(96, 28), 1.8, fillInk);

    // Blank receipt with zig-zag top and bottom edges
    final receipt = Path()
      ..moveTo(34, 24)
      ..lineTo(40, 18)
      ..lineTo(46, 24)
      ..lineTo(52, 18)
      ..lineTo(58, 24)
      ..lineTo(64, 18)
      ..lineTo(70, 24)
      ..lineTo(76, 18)
      ..lineTo(82, 24)
      ..lineTo(82, 94)
      ..lineTo(76, 100)
      ..lineTo(70, 94)
      ..lineTo(64, 100)
      ..lineTo(58, 94)
      ..lineTo(52, 100)
      ..lineTo(46, 94)
      ..lineTo(40, 100)
      ..lineTo(34, 94)
      ..close();
    canvas.drawPath(receipt, fillPaper);
    canvas.drawPath(receipt, strokeMain);

    // Placeholder dashed lines on the blank receipt
    canvas.drawLine(const Offset(44, 38), const Offset(72, 38), strokeFine);
    canvas.drawLine(const Offset(44, 50), const Offset(66, 50), strokeFine);
    canvas.drawLine(const Offset(44, 62), const Offset(70, 62), strokeFine);

    // Bold ink total accent bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 76, 28, 6),
        const Radius.circular(3),
      ),
      fillInk,
    );

    // Small resting pencil on the right
    canvas.save();
    canvas.translate(88, 72);
    canvas.rotate(0.45);
    final pencilBody = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-4, -22, 8, 36),
      const Radius.circular(3),
    );
    canvas.drawRRect(pencilBody, fillPaper);
    canvas.drawRRect(pencilBody, strokeMain);
    final tip = Path()
      ..moveTo(-4, 14)
      ..lineTo(0, 23)
      ..lineTo(4, 14)
      ..close();
    canvas.drawPath(tip, fillInk);
    canvas.restore();
  }

  void _paintEmptyFruit(Canvas canvas) {
    final strokeMain = _stroke(2.4);
    final strokeFine = _stroke(1.7);
    final fillInk = _fillInk();
    final fillPaper = _fillPaper();

    // Small editorial sparkles
    _paintSparkle(canvas, const Offset(24, 34), 4.0);
    canvas.drawCircle(const Offset(96, 36), 1.8, fillInk);

    // Crisp hovering apple silhouette above the bowl
    final apple = Path()
      ..moveTo(56, 30)
      ..cubicTo(45, 25, 34, 34, 36, 48)
      ..cubicTo(38, 58, 46, 63, 56, 61)
      ..cubicTo(66, 63, 74, 58, 76, 48)
      ..cubicTo(78, 34, 67, 25, 56, 30)
      ..close();
    canvas.drawPath(apple, fillPaper);
    canvas.drawPath(apple, strokeMain);

    // Stem + solid ink leaf
    final stem = Path()
      ..moveTo(56, 30)
      ..quadraticBezierTo(58, 21, 63, 17);
    canvas.drawPath(stem, strokeMain);

    final leaf = Path()
      ..moveTo(59, 24)
      ..quadraticBezierTo(70, 16, 77, 23)
      ..quadraticBezierTo(69, 29, 59, 24)
      ..close();
    canvas.drawPath(leaf, fillInk);

    // Apple shine arc
    final shine = Path()
      ..moveTo(43, 39)
      ..quadraticBezierTo(41, 45, 44, 49);
    canvas.drawPath(shine, strokeFine);

    // Small companion fruit peeking behind on the right
    final citrus = Path()
      ..addOval(const Rect.fromLTWH(68, 42, 22, 22));
    canvas.drawPath(citrus, fillPaper);
    canvas.drawPath(citrus, strokeMain);
    canvas.drawCircle(const Offset(82, 49), 1.4, fillInk);
    canvas.drawCircle(const Offset(85, 54), 1.4, fillInk);

    // Footed ceramic fruit bowl
    final bowl = Path()
      ..moveTo(24, 62)
      ..lineTo(96, 62)
      ..cubicTo(94, 82, 78, 90, 60, 90)
      ..cubicTo(42, 90, 26, 82, 24, 62)
      ..close();
    canvas.drawPath(bowl, fillPaper);
    canvas.drawPath(bowl, strokeMain);

    // Solid-ink rim accent on the bowl
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(21, 59, 78, 7),
        const Radius.circular(3.5),
      ),
      fillInk,
    );

    // Pedestal foot + ground line
    final foot = Path()
      ..moveTo(46, 90)
      ..lineTo(42, 98)
      ..lineTo(78, 98)
      ..lineTo(74, 90);
    canvas.drawPath(foot, fillPaper);
    canvas.drawPath(foot, strokeMain);
    canvas.drawLine(const Offset(30, 98), const Offset(90, 98), strokeFine);
  }

  @override
  bool shouldRepaint(covariant EditorialIllustrationPainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.paperColor != paperColor;
  }
}
