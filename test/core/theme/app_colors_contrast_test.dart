import 'package:animal/core/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG 2.2 contrast ratio between two opaque colours.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

typedef _Pair = (String name, Color foreground, Color background, double min);

const _text = 4.5;
const _enhancedText = 7.0;
const _nonText = 3.0;

/// Sky light's primary on its soft container (4.47:1), the weakest accent
/// text pair the app shipped with. No accent may do worse.
const _skyLightOnContainer = 4.45;

void main() {
  test('the contrast helper matches the WCAG reference values', () {
    expect(_contrast(Colors.black, Colors.white), closeTo(21, 0.001));
    expect(_contrast(Colors.white, Colors.white), closeTo(1, 0.001));
    // #767676 on white is the classic 4.54:1 AA threshold example.
    expect(
      _contrast(const Color(0xFF767676), Colors.white),
      closeTo(4.54, 0.01),
    );
  });

  for (final (name, scheme) in [
    ('light', AppColors.light),
    ('dark', AppColors.dark),
  ]) {
    group('$name scheme', () {
      final surfaces = <(String, Color)>[
        ('surface', scheme.surface),
        ('surfaceContainerLow', scheme.surfaceContainerLow),
        ('surfaceContainer', scheme.surfaceContainer),
        ('surfaceContainerHigh', scheme.surfaceContainerHigh),
      ];

      test('body text reads at AAA on every surface', () {
        for (final (surfaceName, surface) in surfaces) {
          expect(
            _contrast(scheme.onSurface, surface),
            greaterThanOrEqualTo(_enhancedText),
            reason: 'onSurface on $surfaceName',
          );
        }
      });

      test('secondary text reads at AA on every surface', () {
        for (final (surfaceName, surface) in surfaces) {
          expect(
            _contrast(scheme.onSurfaceVariant, surface),
            greaterThanOrEqualTo(_text),
            reason: 'onSurfaceVariant on $surfaceName',
          );
        }
      });

      test('accent text and filled controls read at AA', () {
        final pairs = <_Pair>[
          ('primary on surface', scheme.primary, scheme.surface, _text),
          (
            'primary on card',
            scheme.primary,
            scheme.surfaceContainerLow,
            _text,
          ),
          ('primary on tonal', scheme.primary, scheme.surfaceContainer, _text),
          ('onPrimary on primary', scheme.onPrimary, scheme.primary, _text),
          (
            'onPrimaryContainer on primaryContainer',
            scheme.onPrimaryContainer,
            scheme.primaryContainer,
            _enhancedText,
          ),
          (
            'onSecondary on secondary',
            scheme.onSecondary,
            scheme.secondary,
            _text,
          ),
          (
            'onSecondaryContainer on secondaryContainer',
            scheme.onSecondaryContainer,
            scheme.secondaryContainer,
            _enhancedText,
          ),
          ('onTertiary on tertiary', scheme.onTertiary, scheme.tertiary, _text),
          (
            'onTertiaryContainer on tertiaryContainer',
            scheme.onTertiaryContainer,
            scheme.tertiaryContainer,
            _enhancedText,
          ),
          ('onError on error', scheme.onError, scheme.error, _text),
          (
            'onErrorContainer on errorContainer',
            scheme.onErrorContainer,
            scheme.errorContainer,
            _enhancedText,
          ),
          ('error text on surface', scheme.error, scheme.surface, _text),
          (
            'onInverseSurface on inverseSurface',
            scheme.onInverseSurface,
            scheme.inverseSurface,
            _text,
          ),
          (
            'inversePrimary on inverseSurface',
            scheme.inversePrimary,
            scheme.inverseSurface,
            _nonText,
          ),
        ];

        for (final (label, foreground, background, min) in pairs) {
          expect(
            _contrast(foreground, background),
            greaterThanOrEqualTo(min),
            reason: label,
          );
        }
      });

      test('control edges and focus colours clear 3:1 on the card', () {
        for (final (label, color) in [
          ('outline', scheme.outline),
          ('primary', scheme.primary),
          ('error', scheme.error),
          ('secondary (chart bars)', scheme.secondary),
        ]) {
          expect(
            _contrast(color, scheme.surfaceContainerLow),
            greaterThanOrEqualTo(_nonText),
            reason: label,
          );
        }
        expect(
          _contrast(scheme.outline, scheme.surface),
          greaterThanOrEqualTo(_nonText),
          reason: 'outline on the page background',
        );
        expect(
          _contrast(scheme.outline, scheme.surfaceContainer),
          greaterThanOrEqualTo(_nonText),
          reason: 'outline on the tonal fill',
        );
      });

      test('the Sky accent reads as text on the page, card and tonal fill', () {
        for (final (surfaceName, surface) in surfaces.take(3)) {
          expect(
            _contrast(scheme.primary, surface),
            greaterThanOrEqualTo(_text),
            reason: 'primary on $surfaceName',
          );
        }
      });

      test(
        'the Sky accent still clears 3:1 as a mark on its soft container',
        () {
          expect(
            _contrast(scheme.primary, scheme.primaryContainer),
            greaterThanOrEqualTo(_nonText),
          );
        },
      );

      test('the accent label and the soft pair read on their fills', () {
        expect(
          _contrast(scheme.onPrimary, scheme.primary),
          greaterThanOrEqualTo(_text),
        );
        expect(
          _contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
          greaterThanOrEqualTo(_enhancedText),
        );
        expect(
          _contrast(scheme.onSurface, scheme.primaryContainer),
          greaterThanOrEqualTo(_enhancedText),
        );
        expect(
          _contrast(scheme.onSurfaceVariant, scheme.primaryContainer),
          greaterThanOrEqualTo(_text),
        );
      });

      test('error text reads on the page, card and tonal fill', () {
        for (final (surfaceName, surface) in surfaces.take(3)) {
          expect(
            _contrast(scheme.error, surface),
            greaterThanOrEqualTo(_text),
            reason: 'error on $surfaceName',
          );
        }
      });

      test('the snackbar action reads as text on the inverse surface', () {
        expect(
          _contrast(scheme.inversePrimary, scheme.inverseSurface),
          greaterThanOrEqualTo(_text),
        );
      });

      test('the neutral ladder steps from page to card to tonal to high', () {
        final steps = [
          scheme.surface,
          scheme.surfaceContainerLow,
          scheme.surfaceContainer,
          scheme.surfaceContainerHigh,
          scheme.surfaceContainerHighest,
        ];

        expect(steps.toSet(), hasLength(steps.length));
        expect(scheme.surfaceBright, scheme.surfaceContainerLow);
        expect(scheme.surfaceContainerLowest, scheme.surfaceContainerLow);
        expect(scheme.secondaryContainer, scheme.surfaceContainer);
      });

      test('the accent is Sky, not the retired indigo', () {
        final hsl = HSLColor.fromColor(scheme.primary);

        expect(hsl.hue, inInclusiveRange(200, 225));
      });
    });
  }

  test('light neutrals are warm cream, dark neutrals are midnight', () {
    final cream = HSLColor.fromColor(AppColors.light.surface);
    final midnight = HSLColor.fromColor(AppColors.dark.surface);

    expect(cream.hue, inInclusiveRange(15, 45));
    expect(cream.lightness, greaterThan(0.9));
    expect(midnight.hue, inInclusiveRange(210, 240));
    expect(midnight.lightness, lessThan(0.15));
  });

  for (final (name, status, scheme) in [
    ('light', AppColors.lightStatus, AppColors.light),
    ('dark', AppColors.darkStatus, AppColors.dark),
  ]) {
    group('$name status colours', () {
      test('every tonal chip pair reads at AAA', () {
        final pairs = <(String, Color, Color)>[
          ('airing', status.onAiringContainer, status.airingContainer),
          ('finished', status.onFinishedContainer, status.finishedContainer),
          ('upcoming', status.onUpcomingContainer, status.upcomingContainer),
          ('dropped', status.onDroppedContainer, status.droppedContainer),
          ('plan', status.onPlanContainer, status.planContainer),
        ];

        for (final (label, foreground, background) in pairs) {
          expect(
            _contrast(foreground, background),
            greaterThanOrEqualTo(_enhancedText),
            reason: label,
          );
        }
      });

      test('solid marks clear 3:1 on the tonal fill and the page', () {
        for (final (label, color) in [
          ('watching', status.listWatching),
          ('completed', status.listCompleted),
          ('on hold', status.listOnHold),
          ('dropped', status.listDropped),
          ('plan to watch', status.listPlanToWatch),
          ('star', status.star),
          ('neutral chart mark', status.mark),
        ]) {
          expect(
            _contrast(color, scheme.surfaceContainer),
            greaterThanOrEqualTo(_nonText),
            reason: '$label on the tonal fill',
          );
          expect(
            _contrast(color, scheme.surface),
            greaterThanOrEqualTo(_nonText),
            reason: '$label on the page',
          );
        }
      });

      test('the neutral chart mark clears 3:1 on the card', () {
        expect(
          _contrast(status.mark, scheme.surfaceContainerLow),
          greaterThanOrEqualTo(_nonText),
        );
      });

      test('the star reads as text on the card and the tonal fill', () {
        expect(
          _contrast(status.star, scheme.surfaceContainerLow),
          greaterThanOrEqualTo(_text),
        );
        expect(
          _contrast(status.star, scheme.surfaceContainer),
          greaterThanOrEqualTo(_text),
        );
      });

      test('solid marks and the star clear 3:1 on the card', () {
        for (final (label, color) in [
          ('watching', status.listWatching),
          ('completed', status.listCompleted),
          ('on hold', status.listOnHold),
          ('dropped', status.listDropped),
          ('plan to watch', status.listPlanToWatch),
          ('star', status.star),
        ]) {
          expect(
            _contrast(color, scheme.surfaceContainerLow),
            greaterThanOrEqualTo(_nonText),
            reason: label,
          );
        }
      });

      test('the five list marks are all different colours', () {
        final marks = {
          status.listWatching,
          status.listCompleted,
          status.listOnHold,
          status.listDropped,
          status.listPlanToWatch,
        };

        expect(marks, hasLength(5));
      });
    });
  }

  group('chart palettes', () {
    test('keep five distinct colours in a fixed order', () {
      for (final palette in [
        AppColors.chartPalette,
        AppColors.chartPaletteDark,
      ]) {
        expect(palette, hasLength(5));
        expect(palette.toSet(), hasLength(5));
      }
    });

    test('each colour clears 3:1 on the card of its own theme', () {
      for (final color in AppColors.chartPalette) {
        expect(
          _contrast(color, AppColors.light.surfaceContainerLow),
          greaterThanOrEqualTo(_nonText),
          reason: '$color on the light card',
        );
      }
      for (final color in AppColors.chartPaletteDark) {
        expect(
          _contrast(color, AppColors.dark.surfaceContainerLow),
          greaterThanOrEqualTo(_nonText),
          reason: '$color on the dark card',
        );
      }
    });

    test('each colour also clears 3:1 on the tonal fill of its theme', () {
      for (final color in AppColors.chartPalette) {
        expect(
          _contrast(color, AppColors.light.surfaceContainer),
          greaterThanOrEqualTo(_nonText),
          reason: '$color on the light tonal fill',
        );
      }
      for (final color in AppColors.chartPaletteDark) {
        expect(
          _contrast(color, AppColors.dark.surfaceContainer),
          greaterThanOrEqualTo(_nonText),
          reason: '$color on the dark tonal fill',
        );
      }
    });

    test('keep the order completed, watching, on hold, dropped, plan', () {
      expect(AppColors.chartPalette, [
        AppColors.lightStatus.listCompleted,
        AppColors.lightStatus.listWatching,
        AppColors.lightStatus.listOnHold,
        AppColors.lightStatus.listDropped,
        AppColors.lightStatus.listPlanToWatch,
      ]);
      expect(AppColors.chartPaletteDark, [
        AppColors.darkStatus.listCompleted,
        AppColors.darkStatus.listWatching,
        AppColors.darkStatus.listOnHold,
        AppColors.darkStatus.listDropped,
        AppColors.darkStatus.listPlanToWatch,
      ]);
    });

    test('match the list status marks they stand for', () {
      expect(
        AppColors.chartPalette.toSet(),
        containsAll({
          AppColors.lightStatus.listWatching,
          AppColors.lightStatus.listCompleted,
          AppColors.lightStatus.listOnHold,
          AppColors.lightStatus.listDropped,
          AppColors.lightStatus.listPlanToWatch,
        }),
      );
      expect(
        AppColors.chartPaletteDark.toSet(),
        containsAll({
          AppColors.darkStatus.listWatching,
          AppColors.darkStatus.listCompleted,
          AppColors.darkStatus.listOnHold,
          AppColors.darkStatus.listDropped,
          AppColors.darkStatus.listPlanToWatch,
        }),
      );
    });
  });

  group('accent presets', () {
    test('offer Sky, Rose, Apricot and Sage in that order, Sky first', () {
      expect(AccentPreset.values, [
        AccentPreset.sky,
        AccentPreset.rose,
        AccentPreset.apricot,
        AccentPreset.sage,
      ]);
      expect(
        [for (final accent in AccentPreset.values) accent.label],
        ['Sky', 'Rose', 'Apricot', 'Sage'],
      );
    });

    test('Sky is the scheme the app has always had', () {
      expect(
        AppColors.schemeFor(AccentPreset.sky, Brightness.light),
        AppColors.light,
      );
      expect(
        AppColors.schemeFor(AccentPreset.sky, Brightness.dark),
        AppColors.dark,
      );
    });

    test('colorsFor picks the set of the brightness', () {
      for (final accent in AccentPreset.values) {
        expect(accent.colorsFor(Brightness.light), same(accent.light));
        expect(accent.colorsFor(Brightness.dark), same(accent.dark));
      }
    });

    test('every accent has its own primary in each brightness', () {
      for (final brightness in Brightness.values) {
        final primaries = {
          for (final accent in AccentPreset.values)
            accent.colorsFor(brightness).primary,
        };

        expect(primaries, hasLength(AccentPreset.values.length));
      }
    });

    test('the four hues stay at least 40 degrees apart', () {
      for (final brightness in Brightness.values) {
        final hues = [
          for (final accent in AccentPreset.values)
            HSLColor.fromColor(accent.colorsFor(brightness).primary).hue,
        ];
        for (var i = 0; i < hues.length; i++) {
          for (var j = i + 1; j < hues.length; j++) {
            final gap = (hues[i] - hues[j]).abs();
            expect(
              gap > 180 ? 360 - gap : gap,
              greaterThanOrEqualTo(40),
              reason:
                  '${AccentPreset.values[i].label} and '
                  '${AccentPreset.values[j].label} in ${brightness.name}',
            );
          }
        }
      }
    });

    for (final accent in AccentPreset.values) {
      for (final brightness in Brightness.values) {
        final name = '${accent.label} ${brightness.name}';
        final scheme = AppColors.schemeFor(accent, brightness);

        group(name, () {
          final surfaces = <(String, Color)>[
            ('surface', scheme.surface),
            ('surfaceContainerLow', scheme.surfaceContainerLow),
            ('surfaceContainer', scheme.surfaceContainer),
          ];

          test('only the primary family differs from the Sky scheme', () {
            final sky = brightness == Brightness.dark
                ? AppColors.dark
                : AppColors.light;
            final colors = accent.colorsFor(brightness);

            expect(scheme.primary, colors.primary);
            expect(scheme.onPrimary, colors.onPrimary);
            expect(scheme.primaryContainer, colors.container);
            expect(scheme.onPrimaryContainer, colors.onContainer);
            expect(scheme.surfaceTint, colors.primary);
            expect(scheme.inversePrimary, colors.container);
            expect(
              scheme.copyWith(
                primary: sky.primary,
                onPrimary: sky.onPrimary,
                primaryContainer: sky.primaryContainer,
                onPrimaryContainer: sky.onPrimaryContainer,
                surfaceTint: sky.surfaceTint,
                inversePrimary: sky.inversePrimary,
              ),
              sky,
            );
          });

          test('the accent reads as text on the page, card and tonal fill', () {
            for (final (surfaceName, surface) in surfaces) {
              expect(
                _contrast(scheme.primary, surface),
                greaterThanOrEqualTo(_text),
                reason: 'primary on $surfaceName',
              );
            }
          });

          test('the accent label reads on the accent fill', () {
            expect(
              _contrast(scheme.onPrimary, scheme.primary),
              greaterThanOrEqualTo(_text),
            );
          });

          test(
            'the soft pair reads at AAA and keeps the page text legible',
            () {
              expect(
                _contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
                greaterThanOrEqualTo(_enhancedText),
              );
              expect(
                _contrast(scheme.onSurface, scheme.primaryContainer),
                greaterThanOrEqualTo(_enhancedText),
              );
              expect(
                _contrast(scheme.onSurfaceVariant, scheme.primaryContainer),
                greaterThanOrEqualTo(_text),
              );
            },
          );

          test('the accent as text on its soft container is no worse than Sky '
              'light, the weakest pair the app shipped with', () {
            expect(
              _contrast(scheme.primary, scheme.primaryContainer),
              greaterThanOrEqualTo(_skyLightOnContainer),
            );
          });

          test(
            'focus rings and swatches clear 3:1 on the card and the page',
            () {
              expect(
                _contrast(scheme.primary, scheme.surfaceContainerLow),
                greaterThanOrEqualTo(_nonText),
              );
              expect(
                _contrast(scheme.primary, scheme.surface),
                greaterThanOrEqualTo(_nonText),
              );
              expect(
                _contrast(scheme.primaryContainer, scheme.primary),
                greaterThanOrEqualTo(_nonText),
                reason: 'the focus ring of a filled button on its fill',
              );
              expect(
                _contrast(scheme.onSurface, scheme.surfaceContainerLow),
                greaterThanOrEqualTo(_nonText),
                reason: 'the ring around the selected swatch',
              );
            },
          );

          test('the snackbar action reads on the inverse surface', () {
            expect(
              _contrast(scheme.inversePrimary, scheme.inverseSurface),
              greaterThanOrEqualTo(_text),
            );
          });
        });
      }
    }
  });

  group('pure black dark scheme', () {
    ColorScheme amoled(AccentPreset accent) =>
        AppColors.schemeFor(accent, Brightness.dark, amoled: true);

    test('the page is #000000 and the steps climb in tone', () {
      final scheme = amoled(AccentPreset.sky);
      final steps = [
        scheme.surface,
        scheme.surfaceContainerLow,
        scheme.surfaceContainer,
        scheme.surfaceContainerHigh,
        scheme.surfaceContainerHighest,
      ];

      expect(scheme.surface, const Color(0xFF000000));
      for (var i = 0; i < steps.length - 1; i++) {
        final ratio = _contrast(steps[i], steps[i + 1]);
        expect(
          steps[i + 1].computeLuminance(),
          greaterThan(steps[i].computeLuminance()),
        );
        expect(ratio, inInclusiveRange(1.08, 1.25), reason: 'step $i');
      }
    });

    test('every surface is darker than its dark counterpart', () {
      final scheme = amoled(AccentPreset.sky);
      final pairs = <(String, Color, Color)>[
        ('surface', scheme.surface, AppColors.dark.surface),
        (
          'card',
          scheme.surfaceContainerLow,
          AppColors.dark.surfaceContainerLow,
        ),
        ('tonal', scheme.surfaceContainer, AppColors.dark.surfaceContainer),
        (
          'high',
          scheme.surfaceContainerHigh,
          AppColors.dark.surfaceContainerHigh,
        ),
        (
          'highest',
          scheme.surfaceContainerHighest,
          AppColors.dark.surfaceContainerHighest,
        ),
      ];

      for (final (label, black, dark) in pairs) {
        expect(
          black.computeLuminance(),
          lessThan(dark.computeLuminance()),
          reason: label,
        );
      }
    });

    test('keeps the ladder aliases of the dark scheme', () {
      final scheme = amoled(AccentPreset.sky);

      expect(scheme.surfaceBright, scheme.surfaceContainerLow);
      expect(scheme.surfaceContainerLowest, scheme.surfaceContainerLow);
      expect(scheme.secondaryContainer, scheme.surfaceContainer);
      expect(scheme.surfaceDim, scheme.surface);
    });

    test('the hairline stays subtle: lighter than the card, below the high '
        'step', () {
      final scheme = amoled(AccentPreset.sky);

      expect(
        _contrast(scheme.outlineVariant, scheme.surfaceContainerLow),
        inInclusiveRange(1.1, 1.3),
      );
      expect(
        scheme.outlineVariant.computeLuminance(),
        lessThan(scheme.surfaceContainerHigh.computeLuminance()),
      );
    });

    test('only the surfaces, the tonal container and the hairline change', () {
      final scheme = amoled(AccentPreset.sky);

      expect(
        scheme.copyWith(
          surface: AppColors.dark.surface,
          surfaceDim: AppColors.dark.surfaceDim,
          surfaceBright: AppColors.dark.surfaceBright,
          surfaceContainerLowest: AppColors.dark.surfaceContainerLowest,
          surfaceContainerLow: AppColors.dark.surfaceContainerLow,
          surfaceContainer: AppColors.dark.surfaceContainer,
          surfaceContainerHigh: AppColors.dark.surfaceContainerHigh,
          surfaceContainerHighest: AppColors.dark.surfaceContainerHighest,
          secondaryContainer: AppColors.dark.secondaryContainer,
          outlineVariant: AppColors.dark.outlineVariant,
        ),
        AppColors.dark,
      );
      expect(AppColors.darkAmoled, scheme);
    });

    test('the light scheme and the default dark scheme are untouched', () {
      for (final accent in AccentPreset.values) {
        expect(
          AppColors.schemeFor(accent, Brightness.light, amoled: true),
          AppColors.schemeFor(accent, Brightness.light),
          reason: '${accent.label} light',
        );
        expect(
          AppColors.schemeFor(accent, Brightness.dark),
          isNot(amoled(accent)),
          reason: '${accent.label} dark',
        );
      }
      expect(
        AppColors.schemeFor(AccentPreset.sky, Brightness.dark),
        AppColors.dark,
      );
    });

    for (final accent in AccentPreset.values) {
      group(accent.label, () {
        final scheme = amoled(accent);
        final colors = accent.colorsFor(Brightness.dark);
        final surfaces = <(String, Color)>[
          ('page', scheme.surface),
          ('card', scheme.surfaceContainerLow),
          ('tonal fill', scheme.surfaceContainer),
          ('high fill', scheme.surfaceContainerHigh),
        ];

        test('keeps its own primary family', () {
          expect(scheme.primary, colors.primary);
          expect(scheme.onPrimary, colors.onPrimary);
          expect(scheme.primaryContainer, colors.container);
          expect(scheme.onPrimaryContainer, colors.onContainer);
          expect(scheme.surfaceTint, colors.primary);
          expect(scheme.inversePrimary, colors.container);
        });

        test('page text reads at AAA and secondary text at AA', () {
          for (final (name, surface) in [
            ...surfaces,
            ('highest fill', scheme.surfaceContainerHighest),
          ]) {
            expect(
              _contrast(scheme.onSurface, surface),
              greaterThanOrEqualTo(_enhancedText),
              reason: 'onSurface on $name',
            );
            expect(
              _contrast(scheme.onSurfaceVariant, surface),
              greaterThanOrEqualTo(_text),
              reason: 'onSurfaceVariant on $name',
            );
          }
        });

        test('the accent and error read as text on every surface', () {
          for (final (name, surface) in surfaces) {
            expect(
              _contrast(scheme.primary, surface),
              greaterThanOrEqualTo(_text),
              reason: 'primary on $name',
            );
            expect(
              _contrast(scheme.error, surface),
              greaterThanOrEqualTo(_text),
              reason: 'error on $name',
            );
          }
        });

        test('the accent pairs keep their ratios', () {
          expect(
            _contrast(scheme.onPrimary, scheme.primary),
            greaterThanOrEqualTo(_text),
          );
          expect(
            _contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
            greaterThanOrEqualTo(_enhancedText),
          );
          expect(
            _contrast(scheme.onSurface, scheme.primaryContainer),
            greaterThanOrEqualTo(_enhancedText),
          );
          expect(
            _contrast(scheme.onSurfaceVariant, scheme.primaryContainer),
            greaterThanOrEqualTo(_text),
          );
          expect(
            _contrast(scheme.inversePrimary, scheme.inverseSurface),
            greaterThanOrEqualTo(_text),
          );
        });

        test('focus rings, edges and chart bars clear 3:1', () {
          for (final (name, surface) in surfaces) {
            for (final (label, color) in [
              ('outline', scheme.outline),
              ('primary ring', scheme.primary),
              ('swatch ring', scheme.onSurface),
              ('secondary', scheme.secondary),
            ]) {
              expect(
                _contrast(color, surface),
                greaterThanOrEqualTo(_nonText),
                reason: '$label on $name',
              );
            }
          }
          expect(
            _contrast(scheme.primaryContainer, scheme.primary),
            greaterThanOrEqualTo(_nonText),
            reason: 'the focus ring of a filled button on its fill',
          );
        });

        test(
          'the status marks and chart colours clear 3:1 on every surface',
          () {
            const status = AppColors.darkStatus;
            for (final (name, surface) in surfaces) {
              for (final (label, color) in [
                ('watching', status.listWatching),
                ('completed', status.listCompleted),
                ('on hold', status.listOnHold),
                ('dropped', status.listDropped),
                ('plan to watch', status.listPlanToWatch),
                ('star', status.star),
                ('neutral chart mark', status.mark),
                for (final color in AppColors.chartPaletteDark)
                  ('chart palette', color),
              ]) {
                expect(
                  _contrast(color, surface),
                  greaterThanOrEqualTo(_nonText),
                  reason: '$label on $name',
                );
              }
            }
          },
        );

        test('the star reads as text on the card and the tonal fill', () {
          for (final surface in [
            scheme.surfaceContainerLow,
            scheme.surfaceContainer,
          ]) {
            expect(
              _contrast(AppColors.darkStatus.star, surface),
              greaterThanOrEqualTo(_text),
            );
          }
        });

        test('the tonal chip pairs stay legible and apart from the card', () {
          const status = AppColors.darkStatus;
          for (final (label, foreground, background) in [
            ('airing', status.onAiringContainer, status.airingContainer),
            ('finished', status.onFinishedContainer, status.finishedContainer),
            ('upcoming', status.onUpcomingContainer, status.upcomingContainer),
            ('dropped', status.onDroppedContainer, status.droppedContainer),
            ('plan', status.onPlanContainer, status.planContainer),
          ]) {
            expect(
              _contrast(foreground, background),
              greaterThanOrEqualTo(_enhancedText),
              reason: label,
            );
            expect(
              background.computeLuminance(),
              greaterThan(scheme.surfaceContainerLow.computeLuminance()),
              reason: '$label chip is lighter than the card',
            );
          }
        });
      });
    }
  });

  group('overlays on imagery', () {
    test('white controls read at AAA on the scrim over a white cover', () {
      final scrim = Color.alphaBlend(AppColors.overlayDarker, Colors.white);

      expect(
        _contrast(AppColors.iconLight, scrim),
        greaterThanOrEqualTo(_enhancedText),
      );
    });

    test('white controls read at AAA on the scrim over a black cover', () {
      final scrim = Color.alphaBlend(AppColors.overlayDarker, Colors.black);

      expect(
        _contrast(AppColors.iconLight, scrim),
        greaterThanOrEqualTo(_enhancedText),
      );
    });

    test('the barrier and the scrim are neutral midnight, not purple', () {
      expect(AppColors.overlayDarker, const Color(0xB80C0D12));
      expect(AppColors.barrier, const Color(0xF00C0D12));
      for (final color in [AppColors.overlayDarker, AppColors.barrier]) {
        expect(color.toARGB32() & 0xFFFFFF, 0x0C0D12);
        expect(color.b * 255, lessThan(20), reason: 'no purple tint');
      }
      expect(AppColors.overlayDarker.a, closeTo(0.72, 0.005));
      expect(AppColors.barrier.a, closeTo(0.94, 0.005));
    });

    test('the viewer whites are 72, 10 and 18 percent and the dashes 35', () {
      expect(AppColors.iconMuted, const Color(0xB8FFFFFF));
      expect(AppColors.iconMuted.a, closeTo(0.72, 0.005));
      expect(AppColors.scrimTile.a, closeTo(0.10, 0.005));
      expect(AppColors.scrimTrack.a, closeTo(0.18, 0.005));
      expect(AppColors.scrimDash.a, closeTo(0.35, 0.005));
      for (final color in [
        AppColors.iconMuted,
        AppColors.scrimTile,
        AppColors.scrimTrack,
        AppColors.scrimDash,
      ]) {
        expect(color.toARGB32() & 0xFFFFFF, 0xFFFFFF);
      }
    });

    for (final (page, pageName) in [
      (Colors.white, 'white'),
      (Colors.black, 'black'),
    ]) {
      group('on the barrier over a $pageName page', () {
        final barrier = Color.alphaBlend(AppColors.barrier, page);

        test('the muted white of hints and messages reads at AAA', () {
          expect(
            _contrast(Color.alphaBlend(AppColors.iconMuted, barrier), barrier),
            greaterThanOrEqualTo(_enhancedText),
          );
        });

        test('white reads at AAA on the counter pill and the message tile', () {
          final pill = Color.alphaBlend(AppColors.overlayDarker, barrier);
          final tile = Color.alphaBlend(AppColors.scrimTile, barrier);

          expect(
            _contrast(AppColors.iconLight, pill),
            greaterThanOrEqualTo(_enhancedText),
          );
          expect(
            _contrast(AppColors.iconLight, tile),
            greaterThanOrEqualTo(_enhancedText),
          );
        });

        test('the muted icon of a failed thumbnail reads at AAA', () {
          final tile = Color.alphaBlend(AppColors.scrimTile, barrier);

          expect(
            _contrast(Color.alphaBlend(AppColors.iconMuted, tile), tile),
            greaterThanOrEqualTo(_enhancedText),
          );
        });

        test('the dashed outline of a failed thumbnail holds 3:1', () {
          expect(
            _contrast(Color.alphaBlend(AppColors.scrimDash, barrier), barrier),
            greaterThanOrEqualTo(_nonText),
          );
        });

        test(
          'the accent ring and the spinner arc hold 3:1 for every accent',
          () {
            for (final accent in AccentPreset.values) {
              for (final brightness in Brightness.values) {
                final scheme = AppColors.schemeFor(accent, brightness);

                expect(
                  _contrast(AppColors.primaryOnBarrier(scheme), barrier),
                  greaterThanOrEqualTo(_nonText),
                  reason: '${accent.label} ${brightness.name}',
                );
              }
            }
          },
        );
      });
    }

    test('a light theme borrows the dark primary of the same accent', () {
      for (final accent in AccentPreset.values) {
        final light = AppColors.schemeFor(accent, Brightness.light);
        final dark = AppColors.schemeFor(accent, Brightness.dark);

        expect(AppColors.primaryOnBarrier(dark), accent.dark.primary);
        expect(AppColors.primaryOnBarrier(light), accent.dark.primary);
      }
    });

    test('a scheme that is not one of the accents keeps its own primary', () {
      final custom = AppColors.light.copyWith(primary: const Color(0xFF123456));

      expect(AppColors.primaryOnBarrier(custom), const Color(0xFF123456));
    });

    test(
      'the brand mark keeps its white glyph visible at both gradient ends',
      () {
        for (final end in AppColors.brandGradient) {
          expect(
            _contrast(AppColors.markGlyph, end),
            greaterThanOrEqualTo(_nonText),
            reason: '$end',
          );
        }
        expect(
          _contrast(AppColors.markGlyph, AppColors.brandGradient.first),
          greaterThanOrEqualTo(3.9),
        );
        expect(
          _contrast(AppColors.markGlyph, AppColors.brandGradient.last),
          greaterThanOrEqualTo(8),
        );
      },
    );

    test('the brand tile is Sky and the end node is amber', () {
      final start = HSLColor.fromColor(AppColors.brandGradient.first);
      final end = HSLColor.fromColor(AppColors.brandGradient.last);
      final accent = HSLColor.fromColor(AppColors.markAccent);

      expect(start.hue, inInclusiveRange(200, 225));
      expect(end.hue, inInclusiveRange(200, 225));
      expect(accent.hue, inInclusiveRange(35, 50));
      expect(AppColors.markGlyph, const Color(0xFFFFFFFF));
    });

    test('the amber node holds 3:1 on the darker half of the tile', () {
      expect(
        _contrast(AppColors.markAccent, AppColors.brandGradient.last),
        greaterThanOrEqualTo(_nonText),
      );
    });
  });

  group('the snack bar is the page with its colours inverted', () {
    for (final (name, scheme) in [
      ('light', AppColors.light),
      ('dark', AppColors.dark),
    ]) {
      test('$name: the ink is the fill and the page colour the text', () {
        expect(scheme.inverseSurface, scheme.onSurface);
        expect(scheme.onInverseSurface, scheme.surface);
      });
    }

    for (final accent in AccentPreset.values) {
      for (final (label, brightness, amoled) in [
        ('light', Brightness.light, false),
        ('dark', Brightness.dark, false),
        ('pure black', Brightness.dark, true),
      ]) {
        test('${accent.label} $label: message, action and close icon read', () {
          final scheme = AppColors.schemeFor(
            accent,
            brightness,
            amoled: amoled,
          );

          expect(scheme.inverseSurface, scheme.onSurface);
          expect(
            _contrast(scheme.onInverseSurface, scheme.inverseSurface),
            greaterThanOrEqualTo(_enhancedText),
          );
          expect(
            _contrast(scheme.inversePrimary, scheme.inverseSurface),
            greaterThanOrEqualTo(_text),
          );
        });
      }
    }
  });
}
