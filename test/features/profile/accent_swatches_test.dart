import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/features/profile/presentation/widgets/accent_swatches.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  Future<List<AccentPreset>> open(
    WidgetTester tester, {
    AccentPreset selected = AccentPreset.sky,
    ThemeData? theme,
    double width = 360,
    double textScale = 1,
  }) async {
    final taps = <AccentPreset>[];
    tester.view
      ..physicalSize = Size(width, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildLightTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width - 2 * 20 - 2 * 18,
              child: AccentSwatches(selected: selected, onSelected: taps.add),
            ),
          ),
        ),
      ),
    );
    return taps;
  }

  Finder swatch(AccentPreset preset) => find.byWidgetPredicate(
    (widget) => widget is Tooltip && widget.message == preset.label,
  );

  Finder button(AccentPreset preset) =>
      find.descendant(of: swatch(preset), matching: find.byType(IconButton));

  testWidgets('shows one swatch per accent, named by tooltip', (tester) async {
    await open(tester);

    for (final preset in AccentPreset.values) {
      expect(swatch(preset), findsOneWidget, reason: preset.label);
    }
    expect(find.byType(IconButton), findsNWidgets(AccentPreset.values.length));
  });

  for (final (name, theme, brightness) in [
    ('light', buildLightTheme(), Brightness.light),
    ('dark', buildDarkTheme(), Brightness.dark),
  ]) {
    testWidgets('each $name swatch is drawn in its own primary', (
      tester,
    ) async {
      await open(tester, theme: theme);

      for (final preset in AccentPreset.values) {
        final style = tester.widget<IconButton>(button(preset)).style!;
        expect(
          style.backgroundColor!.resolve({}),
          preset.colorsFor(brightness).primary,
          reason: preset.label,
        );
      }
    });
  }

  testWidgets('a swatch is a 40px dot inside a 48px hit area', (tester) async {
    await open(tester);

    for (final preset in AccentPreset.values) {
      expect(
        tester.getSize(button(preset)),
        const Size.square(48),
        reason: '${preset.label} hit area',
      );
      final dot = tester.widget<IconButton>(button(preset)).style!.fixedSize!;
      expect(dot.resolve({}), const Size.square(40), reason: preset.label);
    }
  });

  testWidgets('only the selected swatch carries a check', (tester) async {
    await open(tester, selected: AccentPreset.apricot);

    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(
      find.descendant(
        of: button(AccentPreset.apricot),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the check reads on the swatch it sits on', (tester) async {
    for (final theme in [buildLightTheme(), buildDarkTheme()]) {
      for (final preset in AccentPreset.values) {
        await open(tester, selected: preset, theme: theme);
        final style = tester.widget<IconButton>(button(preset)).style!;
        final fill = style.backgroundColor!.resolve({})!;
        final ink = style.foregroundColor!.resolve({})!;
        final hi = fill.computeLuminance() > ink.computeLuminance()
            ? fill
            : ink;
        final lo = hi == fill ? ink : fill;

        expect(
          (hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05),
          greaterThanOrEqualTo(4.5),
          reason: '${preset.label} ${theme.brightness.name}',
        );
      }
    }
  });

  testWidgets('semantics name each swatch and announce the selected one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester, selected: AccentPreset.rose);

    for (final preset in AccentPreset.values) {
      expect(
        tester.getSemantics(button(preset)),
        matchesSemantics(
          label: preset.label,
          isButton: true,
          isEnabled: true,
          isFocusable: true,
          isSelected: preset == AccentPreset.rose,
          hasEnabledState: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
        reason: preset.label,
      );
    }
    handle.dispose();
  });

  testWidgets('tapping a swatch reports its preset', (tester) async {
    final taps = await open(tester);

    await tester.tap(swatch(AccentPreset.sage));
    await tester.tap(swatch(AccentPreset.rose));

    expect(taps, [AccentPreset.sage, AccentPreset.rose]);
  });

  testWidgets('a keyboard picks a swatch and shows the focus ring', (
    tester,
  ) async {
    final taps = await open(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    final focused = AccentPreset.values[1];
    final style = tester.widget<IconButton>(button(focused)).style!;
    expect(
      style.side!.resolve({WidgetState.focused}),
      BorderSide(
        color: Theme.of(tester.element(button(focused))).colorScheme.onSurface,
        width: 3,
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(taps, [focused]);
  });

  testWidgets('the selected swatch has a ring that is not colour alone', (
    tester,
  ) async {
    await open(tester, selected: AccentPreset.sage);

    final selected = tester.widget<IconButton>(button(AccentPreset.sage));
    final other = tester.widget<IconButton>(button(AccentPreset.rose));
    expect(selected.style!.side!.resolve({})!.width, 2);
    expect(other.style!.side!.resolve({}), isNull);
  });

  testWidgets('all four fit one row in a 360px card', (tester) async {
    await open(tester);

    final tops = {
      for (final preset in AccentPreset.values)
        tester.getTopLeft(swatch(preset)).dy,
    };
    expect(tops, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('they wrap instead of overflowing when the card is narrower', (
    tester,
  ) async {
    await open(tester, width: 280);

    final tops = {
      for (final preset in AccentPreset.values)
        tester.getTopLeft(swatch(preset)).dy,
    };
    expect(tops.length, greaterThan(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a large text size changes nothing about the swatches', (
    tester,
  ) async {
    await open(tester, textScale: 2);

    expect(tester.getSize(button(AccentPreset.rose)), const Size.square(48));
    expect(tester.takeException(), isNull);
  });
}
