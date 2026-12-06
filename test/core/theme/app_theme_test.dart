import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => GoogleFonts.config.allowRuntimeFetching = true);

  for (final (name, build) in [
    ('light', buildLightTheme),
    ('dark', buildDarkTheme),
  ]) {
    test('$name cards share one rounded, borderless, filled style', () {
      final theme = build();
      final card = theme.cardTheme;
      final shape = card.shape! as RoundedRectangleBorder;

      expect(card.color, theme.colorScheme.surfaceContainerLow);
      expect(card.surfaceTintColor, AppColors.transparent);
      expect(shape.borderRadius, BorderRadius.circular(AppRadius.card));
      expect(shape.side, BorderSide.none);
    });

    test('$name tab labels are theme driven, 14px at weight 600', () {
      final tabs = build().tabBarTheme;

      expect(tabs.labelStyle!.fontSize, 14);
      expect(tabs.labelStyle!.fontWeight, FontWeight.w600);
      expect(tabs.unselectedLabelStyle!.fontSize, 14);
      expect(tabs.unselectedLabelStyle!.fontWeight, FontWeight.w600);
      expect(tabs.indicatorSize, TabBarIndicatorSize.tab);
    });

    test('$name compact labels use the 12px micro style', () {
      final micro = build().textTheme.labelSmall!;

      expect(micro.fontSize, 12);
      expect(micro.fontWeight, FontWeight.w700);
    });

    test('$name type scale follows the Soft design', () {
      final text = build().textTheme;
      final scale = <(String, TextStyle?, double, double, FontWeight)>[
        ('headlineLarge', text.headlineLarge, 34, 38, FontWeight.w800),
        ('headlineSmall', text.headlineSmall, 24, 28, FontWeight.w800),
        ('displayMedium', text.displayMedium, 40, 42, FontWeight.w800),
        ('titleLarge', text.titleLarge, 17, 22, FontWeight.w700),
        ('titleMedium', text.titleMedium, 16, 22, FontWeight.w700),
        ('titleSmall', text.titleSmall, 14, 20, FontWeight.w700),
        ('bodyLarge', text.bodyLarge, 15, 23, FontWeight.w400),
        ('bodyMedium', text.bodyMedium, 14, 21, FontWeight.w400),
        ('bodySmall', text.bodySmall, 13, 18, FontWeight.w400),
        ('labelLarge', text.labelLarge, 14, 20, FontWeight.w600),
        ('labelMedium', text.labelMedium, 13, 18, FontWeight.w600),
        ('labelSmall', text.labelSmall, 12, 16, FontWeight.w700),
      ];

      for (final (slot, style, size, line, weight) in scale) {
        expect(style!.fontSize, size, reason: '$slot size');
        expect(style.height! * style.fontSize!, closeTo(line, 0.001));
        expect(style.fontWeight, weight, reason: '$slot weight');
      }
    });

    test(
      '$name never goes below 12px and big numerals use tabular figures',
      () {
        final text = build().textTheme;

        for (final style in [
          text.displayLarge,
          text.displayMedium,
          text.displaySmall,
          text.headlineLarge,
          text.headlineMedium,
          text.headlineSmall,
          text.titleLarge,
          text.titleMedium,
          text.titleSmall,
          text.bodyLarge,
          text.bodyMedium,
          text.bodySmall,
          text.labelLarge,
          text.labelMedium,
          text.labelSmall,
        ]) {
          expect(style!.fontSize, greaterThanOrEqualTo(12));
        }
        expect(
          text.displayMedium!.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
        expect(
          text.displayMedium!.fontFeatures,
          contains(const FontFeature.liningFigures()),
        );
      },
    );

    test('$name body copy keeps a line height of at least 1.4', () {
      final text = build().textTheme;

      expect(text.bodyLarge!.fontSize, 15);
      for (final style in [text.bodyLarge, text.bodyMedium]) {
        expect(style!.height, greaterThanOrEqualTo(1.4));
      }
    });

    test('$name installs the status colours of its brightness', () {
      final theme = build();

      expect(
        theme.extension<StatusColors>(),
        name == 'dark' ? AppColors.darkStatus : AppColors.lightStatus,
      );
    });
  }

  test('light cards carry a soft warm shadow, dark cards a subtler one', () {
    final light = buildLightTheme().cardTheme;
    final dark = buildDarkTheme().cardTheme;

    expect(light.elevation, greaterThan(dark.elevation!));
    expect(dark.elevation, greaterThan(0));
    expect(
      light.shadowColor!.toARGB32() & 0xFFFFFF,
      AppColors.light.shadow.toARGB32() & 0xFFFFFF,
    );
    expect(light.shadowColor!.a, lessThan(1));
  });

  test('both themes use the same card radius', () {
    final light = buildLightTheme().cardTheme.shape! as RoundedRectangleBorder;
    final dark = buildDarkTheme().cardTheme.shape! as RoundedRectangleBorder;

    expect(light.borderRadius, dark.borderRadius);
  });
}
