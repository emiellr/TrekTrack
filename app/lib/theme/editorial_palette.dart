import 'package:material_ui/material_ui.dart';

/// A four-step semantic color ramp (pastel surface -> mid -> vivid -> high-contrast ink).
@immutable
class EditorialTone {
  const EditorialTone({
    required this.surface,
    required this.mid,
    required this.vivid,
    required this.ink,
  });

  final Color surface;
  final Color mid;
  final Color vivid;
  final Color ink;

  static EditorialTone lerp(EditorialTone a, EditorialTone b, double t) {
    return EditorialTone(
      surface: Color.lerp(a.surface, b.surface, t) ?? a.surface,
      mid: Color.lerp(a.mid, b.mid, t) ?? a.mid,
      vivid: Color.lerp(a.vivid, b.vivid, t) ?? a.vivid,
      ink: Color.lerp(a.ink, b.ink, t) ?? a.ink,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EditorialTone &&
        other.surface == surface &&
        other.mid == mid &&
        other.vivid == vivid &&
        other.ink == ink;
  }

  @override
  int get hashCode => Object.hash(surface, mid, vivid, ink);
}

/// Semantic editorial color tokens exposed via [ThemeData.extension].
@immutable
class EditorialPalette extends ThemeExtension<EditorialPalette> {
  const EditorialPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceSubtle,
    required this.warmCream,
    required this.warmCreamMid,
    required this.softCream,
    required this.ink,
    required this.inkMuted,
    required this.border,
    required this.borderWarm,
    required this.spotlight,
    required this.onSpotlight,
    required this.structuralCta,
    required this.onStructuralCta,
    required this.focusRing,
    required this.positive,
    required this.negative,
    required this.amber,
    required this.sky,
    required this.lavender,
  });

  /// Primary page canvas (`#FFFFFF` light / `#080B13` dark).
  final Color canvas;

  /// Default card & bar surface (`#FFFFFF` light / `#111624` dark).
  final Color surface;

  /// Subtle neutral fill (`#F8FAFC` light / `#161C2C` dark).
  final Color surfaceSubtle;

  /// Featured warm hero & highlight block (`#FDECCB` light / `#191F30` dark).
  final Color warmCream;

  /// Mid-warm accent / selected surface (`#FCD996` light / `#232A3E` dark).
  final Color warmCreamMid;

  /// Soft cream summary & secondary bar surface (`#FFF4DF` light / `#151B2A` dark).
  final Color softCream;

  /// Primary editorial ink (`#080B13` light / `#F7F4EC` dark).
  final Color ink;

  /// Secondary muted ink (`#333F52` light / `#B4BCCB` dark).
  final Color inkMuted;

  /// Crisp 1px hairline border (`#D9DEE8` light / `#2B3347` dark).
  final Color border;

  /// Subtle hairline border on warm blocks (`#E6D3B3` light / `#353E54` dark).
  final Color borderWarm;

  /// Golden-amber spotlight CTA fill (`#FAB50A`).
  final Color spotlight;

  /// High-contrast ink on spotlight CTA fill (`#080B13`).
  final Color onSpotlight;

  /// Primary structural pill CTA fill (`#080B13` light / `#FFF4DF` dark).
  final Color structuralCta;

  /// Foreground ink on primary structural pill CTA (`#FFFFFF` light / `#080B13` dark).
  final Color onStructuralCta;

  /// High-contrast keyboard focus ring color.
  final Color focusRing;

  /// Mint/green family for positive Lunch Balances and reimbursed Fruit Reimbursements.
  final EditorialTone positive;

  /// Rose/crimson family for negative Lunch Balances, errors, and destructive actions.
  final EditorialTone negative;

  /// Warm amber family for "Aan de beurt", open Fruit Reimbursements, and reminders.
  final EditorialTone amber;

  /// Soft sky family for Lunch Statistics chips and informational metadata.
  final EditorialTone sky;

  /// Soft lavender family for locked Receipt banners and subtle status badges.
  final EditorialTone lavender;

  /// Whether this palette represents a dark canvas theme.
  bool get isDark => canvas.computeLuminance() < 0.5;

  static const EditorialPalette light = EditorialPalette(
    canvas: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF8FAFC),
    warmCream: Color(0xFFFDECCB),
    warmCreamMid: Color(0xFFFCD996),
    softCream: Color(0xFFFFF4DF),
    ink: Color(0xFF080B13),
    inkMuted: Color(0xFF333F52),
    border: Color(0xFFD9DEE8),
    borderWarm: Color(0xFFE6D3B3),
    spotlight: Color(0xFFFAB50A),
    onSpotlight: Color(0xFF080B13),
    structuralCta: Color(0xFF080B13),
    onStructuralCta: Color(0xFFFFFFFF),
    focusRing: Color(0xFF080B13),
    positive: EditorialTone(
      surface: Color(0xFFE7F2F3),
      mid: Color(0xFF97D9D4),
      vivid: Color(0xFF05AC9E),
      ink: Color(0xFF008847),
    ),
    negative: EditorialTone(
      surface: Color(0xFFFBEEF4),
      mid: Color(0xFFF5B0BE),
      vivid: Color(0xFFEA5D7C),
      ink: Color(0xFFE32844),
    ),
    amber: EditorialTone(
      surface: Color(0xFFFDECCB),
      mid: Color(0xFFFCD996),
      vivid: Color(0xFFFAB50A),
      ink: Color(0xFFAC5106),
    ),
    sky: EditorialTone(
      surface: Color(0xFFE7F5FE),
      mid: Color(0xFF9CD4F0),
      vivid: Color(0xFF25A7E1),
      ink: Color(0xFF0B6E99),
    ),
    lavender: EditorialTone(
      surface: Color(0xFFF2F2FC),
      mid: Color(0xFFC4C4F3),
      vivid: Color(0xFF5258DD),
      ink: Color(0xFF3E43B8),
    ),
  );

  static const EditorialPalette dark = EditorialPalette(
    canvas: Color(0xFF080B13),
    surface: Color(0xFF111624),
    surfaceSubtle: Color(0xFF161C2C),
    warmCream: Color(0xFF191F30),
    warmCreamMid: Color(0xFF232A3E),
    softCream: Color(0xFF151B2A),
    ink: Color(0xFFF7F4EC),
    inkMuted: Color(0xFFB4BCCB),
    border: Color(0xFF2B3347),
    borderWarm: Color(0xFF353E54),
    spotlight: Color(0xFFFAB50A),
    onSpotlight: Color(0xFF080B13),
    structuralCta: Color(0xFFFFF4DF),
    onStructuralCta: Color(0xFF080B13),
    focusRing: Color(0xFFFAB50A),
    positive: EditorialTone(
      surface: Color(0xFF0F2925),
      mid: Color(0xFF1D4B44),
      vivid: Color(0xFF14C8B8),
      ink: Color(0xFF5EEAD4),
    ),
    negative: EditorialTone(
      surface: Color(0xFF2D141C),
      mid: Color(0xFF562333),
      vivid: Color(0xFFF4728D),
      ink: Color(0xFFFDA4AF),
    ),
    amber: EditorialTone(
      surface: Color(0xFF2A200D),
      mid: Color(0xFF523B13),
      vivid: Color(0xFFFAB50A),
      ink: Color(0xFFFCD34D),
    ),
    sky: EditorialTone(
      surface: Color(0xFF102436),
      mid: Color(0xFF1F4566),
      vivid: Color(0xFF38BDF8),
      ink: Color(0xFF7DD3FC),
    ),
    lavender: EditorialTone(
      surface: Color(0xFF1C1D36),
      mid: Color(0xFF35386B),
      vivid: Color(0xFF818CF8),
      ink: Color(0xFFC7D2FE),
    ),
  );

  @override
  EditorialPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSubtle,
    Color? warmCream,
    Color? warmCreamMid,
    Color? softCream,
    Color? ink,
    Color? inkMuted,
    Color? border,
    Color? borderWarm,
    Color? spotlight,
    Color? onSpotlight,
    Color? structuralCta,
    Color? onStructuralCta,
    Color? focusRing,
    EditorialTone? positive,
    EditorialTone? negative,
    EditorialTone? amber,
    EditorialTone? sky,
    EditorialTone? lavender,
  }) {
    return EditorialPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      warmCream: warmCream ?? this.warmCream,
      warmCreamMid: warmCreamMid ?? this.warmCreamMid,
      softCream: softCream ?? this.softCream,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      border: border ?? this.border,
      borderWarm: borderWarm ?? this.borderWarm,
      spotlight: spotlight ?? this.spotlight,
      onSpotlight: onSpotlight ?? this.onSpotlight,
      structuralCta: structuralCta ?? this.structuralCta,
      onStructuralCta: onStructuralCta ?? this.onStructuralCta,
      focusRing: focusRing ?? this.focusRing,
      positive: positive ?? this.positive,
      negative: negative ?? this.negative,
      amber: amber ?? this.amber,
      sky: sky ?? this.sky,
      lavender: lavender ?? this.lavender,
    );
  }

  @override
  EditorialPalette lerp(covariant EditorialPalette? other, double t) {
    if (other == null) return this;
    return EditorialPalette(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceSubtle:
          Color.lerp(surfaceSubtle, other.surfaceSubtle, t) ?? surfaceSubtle,
      warmCream: Color.lerp(warmCream, other.warmCream, t) ?? warmCream,
      warmCreamMid:
          Color.lerp(warmCreamMid, other.warmCreamMid, t) ?? warmCreamMid,
      softCream: Color.lerp(softCream, other.softCream, t) ?? softCream,
      ink: Color.lerp(ink, other.ink, t) ?? ink,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t) ?? inkMuted,
      border: Color.lerp(border, other.border, t) ?? border,
      borderWarm: Color.lerp(borderWarm, other.borderWarm, t) ?? borderWarm,
      spotlight: Color.lerp(spotlight, other.spotlight, t) ?? spotlight,
      onSpotlight: Color.lerp(onSpotlight, other.onSpotlight, t) ?? onSpotlight,
      structuralCta:
          Color.lerp(structuralCta, other.structuralCta, t) ?? structuralCta,
      onStructuralCta:
          Color.lerp(onStructuralCta, other.onStructuralCta, t) ??
              onStructuralCta,
      focusRing: Color.lerp(focusRing, other.focusRing, t) ?? focusRing,
      positive: EditorialTone.lerp(positive, other.positive, t),
      negative: EditorialTone.lerp(negative, other.negative, t),
      amber: EditorialTone.lerp(amber, other.amber, t),
      sky: EditorialTone.lerp(sky, other.sky, t),
      lavender: EditorialTone.lerp(lavender, other.lavender, t),
    );
  }
}

extension EditorialPaletteThemeX on ThemeData {
  EditorialPalette get editorialPalette {
    return extension<EditorialPalette>() ??
        (brightness == Brightness.dark
            ? EditorialPalette.dark
            : EditorialPalette.light);
  }
}

extension EditorialPaletteContextX on BuildContext {
  EditorialPalette get editorialPalette => Theme.of(this).editorialPalette;
}
