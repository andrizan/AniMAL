import 'package:animal/shared/widgets/menu_pill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

enum _Size { small, large, huge }

Future<void> _show(
  WidgetTester tester, {
  _Size value = _Size.small,
  bool active = false,
  ValueChanged<_Size>? onSelected,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: Center(
        child: MenuPill<_Size>(
          tooltip: 'Filter by size',
          value: value,
          values: _Size.values,
          labelOf: (size) => size.name,
          active: active,
          onSelected: onSelected ?? (_) {},
        ),
      ),
    ),
  ),
);

Card _card(WidgetTester tester) => tester.widget<Card>(find.byType(Card));

void main() {
  testWidgets('shows the current value on a pill with a menu arrow', (
    tester,
  ) async {
    await _show(tester, value: _Size.large);

    expect(find.text('large'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more_rounded), findsOneWidget);
    expect(find.text('small'), findsNothing);
  });

  testWidgets('is 40px tall inside a 48px hit area', (tester) async {
    await _show(tester);

    expect(tester.getSize(find.byType(Card)).height, 40);
    expect(tester.getSize(find.byTooltip('Filter by size')).height, 48);
    expect(_card(tester).shape, isA<StadiumBorder>());
  });

  testWidgets('opens a menu of every value with a check on the current one', (
    tester,
  ) async {
    await _show(tester, value: _Size.large);

    await tester.tap(find.byTooltip('Filter by size'));
    await tester.pumpAndSettle();

    for (final size in _Size.values) {
      expect(
        find.widgetWithText(PopupMenuItem<_Size>, size.name),
        findsOneWidget,
      );
    }
    final checks = find.descendant(
      of: find.byType(PopupMenuItem<_Size>),
      matching: find.byIcon(Icons.check_rounded),
    );
    expect(checks, findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(PopupMenuItem<_Size>, 'large'),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('menu rows are at least 48px tall', (tester) async {
    await _show(tester);

    await tester.tap(find.byTooltip('Filter by size'));
    await tester.pumpAndSettle();

    for (final size in _Size.values) {
      expect(
        tester
            .getSize(find.widgetWithText(PopupMenuItem<_Size>, size.name))
            .height,
        greaterThanOrEqualTo(48),
      );
    }
  });

  testWidgets('reports the chosen value and closes the menu', (tester) async {
    final chosen = <_Size>[];
    await _show(tester, onSelected: chosen.add);

    await tester.tap(find.byTooltip('Filter by size'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<_Size>, 'huge'));
    await tester.pumpAndSettle();

    expect(chosen, [_Size.huge]);
    expect(find.byType(PopupMenuItem<_Size>), findsNothing);
  });

  testWidgets('a dismissed menu chooses nothing', (tester) async {
    final chosen = <_Size>[];
    await _show(tester, onSelected: chosen.add);

    await tester.tap(find.byTooltip('Filter by size'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();

    expect(chosen, isEmpty);
  });

  testWidgets('a long menu scrolls', (tester) async {
    final chosen = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: MenuPill<int>(
              tooltip: 'Pick a year',
              value: 0,
              values: [for (var i = 0; i < 80; i++) i],
              labelOf: (i) => 'item $i',
              onSelected: chosen.add,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Pick a year'));
    await tester.pumpAndSettle();
    final last = find.widgetWithText(PopupMenuItem<int>, 'item 79');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();

    expect(chosen, [79]);
  });

  testWidgets('is filled with the primary container only while active', (
    tester,
  ) async {
    await _show(tester);
    final scheme = Theme.of(tester.element(find.byType(Card))).colorScheme;
    expect(_card(tester).color, isNot(scheme.primaryContainer));

    await _show(tester, active: true);

    expect(_card(tester).color, scheme.primaryContainer);
    final label = tester.widget<Text>(find.text('small'));
    expect(label.style?.color, scheme.onPrimaryContainer);
    final arrow = tester.widget<Icon>(find.byIcon(Icons.expand_more_rounded));
    expect(arrow.color, scheme.onPrimaryContainer);
  });

  testWidgets('the label of an idle pill keeps the theme label colour', (
    tester,
  ) async {
    await _show(tester);

    final label = tester.widget<Text>(find.text('small'));
    final theme = Theme.of(tester.element(find.text('small')));

    expect(label.style?.color, theme.textTheme.labelLarge?.color);
    expect(label.style?.color, isNot(theme.colorScheme.onPrimaryContainer));
  });
}
