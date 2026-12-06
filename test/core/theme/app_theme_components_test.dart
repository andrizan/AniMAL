import 'dart:math' as math;

import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

const Set<WidgetState> _focused = {WidgetState.focused};
const Set<WidgetState> _selected = {WidgetState.selected};
const Set<WidgetState> _disabled = {WidgetState.disabled};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  final themes = {'light': buildLightTheme(), 'dark': buildDarkTheme()};

  tearDownAll(() async {
    GoogleFonts.config.allowRuntimeFetching = true;
  });

  for (final entry in themes.entries) {
    final name = entry.key;
    final theme = entry.value;
    final scheme = theme.colorScheme;

    group('$name theme', () {
      group('focus rings', () {
        BorderSide? ring(ButtonStyle? style, Set<WidgetState> states) =>
            style?.side?.resolve(states);

        test('every button kind draws a 3px ring on keyboard focus', () {
          final styles = {
            'filled': theme.filledButtonTheme.style,
            'outlined': theme.outlinedButtonTheme.style,
            'text': theme.textButtonTheme.style,
            'icon': theme.iconButtonTheme.style,
            'segmented': theme.segmentedButtonTheme.style,
          };

          for (final style in styles.entries) {
            expect(ring(style.value, _focused)?.width, 3, reason: style.key);
          }
        });

        test(
          'filled buttons ring in the container colour, the rest in primary',
          () {
            expect(
              ring(theme.filledButtonTheme.style, _focused)?.color,
              scheme.primaryContainer,
            );
            for (final style in [
              theme.outlinedButtonTheme.style,
              theme.textButtonTheme.style,
              theme.iconButtonTheme.style,
              theme.segmentedButtonTheme.style,
            ]) {
              expect(ring(style, _focused)?.color, scheme.primary);
            }
          },
        );

        test('the ring only shows while focused', () {
          expect(ring(theme.filledButtonTheme.style, const {}), isNull);
          expect(ring(theme.textButtonTheme.style, _selected), isNull);
          expect(ring(theme.iconButtonTheme.style, const {}), isNull);
          expect(
            ring(theme.segmentedButtonTheme.style, _selected),
            BorderSide.none,
          );
        });

        test('outlined buttons keep a visible outline at rest', () {
          final rest = ring(theme.outlinedButtonTheme.style, const {})!;

          expect(rest.color, scheme.outline);
          expect(rest.width, 1.5);
          expect(
            _contrast(rest.color, scheme.surface),
            greaterThanOrEqualTo(3),
          );
        });

        test('chips ring in primary and are otherwise borderless', () {
          final side = theme.chipTheme.side! as WidgetStateBorderSide;

          expect(side.resolve(_focused)?.width, 3);
          expect(side.resolve(_focused)?.color, scheme.primary);
          expect(side.resolve(const {}), BorderSide.none);
        });

        test('inputs have no outline at rest and a 3px ring on focus', () {
          final decoration = theme.inputDecorationTheme;

          expect(
            (decoration.focusedBorder! as OutlineInputBorder).borderSide.width,
            3,
          );
          expect(
            (decoration.focusedBorder! as OutlineInputBorder).borderSide.color,
            scheme.primary,
          );
          expect(
            (decoration.enabledBorder! as OutlineInputBorder).borderSide,
            BorderSide.none,
          );
          expect(
            (decoration.errorBorder! as OutlineInputBorder).borderSide.color,
            scheme.error,
          );
          expect(
            (decoration.focusedErrorBorder! as OutlineInputBorder)
                .borderSide
                .color,
            scheme.error,
          );
        });

        test('the input ring clears 3:1 on every surface a field sits on', () {
          for (final surface in [
            scheme.surface,
            scheme.surfaceContainerLow,
            scheme.surfaceContainer,
          ]) {
            expect(_contrast(scheme.primary, surface), greaterThanOrEqualTo(3));
            expect(_contrast(scheme.error, surface), greaterThanOrEqualTo(3));
          }
        });

        test('focus tint is a translucent primary', () {
          expect(theme.focusColor.a, closeTo(0.16, 0.01));
          expect(
            theme.focusColor.toARGB32() & 0xFFFFFF,
            scheme.primary.toARGB32() & 0xFFFFFF,
          );
        });
      });

      group('hit areas', () {
        test('primary and outlined buttons are 52px tall', () {
          expect(
            theme.filledButtonTheme.style!.minimumSize!.resolve(const {}),
            const Size(64, 52),
          );
          expect(
            theme.outlinedButtonTheme.style!.minimumSize!.resolve(const {}),
            const Size(64, 52),
          );
        });

        test('text buttons keep a 48px target', () {
          expect(
            theme.textButtonTheme.style!.minimumSize!.resolve(const {}),
            const Size(48, 48),
          );
        });

        test('buttons round to 18px, segments are pills', () {
          for (final style in [
            theme.filledButtonTheme.style,
            theme.outlinedButtonTheme.style,
            theme.textButtonTheme.style,
          ]) {
            final shape = style!.shape!.resolve(const {})!;

            expect(shape, isA<RoundedRectangleBorder>());
            expect(
              (shape as RoundedRectangleBorder).borderRadius,
              BorderRadius.circular(AppRadius.button),
            );
          }
          expect(
            theme.segmentedButtonTheme.style!.shape!.resolve(const {}),
            isA<StadiumBorder>(),
          );
        });

        test('icon buttons keep a 48px box', () {
          expect(
            theme.iconButtonTheme.style!.minimumSize!.resolve(const {}),
            const Size(48, 48),
          );
        });

        test('button labels are 16px at weight 700', () {
          for (final style in [
            theme.filledButtonTheme.style,
            theme.textButtonTheme.style,
          ]) {
            final text = style!.textStyle!.resolve(const {})!;

            expect(text.fontSize, 16);
            expect(text.fontWeight, FontWeight.w700);
          }
        });
      });

      group('segmented buttons', () {
        final style = theme.segmentedButtonTheme.style!;

        test('the selected segment is a raised card pill', () {
          expect(
            style.backgroundColor!.resolve(_selected),
            scheme.surfaceContainerLow,
          );
          expect(style.foregroundColor!.resolve(_selected), scheme.onSurface);
          expect(style.elevation!.resolve(_selected), greaterThan(0));
          expect(style.elevation!.resolve(const {}), 0);
        });

        test('the others rest on the tonal track', () {
          expect(
            style.backgroundColor!.resolve(const {}),
            scheme.surfaceContainer,
          );
          expect(
            style.foregroundColor!.resolve(const {}),
            scheme.onSurfaceVariant,
          );
        });

        test('both states are readable', () {
          for (final states in [_selected, const <WidgetState>{}]) {
            expect(
              _contrast(
                style.foregroundColor!.resolve(states)!,
                style.backgroundColor!.resolve(states)!,
              ),
              greaterThanOrEqualTo(4.5),
              reason: '$states',
            );
          }
        });

        test('the selected label is bolder and no smaller than 12px', () {
          final on = style.textStyle!.resolve(_selected)!;
          final off = style.textStyle!.resolve(const {})!;

          expect(on.fontWeight, FontWeight.w700);
          expect(off.fontWeight, FontWeight.w600);
          expect(on.fontSize, greaterThanOrEqualTo(12));
          expect(off.fontSize, greaterThanOrEqualTo(12));
        });

        test('is compact, with room around the label', () {
          expect(style.visualDensity, VisualDensity.compact);
          expect(style.minimumSize!.resolve(const {}), const Size(64, 40));
          expect(
            style.padding!.resolve(const {}),
            const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          );
        });
      });

      group('navigation bar', () {
        final bar = theme.navigationBarTheme;

        test('always shows its labels on a pill indicator', () {
          expect(
            bar.labelBehavior,
            NavigationDestinationLabelBehavior.alwaysShow,
          );
          expect(bar.indicatorShape, isA<StadiumBorder>());
          expect(bar.indicatorColor, scheme.primaryContainer);
          expect(bar.backgroundColor, scheme.surfaceContainerLow);
          expect(bar.height, 72);
        });

        test('the selected destination is darker and bolder', () {
          final on = bar.labelTextStyle!.resolve(_selected)!;
          final off = bar.labelTextStyle!.resolve(const {})!;

          expect(on.fontWeight, FontWeight.w700);
          expect(off.fontWeight, FontWeight.w600);
          expect(on.color, scheme.onPrimaryContainer);
          expect(off.color, scheme.onSurfaceVariant);
          expect(
            bar.iconTheme!.resolve(_selected)!.color,
            scheme.onPrimaryContainer,
          );
          expect(
            bar.iconTheme!.resolve(const {})!.color,
            scheme.onSurfaceVariant,
          );
        });

        test('labels are never smaller than 12px', () {
          expect(
            bar.labelTextStyle!.resolve(const {})!.fontSize,
            greaterThanOrEqualTo(12),
          );
        });

        test('labels and icons are readable on their surfaces', () {
          expect(
            _contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrast(scheme.onSurfaceVariant, bar.backgroundColor!),
            greaterThanOrEqualTo(4.5),
          );
        });
      });

      group('tabs', () {
        final tabs = theme.tabBarTheme;

        test('the selected tab is a primary pill', () {
          expect(tabs.indicatorSize, TabBarIndicatorSize.tab);
          expect((tabs.indicator! as BoxDecoration).color, scheme.primary);
          expect(
            (tabs.indicator! as BoxDecoration).borderRadius,
            BorderRadius.circular(AppRadius.pill),
          );
          expect(tabs.dividerHeight, 0);
        });

        test('labels read on the pill and on the page', () {
          expect(tabs.labelColor, scheme.onPrimary);
          expect(tabs.unselectedLabelColor, scheme.onSurface);
          expect(
            _contrast(tabs.labelColor!, scheme.primary),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrast(tabs.unselectedLabelColor!, scheme.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(tabs.labelStyle!.fontSize, greaterThanOrEqualTo(12));
        });

        test('labels are weight 600 whether selected or not', () {
          expect(tabs.labelStyle!.fontWeight, FontWeight.w600);
          expect(tabs.unselectedLabelStyle!.fontWeight, FontWeight.w600);
        });

        test('focus is stronger than hover', () {
          final focus = tabs.overlayColor!.resolve(_focused)!;
          final hover = tabs.overlayColor!.resolve(const {})!;

          expect(focus.a, greaterThan(hover.a));
        });
      });

      group('chips', () {
        final chip = theme.chipTheme;

        test('are pills with a checkmark when selected', () {
          expect(chip.shape, isA<StadiumBorder>());
          expect(chip.showCheckmark, isTrue);
          expect(chip.selectedColor, scheme.primary);
          expect(chip.checkmarkColor, scheme.onPrimary);
        });

        test('labels read in every state', () {
          final states = {
            'selected': (_selected, scheme.primary),
            'resting': (const <WidgetState>{}, chip.backgroundColor!),
            'disabled': (_disabled, chip.disabledColor!),
          };

          for (final state in states.entries) {
            final style = chip.labelStyle! as WidgetStateTextStyle;
            final text = style.resolve(state.value.$1);
            expect(
              _contrast(text.color!, state.value.$2),
              greaterThanOrEqualTo(4.5),
              reason: state.key,
            );
            expect(text.fontSize, greaterThanOrEqualTo(12), reason: state.key);
          }
        });

        test('the selected label is bolder', () {
          final style = chip.labelStyle! as WidgetStateTextStyle;

          expect(
            style.resolve(_selected).fontWeight!.value,
            greaterThan(style.resolve(const {}).fontWeight!.value),
          );
        });
      });

      group('surfaces', () {
        test('sheets round their top corners and show a drag handle', () {
          final sheet = theme.bottomSheetTheme;

          expect(sheet.showDragHandle, isTrue);
          expect(sheet.dragHandleSize, const Size(40, 4));
          expect(sheet.dragHandleColor, scheme.outline);
          expect(sheet.backgroundColor, scheme.surfaceContainerLow);
          expect(sheet.modalBackgroundColor, scheme.surfaceContainerLow);
          expect(
            (sheet.shape! as RoundedRectangleBorder).borderRadius,
            const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
          );
        });

        test('dialogs, menus and snack bars use their own radii', () {
          expect(
            (theme.dialogTheme.shape! as RoundedRectangleBorder).borderRadius,
            BorderRadius.circular(AppRadius.hero),
          );
          expect(
            (theme.popupMenuTheme.shape! as RoundedRectangleBorder)
                .borderRadius,
            BorderRadius.circular(AppRadius.menu),
          );
          expect(
            (theme.snackBarTheme.shape! as RoundedRectangleBorder).borderRadius,
            BorderRadius.circular(AppRadius.button),
          );
          expect(theme.snackBarTheme.behavior, SnackBarBehavior.floating);
        });

        test('menus and dialogs are raised cards with a soft shadow', () {
          expect(theme.popupMenuTheme.color, scheme.surfaceContainerLow);
          expect(theme.dialogTheme.backgroundColor, scheme.surfaceContainerLow);
          expect(theme.popupMenuTheme.elevation, greaterThan(0));
          expect(theme.dialogTheme.elevation, greaterThan(0));
          expect(theme.popupMenuTheme.shadowColor!.a, lessThan(1));
          expect(theme.dialogTheme.shadowColor!.a, lessThan(1));
        });

        test('snack bars invert the page colours and read at AA', () {
          final bar = theme.snackBarTheme;

          expect(bar.backgroundColor, scheme.inverseSurface);
          expect(bar.contentTextStyle!.color, scheme.onInverseSurface);
          expect(bar.actionTextColor, scheme.inversePrimary);
          expect(bar.contentTextStyle!.fontSize, greaterThanOrEqualTo(12));
          expect(
            _contrast(bar.contentTextStyle!.color!, bar.backgroundColor!),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrast(bar.actionTextColor!, bar.backgroundColor!),
            greaterThanOrEqualTo(4.5),
          );
        });

        test('nothing is tinted by surface elevation', () {
          expect(theme.bottomSheetTheme.surfaceTintColor, Colors.transparent);
          expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);
          expect(theme.popupMenuTheme.surfaceTintColor, Colors.transparent);
          expect(theme.cardTheme.surfaceTintColor, Colors.transparent);
        });

        test('inputs are 52px tonal pills with no outline', () {
          final input = theme.inputDecorationTheme;

          expect(input.filled, isTrue);
          expect(input.fillColor, scheme.surfaceContainer);
          expect(input.constraints!.minHeight, 52);
          expect(
            (input.border! as OutlineInputBorder).borderRadius,
            BorderRadius.circular(AppRadius.pill),
          );
          expect(
            (input.border! as OutlineInputBorder).borderSide,
            BorderSide.none,
          );
        });

        test('input text and hints read on the field', () {
          final fill = theme.inputDecorationTheme.fillColor!;

          expect(_contrast(scheme.onSurface, fill), greaterThanOrEqualTo(7));
          expect(
            _contrast(theme.inputDecorationTheme.hintStyle!.color!, fill),
            greaterThanOrEqualTo(4.5),
          );
        });
      });

      group('page chrome', () {
        test('the app bar is flat, 64px and left aligned', () {
          final bar = theme.appBarTheme;

          expect(bar.toolbarHeight, 64);
          expect(bar.centerTitle, isFalse);
          expect(bar.elevation, 0);
          expect(bar.scrolledUnderElevation, 0);
          expect(bar.backgroundColor, scheme.surface);
          expect(bar.foregroundColor, scheme.onSurface);
          expect(bar.titleTextStyle!.fontWeight, FontWeight.w700);
        });

        test('progress bars are 10px, fully rounded, on a tonal track', () {
          final progress = theme.progressIndicatorTheme;

          expect(progress.color, scheme.primary);
          expect(progress.linearMinHeight, 10);
          expect(progress.linearTrackColor, scheme.surfaceContainer);
          expect(progress.borderRadius, BorderRadius.circular(AppRadius.pill));
          expect(progress.stopIndicatorRadius, 0);
        });

        test('the progress fill clears 3:1 on the track and on the card', () {
          final progress = theme.progressIndicatorTheme;

          expect(
            _contrast(progress.color!, progress.linearTrackColor!),
            greaterThanOrEqualTo(3),
          );
          expect(
            _contrast(progress.color!, scheme.surfaceContainerLow),
            greaterThanOrEqualTo(3),
          );
        });

        test('switches are accent when on and keep a 3:1 edge when off', () {
          final toggle = theme.switchTheme;

          expect(toggle.trackColor!.resolve(_selected), scheme.primary);
          expect(
            toggle.trackColor!.resolve(const {}),
            scheme.surfaceContainerHigh,
          );
          expect(toggle.trackOutlineColor!.resolve(const {}), scheme.outline);
          expect(
            _contrast(
              toggle.trackOutlineColor!.resolve(const {})!,
              scheme.surfaceContainerLow,
            ),
            greaterThanOrEqualTo(3),
          );
          expect(
            toggle.trackOutlineColor!.resolve(_selected),
            Colors.transparent,
          );
          expect(
            _contrast(scheme.primary, scheme.surfaceContainerLow),
            greaterThanOrEqualTo(3),
          );
        });

        test('primary buttons glow in the accent, flat when disabled', () {
          final style = theme.filledButtonTheme.style!;

          expect(style.elevation!.resolve(const {}), greaterThan(0));
          expect(style.elevation!.resolve(_disabled), 0);
          expect(
            style.shadowColor!.resolve(const {})!.toARGB32() & 0xFFFFFF,
            scheme.primary.toARGB32() & 0xFFFFFF,
          );
        });

        test('the page and dividers use the scheme', () {
          expect(theme.scaffoldBackgroundColor, scheme.surface);
          expect(theme.dividerTheme.color, scheme.outlineVariant);
          expect(theme.listTileTheme.iconColor, scheme.onSurfaceVariant);
        });

        test('is a Material 3 theme in the brand font', () {
          expect(theme.useMaterial3, isTrue);
          expect(
            theme.textTheme.bodyMedium!.fontFamily,
            contains('PlusJakartaSans'),
          );
        });
      });
    });
  }
}
