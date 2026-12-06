import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Plus Jakarta Sans type scale. Titles and big numerals are 800, card titles
/// 700, reading copy 400. Line heights stay at 1.4 or more for body copy and
/// nothing is smaller than 12px (`labelSmall`).
abstract final class AppTextStyles {
  /// [style] in another weight of the same family. `copyWith(fontWeight:)`
  /// keeps the font file of the original weight, so it cannot make a slot
  /// lighter and only fakes a heavier one.
  static TextStyle withWeight(TextStyle style, FontWeight weight) =>
      GoogleFonts.plusJakartaSans(textStyle: style, fontWeight: weight);

  static TextTheme build(ColorScheme colorScheme) {
    final color = colorScheme.onSurface;

    TextStyle style(
      double size,
      double lineHeight,
      FontWeight weight, {
      List<FontFeature>? features,
    }) => GoogleFonts.plusJakartaSans(
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      color: color,
      fontFeatures: features,
    );

    const numerals = [
      FontFeature.tabularFigures(),
      FontFeature.liningFigures(),
    ];

    return TextTheme(
      displayLarge: style(57, 64, FontWeight.w800, features: numerals),
      displayMedium: style(40, 42, FontWeight.w800, features: numerals),
      displaySmall: style(36, 44, FontWeight.w800, features: numerals),
      headlineLarge: style(34, 38, FontWeight.w800),
      headlineMedium: style(28, 34, FontWeight.w800),
      headlineSmall: style(24, 28, FontWeight.w800),
      titleLarge: style(17, 22, FontWeight.w700),
      titleMedium: style(16, 22, FontWeight.w700),
      titleSmall: style(14, 20, FontWeight.w700),
      bodyLarge: style(15, 23, FontWeight.w400),
      bodyMedium: style(14, 21, FontWeight.w400),
      bodySmall: style(13, 18, FontWeight.w400),
      labelLarge: style(14, 20, FontWeight.w600),
      labelMedium: style(13, 18, FontWeight.w600),
      labelSmall: style(12, 16, FontWeight.w700),
    );
  }
}
