import 'dart:math' as math;

import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/features/home/presentation/widgets/home_nav_bar.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

const _destinations = <HomeNavDestination>[
  HomeNavDestination(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    label: 'Home',
  ),
  HomeNavDestination(
    icon: Icons.tv_outlined,
    selectedIcon: Icons.tv,
    label: 'Airing',
  ),
  HomeNavDestination(
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month,
    label: 'Calendar',
  ),
  HomeNavDestination(
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    label: 'Profile',
  ),
];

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

Matcher _tab(int index, {required bool selected}) => matchesSemantics(
  label: '${_destinations[index].label}\nTab ${index + 1} of 4',
  role: SemanticsRole.tab,
  isButton: true,
  hasEnabledState: true,
  isEnabled: true,
  hasSelectedState: true,
  isSelected: selected,
  isFocusable: true,
  hasTapAction: true,
  hasFocusAction: true,
);

final List<Key> _cells = [for (var i = 0; i < 4; i++) HomeNavBar.cellKey(i)];

Finder _cell(int index) => find.byKey(HomeNavBar.cellKey(index));

Finder _inCell(int index, Finder matching) =>
    find.descendant(of: _cell(index), matching: matching);

Color? _fill(WidgetTester tester, int index) {
  final box = tester.widget<AnimatedContainer>(
    _inCell(index, find.byType(AnimatedContainer)),
  );
  return (box.decoration! as BoxDecoration).color;
}

TextStyle _labelStyle(WidgetTester tester, int index) => tester
    .widget<Text>(_inCell(index, find.text(_destinations[index].label)))
    .style!;

Color? _iconColor(WidgetTester tester, int index) =>
    tester.widget<Icon>(_inCell(index, find.byType(Icon))).color;

IconData? _icon(WidgetTester tester, int index) =>
    tester.widget<Icon>(_inCell(index, find.byType(Icon))).icon;

BorderSide? _ring(WidgetTester tester, int index) {
  final box = tester.widget<DecoratedBox>(
    _inCell(
      index,
      find.byWidgetPredicate(
        (w) => w is DecoratedBox && w.position == DecorationPosition.foreground,
      ),
    ),
  );
  return (box.decoration as BoxDecoration).border?.top;
}

int? _focusedCell(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  for (var i = 0; i < _cells.length; i++) {
    var inside = false;
    context.visitAncestorElements((element) {
      if (element.widget.key == _cells[i]) inside = true;
      return !inside;
    });
    if (inside) return i;
  }
  return null;
}

class _Harness extends StatefulWidget {
  const new({this.initial = 0, this.onSelected});

  final int initial;
  final ValueChanged<int>? onSelected;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late int _index = widget.initial;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: const SizedBox.expand(),
    bottomNavigationBar: HomeNavBar(
      selectedIndex: _index,
      destinations: _destinations,
      onSelected: (i) {
        widget.onSelected?.call(i);
        setState(() => _index = i);
      },
    ),
  );
}

Future<void> _show(
  WidgetTester tester, {
  int initial = 0,
  bool dark = false,
  bool reduceMotion = false,
  ValueChanged<int>? onSelected,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? buildDarkTheme() : buildLightTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: _Harness(initial: initial, onSelected: onSelected),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  group('layout', () {
    testWidgets('is a 72px card with 8px inside and 4px between the cells', (
      tester,
    ) async {
      await _show(tester);

      final card = tester.getRect(find.byKey(HomeNavBar.cardKey));
      expect(card.height, 72);
      final cells = [for (var i = 0; i < 4; i++) tester.getRect(_cell(i))];
      expect(cells.first.left, card.left + 8);
      expect(cells.last.right, card.right - 8);
      expect(cells.first.top, card.top + 8);
      expect(cells.first.bottom, card.bottom - 8);
      for (var i = 0; i < 3; i++) {
        expect(cells[i + 1].left - cells[i].right, 4);
      }
      final width = (card.width - 16 - 3 * 4) / 4;
      for (final cell in cells) {
        expect(cell.width, moreOrLessEquals(width));
        expect(cell.height, 56);
      }
    });

    testWidgets('has a 30px card and 22px cells', (tester) async {
      await _show(tester);

      final card = tester.widget<DecoratedBox>(find.byKey(HomeNavBar.cardKey));
      final decoration = card.decoration as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(30));
      expect(decoration.boxShadow, hasLength(2));
      final scheme = Theme.of(tester.element(_cell(0))).colorScheme;
      expect(decoration.color, scheme.surfaceContainerLow);

      final fill = tester.widget<AnimatedContainer>(
        _inCell(0, find.byType(AnimatedContainer)),
      );
      expect(
        (fill.decoration! as BoxDecoration).borderRadius,
        BorderRadius.circular(22),
      );
    });

    testWidgets('every cell is a 48px target or larger', (tester) async {
      await _show(tester);

      for (var i = 0; i < 4; i++) {
        final size = tester.getSize(_cell(i));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('shows every label, a 24px icon above it and 2px between', (
      tester,
    ) async {
      await _show(tester);

      for (var i = 0; i < 4; i++) {
        final icon = tester.getRect(_inCell(i, find.byType(Icon)));
        final label = tester.getRect(
          _inCell(i, find.text(_destinations[i].label)),
        );
        expect(icon.size, const Size(24, 24));
        expect(label.top - icon.bottom, 2);
        expect(label.height, 16);
        expect(icon.center.dx, moreOrLessEquals(label.center.dx));
      }
    });
  });

  group('selection', () {
    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';

      testWidgets('tints the whole selected cell ($mode)', (tester) async {
        await _show(tester, initial: 1, dark: dark);
        final scheme = Theme.of(tester.element(_cell(0))).colorScheme;

        expect(_fill(tester, 1), scheme.primaryContainer);
        for (final i in [0, 2, 3]) {
          expect(_fill(tester, i), Colors.transparent);
        }
      });

      testWidgets('the selected cell is bolder and darker ($mode)', (
        tester,
      ) async {
        await _show(tester, initial: 2, dark: dark);
        final scheme = Theme.of(tester.element(_cell(0))).colorScheme;

        for (var i = 0; i < 4; i++) {
          final selected = i == 2;
          final style = _labelStyle(tester, i);
          expect(
            style.fontWeight,
            selected ? FontWeight.w700 : FontWeight.w600,
          );
          expect(style.fontSize, 12);
          expect(style.height, moreOrLessEquals(16 / 12));
          final color = selected
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant;
          expect(style.color, color);
          expect(_iconColor(tester, i), color);
        }
      });

      testWidgets('text and icons are readable on their fill ($mode)', (
        tester,
      ) async {
        await _show(tester, dark: dark);
        final scheme = Theme.of(tester.element(_cell(0))).colorScheme;

        expect(
          _contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(scheme.onSurfaceVariant, scheme.surfaceContainerLow),
          greaterThanOrEqualTo(4.5),
        );
      });
    }

    testWidgets('uses the filled icon for the selected one only', (
      tester,
    ) async {
      await _show(tester, initial: 3);

      expect(_icon(tester, 0), Icons.home_outlined);
      expect(_icon(tester, 1), Icons.tv_outlined);
      expect(_icon(tester, 2), Icons.calendar_month_outlined);
      expect(_icon(tester, 3), Icons.person);

      await tester.tap(_cell(0));
      await tester.pumpAndSettle();

      expect(_icon(tester, 0), Icons.home);
      expect(_icon(tester, 3), Icons.person_outline);
    });

    testWidgets('tapping a cell reports its index', (tester) async {
      final taps = <int>[];
      await _show(tester, onSelected: taps.add);

      await tester.tap(_cell(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getRect(_cell(0)).bottomLeft + const Offset(2, -2),
      );
      await tester.pumpAndSettle();

      expect(taps, [2, 3, 0]);
    });

    testWidgets('the tint changes over 200 ms', (tester) async {
      await _show(tester);
      final scheme = Theme.of(tester.element(_cell(0))).colorScheme;
      final animated = tester.widget<AnimatedContainer>(
        _inCell(1, find.byType(AnimatedContainer)),
      );
      expect(animated.duration, const Duration(milliseconds: 200));

      await tester.tap(_cell(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: _inCell(1, find.byType(AnimatedContainer)),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final halfway = (box.decoration as BoxDecoration).color!;
      expect(halfway, isNot(Colors.transparent));
      expect(halfway, isNot(scheme.primaryContainer));

      final label = _labelStyle(tester, 1).color!;
      expect(label, isNot(scheme.onSurfaceVariant));

      await tester.pump(const Duration(milliseconds: 100));
      final done = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: _inCell(1, find.byType(AnimatedContainer)),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect((done.decoration as BoxDecoration).color, scheme.primaryContainer);
    });

    testWidgets('the tint changes at once when animations are off', (
      tester,
    ) async {
      await _show(tester, reduceMotion: true);
      final scheme = Theme.of(tester.element(_cell(0))).colorScheme;
      final animated = tester.widget<AnimatedContainer>(
        _inCell(1, find.byType(AnimatedContainer)),
      );
      expect(animated.duration, Duration.zero);

      await tester.tap(_cell(1));
      await tester.pump();

      expect(_fill(tester, 1), scheme.primaryContainer);
      expect(_labelStyle(tester, 1).color, scheme.onPrimaryContainer);
      expect(_iconColor(tester, 1), scheme.onPrimaryContainer);
    });
  });

  group('tooltips', () {
    testWidgets('each cell has its label as the tooltip', (tester) async {
      await _show(tester);

      for (var i = 0; i < 4; i++) {
        final tooltip = tester.widget<Tooltip>(
          _inCell(i, find.byType(Tooltip)),
        );
        expect(tooltip.message, _destinations[i].label);
        expect(tooltip.excludeFromSemantics, isTrue);
      }
    });

    testWidgets('a long press shows the tooltip above the bar', (tester) async {
      await _show(tester);
      expect(find.text('Calendar'), findsOneWidget);

      await tester.longPress(_cell(2));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Calendar'), findsNWidgets(2));
    });
  });

  group('semantics', () {
    testWidgets('is a tab bar of four tabs read as "Home, Tab 1 of 4"', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _show(tester, initial: 1);

      for (var i = 0; i < 4; i++) {
        expect(
          tester.getSemantics(_cell(i)),
          _tab(i, selected: i == 1),
          reason: _destinations[i].label,
        );
      }
      handle.dispose();
    });

    testWidgets('groups the tabs in one tab bar and nothing else', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _show(tester);

      final bar = tester.getSemantics(_cell(0)).parent!;
      expect(bar.getSemanticsData().role, SemanticsRole.tabBar);
      expect(bar.parent!.getSemanticsData().role, isNot(SemanticsRole.tabBar));

      var tabs = 0;
      var others = 0;
      bar.visitChildren((child) {
        if (child.getSemanticsData().role == SemanticsRole.tab) {
          tabs++;
        } else {
          others++;
        }
        return true;
      });
      expect(tabs, 4);
      expect(others, 0);
      handle.dispose();
    });

    testWidgets('selecting another tab moves the selected state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _show(tester);
      expect(tester.getSemantics(_cell(0)), _tab(0, selected: true));
      expect(tester.getSemantics(_cell(3)), _tab(3, selected: false));

      await tester.tap(_cell(3));
      await tester.pumpAndSettle();

      expect(tester.getSemantics(_cell(0)), _tab(0, selected: false));
      expect(tester.getSemantics(_cell(3)), _tab(3, selected: true));
      handle.dispose();
    });
  });

  group('keyboard', () {
    testWidgets('Tab reaches every cell in order and wraps', (tester) async {
      await _show(tester);

      final visited = <int?>[];
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        visited.add(_focusedCell(tester));
      }

      expect(visited, [0, 1, 2, 3, 0]);
    });

    testWidgets('a focused cell draws a 3px primary ring', (tester) async {
      await _show(tester, initial: 2);
      final scheme = Theme.of(tester.element(_cell(0))).colorScheme;
      for (var i = 0; i < 4; i++) {
        expect(_ring(tester, i), isNull);
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(_ring(tester, 0)!.width, 3);
      expect(_ring(tester, 0)!.color, scheme.primary);
      for (final i in [1, 2, 3]) {
        expect(_ring(tester, i), isNull);
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(_ring(tester, 0), isNull);
      expect(_ring(tester, 1)!.width, 3);
    });

    testWidgets('the ring is readable on the card and on the selected tint', (
      tester,
    ) async {
      for (final dark in [false, true]) {
        await _show(tester, dark: dark);
        final scheme = Theme.of(tester.element(_cell(0))).colorScheme;

        expect(
          _contrast(scheme.primary, scheme.surfaceContainerLow),
          greaterThanOrEqualTo(3),
        );
        expect(
          _contrast(scheme.primary, scheme.primaryContainer),
          greaterThanOrEqualTo(3),
        );
      }
    });

    for (final key in {
      'Enter': LogicalKeyboardKey.enter,
      'Space': LogicalKeyboardKey.space,
    }.entries) {
      testWidgets('${key.key} selects the focused cell', (tester) async {
        final taps = <int>[];
        await _show(tester, onSelected: taps.add);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_focusedCell(tester), 1);
        await tester.sendKeyEvent(key.value);
        await tester.pumpAndSettle();

        expect(taps, [1]);
        expect(_fill(tester, 1), isNot(Colors.transparent));
        expect(_fill(tester, 0), Colors.transparent);
      });
    }
  });

  group('text size', () {
    Future<void> showScaled(
      WidgetTester tester,
      double scale, {
      double width = 360,
    }) async {
      tester.view
        ..physicalSize = Size(width, 800)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await _show(tester, initial: 2);
    }

    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('does not overflow at ${scale}x on a 360px screen', (
        tester,
      ) async {
        await showScaled(tester, scale);

        expect(tester.takeException(), isNull);
        final card = tester.getRect(find.byKey(HomeNavBar.cardKey));
        expect(card.left, 16);
        expect(card.right, 344);
        final heights = <double>{};
        for (var i = 0; i < 4; i++) {
          final cell = tester.getRect(_cell(i));
          heights.add(cell.height);
          expect(cell.height, greaterThanOrEqualTo(56));
          expect(card.contains(cell.topLeft), isTrue);
          expect(card.contains(cell.bottomRight), isTrue);
          final label = tester.getRect(
            _inCell(i, find.text(_destinations[i].label)),
          );
          expect(label.left, greaterThanOrEqualTo(cell.left), reason: '$i');
          expect(label.right, lessThanOrEqualTo(cell.right), reason: '$i');
          expect(label.bottom, lessThanOrEqualTo(cell.bottom), reason: '$i');
          expect(
            label.height,
            lessThanOrEqualTo(16 * scale + 0.01),
            reason: 'one line: $i',
          );
        }
        expect(heights, hasLength(1), reason: 'the cells stay the same height');
      });
    }

    testWidgets('the cells grow with the text', (tester) async {
      await showScaled(tester, 1);
      final normal = tester.getSize(find.byKey(HomeNavBar.cardKey)).height;

      await showScaled(tester, 1.5);

      expect(
        tester.getSize(find.byKey(HomeNavBar.cardKey)).height,
        greaterThan(normal),
      );
    });

    testWidgets('a long label is shrunk, never broken or cut', (tester) async {
      await showScaled(tester, 1.5);

      final label = find.text('Calendar');
      expect(tester.getSize(label).height, 24);
      final shown = tester.getRect(label);
      expect(shown.height, lessThan(24));
      expect(shown.height, greaterThan(12));
    });
  });
}
