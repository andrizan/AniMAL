import 'package:material_ui/material_ui.dart';

// ── Custom Theme Extension ────────────────────────────────────

class StatusColors extends ThemeExtension<StatusColors> {
  const new({
    required this.listWatching,
    required this.listCompleted,
    required this.listOnHold,
    required this.listDropped,
    required this.listPlanToWatch,
    required this.star,
    required this.mark,
    required this.airingContainer,
    required this.onAiringContainer,
    required this.finishedContainer,
    required this.onFinishedContainer,
    required this.upcomingContainer,
    required this.onUpcomingContainer,
    required this.droppedContainer,
    required this.onDroppedContainer,
    required this.planContainer,
    required this.onPlanContainer,
  });

  /// The theme's status colours, or the palette of the current brightness
  /// when the app theme is not installed (plain `MaterialApp` in tests).
  static StatusColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<StatusColors>() ??
        (theme.brightness == Brightness.dark
            ? AppColors.darkStatus
            : AppColors.lightStatus);
  }

  /// Solid marks for charts, legends and dots. Validated for colour-vision
  /// deficiency as a set, so every list status keeps its own hue.
  final Color listWatching;
  final Color listCompleted;
  final Color listOnHold;
  final Color listDropped;
  final Color listPlanToWatch;
  final Color star;

  /// Neutral chart mark for the bars that are not highlighted. At least 3:1
  /// on the card and on the tonal fill.
  final Color mark;

  /// Tonal pairs for chips. Each `on*` colour reads at 7:1 or better on its
  /// container. Watching shares the airing pair, completed the finished
  /// pair, on hold the upcoming pair and the "aired" badge the plan pair.
  final Color airingContainer;
  final Color onAiringContainer;
  final Color finishedContainer;
  final Color onFinishedContainer;
  final Color upcomingContainer;
  final Color onUpcomingContainer;
  final Color droppedContainer;
  final Color onDroppedContainer;
  final Color planContainer;
  final Color onPlanContainer;

  @override
  ThemeExtension<StatusColors> copyWith({
    Color? listWatching,
    Color? listCompleted,
    Color? listOnHold,
    Color? listDropped,
    Color? listPlanToWatch,
    Color? star,
    Color? mark,
    Color? airingContainer,
    Color? onAiringContainer,
    Color? finishedContainer,
    Color? onFinishedContainer,
    Color? upcomingContainer,
    Color? onUpcomingContainer,
    Color? droppedContainer,
    Color? onDroppedContainer,
    Color? planContainer,
    Color? onPlanContainer,
  }) {
    return StatusColors(
      listWatching: listWatching ?? this.listWatching,
      listCompleted: listCompleted ?? this.listCompleted,
      listOnHold: listOnHold ?? this.listOnHold,
      listDropped: listDropped ?? this.listDropped,
      listPlanToWatch: listPlanToWatch ?? this.listPlanToWatch,
      star: star ?? this.star,
      mark: mark ?? this.mark,
      airingContainer: airingContainer ?? this.airingContainer,
      onAiringContainer: onAiringContainer ?? this.onAiringContainer,
      finishedContainer: finishedContainer ?? this.finishedContainer,
      onFinishedContainer: onFinishedContainer ?? this.onFinishedContainer,
      upcomingContainer: upcomingContainer ?? this.upcomingContainer,
      onUpcomingContainer: onUpcomingContainer ?? this.onUpcomingContainer,
      droppedContainer: droppedContainer ?? this.droppedContainer,
      onDroppedContainer: onDroppedContainer ?? this.onDroppedContainer,
      planContainer: planContainer ?? this.planContainer,
      onPlanContainer: onPlanContainer ?? this.onPlanContainer,
    );
  }

  @override
  ThemeExtension<StatusColors> lerp(
    covariant ThemeExtension<StatusColors>? other,
    double t,
  ) {
    if (other is! StatusColors) return this;
    return StatusColors(
      listWatching: Color.lerp(listWatching, other.listWatching, t)!,
      listCompleted: Color.lerp(listCompleted, other.listCompleted, t)!,
      listOnHold: Color.lerp(listOnHold, other.listOnHold, t)!,
      listDropped: Color.lerp(listDropped, other.listDropped, t)!,
      listPlanToWatch: Color.lerp(listPlanToWatch, other.listPlanToWatch, t)!,
      star: Color.lerp(star, other.star, t)!,
      mark: Color.lerp(mark, other.mark, t)!,
      airingContainer: Color.lerp(airingContainer, other.airingContainer, t)!,
      onAiringContainer: Color.lerp(
        onAiringContainer,
        other.onAiringContainer,
        t,
      )!,
      finishedContainer: Color.lerp(
        finishedContainer,
        other.finishedContainer,
        t,
      )!,
      onFinishedContainer: Color.lerp(
        onFinishedContainer,
        other.onFinishedContainer,
        t,
      )!,
      upcomingContainer: Color.lerp(
        upcomingContainer,
        other.upcomingContainer,
        t,
      )!,
      onUpcomingContainer: Color.lerp(
        onUpcomingContainer,
        other.onUpcomingContainer,
        t,
      )!,
      droppedContainer: Color.lerp(
        droppedContainer,
        other.droppedContainer,
        t,
      )!,
      onDroppedContainer: Color.lerp(
        onDroppedContainer,
        other.onDroppedContainer,
        t,
      )!,
      planContainer: Color.lerp(planContainer, other.planContainer, t)!,
      onPlanContainer: Color.lerp(onPlanContainer, other.onPlanContainer, t)!,
    );
  }
}

// ── Accent presets ────────────────────────────────────────────

/// The four colours an accent sets in one brightness: the fill and the link
/// and active-label colour, the text on that fill, and the soft tonal pair.
class AccentColors {
  const new({
    required this.primary,
    required this.onPrimary,
    required this.container,
    required this.onContainer,
  });

  final Color primary;
  final Color onPrimary;
  final Color container;
  final Color onContainer;
}

/// The accents the user can choose in Settings. Only the primary family of
/// the colour scheme changes with them; the neutrals, the status colours,
/// the chart palettes and the brand mark stay as they are.
enum AccentPreset {
  sky(
    label: 'Sky',
    light: AccentColors(
      primary: Color(0xFF2B6CB0),
      onPrimary: Color(0xFFFFFFFF),
      container: Color(0xFFDDEBF9),
      onContainer: Color(0xFF123E72),
    ),
    dark: AccentColors(
      primary: Color(0xFF71A4FC),
      onPrimary: Color(0xFF0B2848),
      container: Color(0xFF1E3A5C),
      onContainer: Color(0xFFD3E5FA),
    ),
  ),
  rose(
    label: 'Rose',
    light: AccentColors(
      primary: Color(0xFFBA3461),
      onPrimary: Color(0xFFFFFFFF),
      container: Color(0xFFFCE5EC),
      onContainer: Color(0xFF7A1D3C),
    ),
    dark: AccentColors(
      primary: Color(0xFFF58DAC),
      onPrimary: Color(0xFF3B0F20),
      container: Color(0xFF53202F),
      onContainer: Color(0xFFFFD6E2),
    ),
  ),
  apricot(
    label: 'Apricot',
    light: AccentColors(
      primary: Color(0xFFA94A12),
      onPrimary: Color(0xFFFFFFFF),
      container: Color(0xFFFDE8D8),
      onContainer: Color(0xFF6B2F08),
    ),
    dark: AccentColors(
      primary: Color(0xFFF5A065),
      onPrimary: Color(0xFF3A1A05),
      container: Color(0xFF4F2B12),
      onContainer: Color(0xFFFFDCC2),
    ),
  ),
  sage(
    label: 'Sage',
    light: AccentColors(
      primary: Color(0xFF266E51),
      onPrimary: Color(0xFFFFFFFF),
      container: Color(0xFFDDF1E7),
      onContainer: Color(0xFF0F4A33),
    ),
    dark: AccentColors(
      primary: Color(0xFF7BD4AE),
      onPrimary: Color(0xFF0B2E20),
      container: Color(0xFF1F4637),
      onContainer: Color(0xFFCDF1E1),
    ),
  );

  new({required this.label, required this.light, required this.dark});

  final String label;
  final AccentColors light;
  final AccentColors dark;

  AccentColors colorsFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

// ── Color Palette ─────────────────────────────────────────────
//
// Warm cream neutrals by day, midnight neutrals by night, one accent (Sky
// unless the user picks another, see AccentPreset) that is both the button
// fill and the link and active-label colour, and five status colours. Layers
// are told apart by tone and one soft shadow. Every text pair in the schemes
// and the status pairs below was checked against WCAG 2.2: 4.5:1 or better
// for text, 3:1 for icons, borders and chart marks.

abstract final class AppColors {
  // ── Theme Extensions ──
  static const lightStatus = StatusColors(
    listWatching: Color(0xFF349782),
    listCompleted: Color(0xFF204F8A),
    listOnHold: Color(0xFFB47E1B),
    listDropped: Color(0xFF7D3F42),
    listPlanToWatch: Color(0xFF9C72DE),
    star: Color(0xFF8F5F00),
    mark: Color(0xFF857B75),
    airingContainer: Color(0xFFDDF3EC),
    onAiringContainer: Color(0xFF0A4D40),
    finishedContainer: Color(0xFFE1E9F7),
    onFinishedContainer: Color(0xFF1D3F78),
    upcomingContainer: Color(0xFFFBEBC8),
    onUpcomingContainer: Color(0xFF613F00),
    droppedContainer: Color(0xFFF8E0DE),
    onDroppedContainer: Color(0xFF7F1F1B),
    planContainer: Color(0xFFECE4FA),
    onPlanContainer: Color(0xFF44307C),
  );

  static const darkStatus = StatusColors(
    listWatching: Color(0xFF76ECDA),
    listCompleted: Color(0xFF4683D2),
    listOnHold: Color(0xFFFAC867),
    listDropped: Color(0xFFC28787),
    listPlanToWatch: Color(0xFFB2ADC8),
    star: Color(0xFFF9C25E),
    mark: Color(0xFF767D91),
    airingContainer: Color(0xFF164A3F),
    onAiringContainer: Color(0xFFBDF3E2),
    finishedContainer: Color(0xFF1F3658),
    onFinishedContainer: Color(0xFFCFE0FA),
    upcomingContainer: Color(0xFF4A3410),
    onUpcomingContainer: Color(0xFFFBDDAA),
    droppedContainer: Color(0xFF4D2A2E),
    onDroppedContainer: Color(0xFFF3CDCF),
    planContainer: Color(0xFF33335E),
    onPlanContainer: Color(0xFFDDDCFC),
  );

  /// Categorical chart colours in a fixed order (completed, watching, on
  /// hold, dropped, plan to watch), one set per brightness. Five is the most
  /// the palette can keep apart under colour-vision deficiency; later series
  /// fall back to a neutral.
  static const chartPalette = <Color>[
    Color(0xFF204F8A),
    Color(0xFF349782),
    Color(0xFFB47E1B),
    Color(0xFF7D3F42),
    Color(0xFF9C72DE),
  ];

  static const chartPaletteDark = <Color>[
    Color(0xFF4683D2),
    Color(0xFF76ECDA),
    Color(0xFFFAC867),
    Color(0xFFC28787),
    Color(0xFFB2ADC8),
  ];

  // ── Brand mark (same in both themes; white reads at 3.9:1+ on both ends) ──
  static const brandGradient = <Color>[Color(0xFF3B82D6), Color(0xFF1D4F94)];
  static const markGlyph = Color(0xFFFFFFFF);
  static const markAccent = Color(0xFFFFC857);

  // ── Overlays on imagery (same in both themes) ──
  static const transparent = Color(0x00000000);
  static const overlayDarker = Color(0xB80C0D12);
  static const barrier = Color(0xF00C0D12);
  static const iconLight = Color(0xFFFFFFFF);
  static const iconSubtle = Color(0x8AFFFFFF);
  static const iconMuted = Color(0xB8FFFFFF);
  static const scrimTile = Color(0x1AFFFFFF);
  static const scrimTrack = Color(0x2EFFFFFF);
  static const scrimDash = Color(0x59FFFFFF);

  /// The primary of [scheme] as it reads on [barrier]. A light theme takes
  /// the dark set of the same accent, because a light primary falls under 3:1
  /// on the barrier over a white page.
  static Color primaryOnBarrier(ColorScheme scheme) {
    if (scheme.brightness == Brightness.dark) return scheme.primary;
    for (final accent in AccentPreset.values) {
      if (accent.light.primary == scheme.primary) return accent.dark.primary;
    }
    return scheme.primary;
  }

  /// The Sky scheme of [brightness] with its primary family swapped for
  /// [accent]. `surfaceTint` follows the primary and `inversePrimary` (the
  /// snackbar action) the soft container, as in the Sky base. [amoled] puts
  /// the dark scheme on pure black ([darkAmoled]) and leaves the light one
  /// alone.
  static ColorScheme schemeFor(
    AccentPreset accent,
    Brightness brightness, {
    bool amoled = false,
  }) {
    final colors = accent.colorsFor(brightness);
    final base = switch (brightness) {
      Brightness.light => light,
      Brightness.dark => amoled ? darkAmoled : dark,
    };
    return base.copyWith(
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      primaryContainer: colors.container,
      onPrimaryContainer: colors.onContainer,
      surfaceTint: colors.primary,
      inversePrimary: colors.container,
    );
  }

  // ── Pure black (AMOLED) surfaces ──
  //
  // The midnight hue of the dark neutrals, each step darker. The page is black
  // and every layer above it is told apart by tone alone, with a contrast
  // ratio of 1.1 to 1.2 between neighbours as in the dark ladder. All of them
  // are darker than the dark surfaces, so every light-on-dark pair gains
  // contrast; the contrast test still checks each accent on them.
  static const amoledSurface = Color(0xFF000000);
  static const amoledCard = Color(0xFF0F1116);
  static const amoledTonal = Color(0xFF191C24);
  static const amoledHigh = Color(0xFF242833);
  static const amoledHighest = Color(0xFF303443);
  static const amoledOutlineVariant = Color(0xFF20232D);

  // ── Light ColorScheme (Sky) ──
  static const light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2B6CB0),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDDEBF9),
    onPrimaryContainer: Color(0xFF123E72),
    secondary: Color(0xFF665C56),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFF3ECE5),
    onSecondaryContainer: Color(0xFF28221F),
    tertiary: Color(0xFF8F5F00),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFBEBC8),
    onTertiaryContainer: Color(0xFF613F00),
    error: Color(0xFFA8322D),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF8E0DE),
    onErrorContainer: Color(0xFF7F1F1B),
    surface: Color(0xFFFBF7F3),
    onSurface: Color(0xFF28221F),
    onSurfaceVariant: Color(0xFF665C56),
    surfaceDim: Color(0xFFE9E0D6),
    surfaceBright: Color(0xFFFFFFFF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFFFFFF),
    surfaceContainer: Color(0xFFF3ECE5),
    surfaceContainerHigh: Color(0xFFE9E0D6),
    surfaceContainerHighest: Color(0xFFDFD4C8),
    outline: Color(0xFF857B75),
    outlineVariant: Color(0xFFEEE5DC),
    shadow: Color(0xFF462D1E),
    scrim: Color(0xFF1A1310),
    surfaceTint: Color(0xFF2B6CB0),
    inverseSurface: Color(0xFF28221F),
    onInverseSurface: Color(0xFFFBF7F3),
    inversePrimary: Color(0xFFDDEBF9),
  );

  // ── Dark ColorScheme (Sky) ──
  static const dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF71A4FC),
    onPrimary: Color(0xFF0B2848),
    primaryContainer: Color(0xFF1E3A5C),
    onPrimaryContainer: Color(0xFFD3E5FA),
    secondary: Color(0xFFBDB7B1),
    onSecondary: Color(0xFF14161D),
    secondaryContainer: Color(0xFF272B37),
    onSecondaryContainer: Color(0xFFF4EFE9),
    tertiary: Color(0xFFF9C25E),
    onTertiary: Color(0xFF3D2600),
    tertiaryContainer: Color(0xFF4A3410),
    onTertiaryContainer: Color(0xFFFBDDAA),
    error: Color(0xFFE9A4A6),
    onError: Color(0xFF4D1417),
    errorContainer: Color(0xFF4D2A2E),
    onErrorContainer: Color(0xFFF3CDCF),
    surface: Color(0xFF14161D),
    onSurface: Color(0xFFF4EFE9),
    onSurfaceVariant: Color(0xFFBDB7B1),
    surfaceDim: Color(0xFF101218),
    surfaceBright: Color(0xFF1D2029),
    surfaceContainerLowest: Color(0xFF1D2029),
    surfaceContainerLow: Color(0xFF1D2029),
    surfaceContainer: Color(0xFF272B37),
    surfaceContainerHigh: Color(0xFF323747),
    surfaceContainerHighest: Color(0xFF3D4357),
    outline: Color(0xFF767D91),
    outlineVariant: Color(0xFF2B2F3C),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFF71A4FC),
    inverseSurface: Color(0xFFF4EFE9),
    onInverseSurface: Color(0xFF14161D),
    inversePrimary: Color(0xFF1E3A5C),
  );

  /// The dark scheme (Sky) on pure black: only the surfaces, the tonal
  /// secondary container that mirrors them and the hairline colour change.
  static final ColorScheme darkAmoled = dark.copyWith(
    surface: amoledSurface,
    surfaceDim: amoledSurface,
    surfaceBright: amoledCard,
    surfaceContainerLowest: amoledCard,
    surfaceContainerLow: amoledCard,
    surfaceContainer: amoledTonal,
    surfaceContainerHigh: amoledHigh,
    surfaceContainerHighest: amoledHighest,
    secondaryContainer: amoledTonal,
    outlineVariant: amoledOutlineVariant,
  );
}
