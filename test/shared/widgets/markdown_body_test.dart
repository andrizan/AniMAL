import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/shared/widgets/markdown_body.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

const _changelog = '''
## [2.19.0] - 2026-12-07

### Chores

- Bump version to 2.18.0+26 [skip ci]

### Documentation

- Record the library find, reminder settings and pure black

### Features

- Finish the design details and add a next up tag and accent choice
- Find in the list and sort by your score or last update
- Choose the lead time and follow what you are watching
- Add a pure black option for OLED screens
''';

const _generated = '''
<!-- Release notes generated using configuration in .github/release.yml at main -->

## What's Changed
* feat(airing): throttle the background refresh by @andrizan in https://github.com/andrizan/AniMAL/pull/41
* fix(card): keep the reminder in view above Save in the edit sheet by @andrizan in https://github.com/andrizan/AniMAL/pull/42
* docs: record the **find** and `sort` rules by @helper in https://github.com/andrizan/AniMAL/pull/43

## New Contributors
* @helper made their first contribution in https://github.com/andrizan/AniMAL/pull/43

**Full Changelog**: https://github.com/andrizan/AniMAL/compare/v2.18.0...v2.19.0
''';

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  Future<void> show(
    WidgetTester tester,
    String data, {
    ThemeData? theme,
    double width = 400,
    double scale = 1,
    bool selectable = true,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme ?? buildLightTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              child: MarkdownBody(data, selectable: selectable),
            ),
          ),
        ),
      ),
    ),
  );

  ThemeData themeOf(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(MarkdownBody)));

  TextStyle styleOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!;

  Offset topLeft(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text));

  Offset bottomLeft(WidgetTester tester, String text) =>
      tester.getBottomLeft(find.text(text));

  void mockLauncher(WidgetTester tester, List<MethodCall> calls) {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
  }

  group('headings', () {
    testWidgets('use the text theme slots and weights', (tester) async {
      await show(tester, '# One\n## Two\n### Three\n#### Four');
      final text = themeOf(tester).textTheme;

      final one = styleOf(tester, 'One');
      final two = styleOf(tester, 'Two');
      final three = styleOf(tester, 'Three');
      final four = styleOf(tester, 'Four');

      expect(one.fontSize, text.titleMedium!.fontSize);
      expect(two.fontSize, text.titleSmall!.fontSize);
      expect(three.fontSize, text.titleSmall!.fontSize);
      expect(four.fontSize, text.labelLarge!.fontSize);
      expect(one.fontWeight, FontWeight.w800);
      expect(two.fontWeight, FontWeight.w800);
      expect(three.fontWeight, FontWeight.w700);
      expect(four.fontWeight, FontWeight.w700);
    });

    testWidgets('are semantic headers', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester, '## Features\n\nText\n\n### Fixes');

      expect(
        tester.getSemantics(find.text('Features')),
        matchesSemantics(
          label: 'Features',
          isHeader: true,
          textDirection: TextDirection.ltr,
        ),
      );
      expect(
        tester.getSemantics(find.text('Fixes')).getSemanticsData().headingLevel,
        3,
      );
      expect(
        tester.getSemantics(find.text('Fixes')),
        matchesSemantics(
          label: 'Fixes',
          isHeader: true,
          textDirection: TextDirection.ltr,
        ),
      );
      expect(
        tester.getSemantics(find.text('Text')).flagsCollection.isHeader,
        isFalse,
      );
      handle.dispose();
    });

    testWidgets('sit 12 below text and 4 above what follows', (tester) async {
      await show(tester, 'Before\n\n## Head\n\nAfter');

      expect(
        topLeft(tester, 'Head').dy - bottomLeft(tester, 'Before').dy,
        AppSpacing.md,
      );
      expect(
        topLeft(tester, 'After').dy - bottomLeft(tester, 'Head').dy,
        AppSpacing.xs,
      );
    });

    testWidgets('the first block has no gap above it', (tester) async {
      await show(tester, '## Head\n\nAfter');

      expect(
        topLeft(tester, 'Head').dy,
        tester.getTopLeft(find.byType(MarkdownBody)).dy,
      );
    });

    testWidgets('a heading keeps its inline markup', (tester) async {
      await show(tester, '## Use `flutter test` and **go**');

      final span =
          tester.widget<Text>(find.textContaining('Use ')).textSpan!
              as TextSpan;
      final runs = span.children!.cast<TextSpan>();
      expect(runs.map((s) => s.text), ['Use ', 'flutter test', ' and ', 'go']);
      expect(runs[1].style?.fontFamily, 'monospace');
      expect(runs[3].style?.fontWeight, FontWeight.w800);
    });
  });

  group('paragraphs', () {
    testWidgets('use the bodyMedium slot', (tester) async {
      await show(tester, 'Some text');

      final style = styleOf(tester, 'Some text');
      expect(style.fontSize, themeOf(tester).textTheme.bodyMedium!.fontSize);
      expect(style.height, themeOf(tester).textTheme.bodyMedium!.height);
    });

    testWidgets('sit 8 apart', (tester) async {
      await show(tester, 'One\n\nTwo');

      expect(
        topLeft(tester, 'Two').dy - bottomLeft(tester, 'One').dy,
        AppSpacing.sm,
      );
    });

    testWidgets('draw bold, italic, strike, code and links', (tester) async {
      await show(
        tester,
        'a **b** *i* ~~s~~ `c` [l](https://x.test/l) https://x.test/bare',
      );

      final text = tester.widget<Text>(find.textContaining('a '));
      final runs = (text.textSpan! as TextSpan).children!.cast<TextSpan>();
      final byText = {for (final run in runs) run.text: run};
      final scheme = themeOf(tester).colorScheme;
      expect(byText['b']!.style!.fontWeight, FontWeight.w700);
      expect(byText['i']!.style!.fontStyle, FontStyle.italic);
      expect(byText['s']!.style!.decoration, TextDecoration.lineThrough);
      expect(byText['c']!.style!.fontFamily, 'monospace');
      expect(byText['c']!.style!.backgroundColor, scheme.surfaceContainerHigh);
      expect(byText['l']!.style!.color, scheme.primary);
      expect(byText['l']!.recognizer, isA<TapGestureRecognizer>());
      expect(
        byText['https://x.test/bare']!.recognizer,
        isA<TapGestureRecognizer>(),
      );
    });

    testWidgets('keep a hard line break', (tester) async {
      await show(tester, 'one  \ntwo\nthree');

      expect(find.text('one\ntwo three'), findsOneWidget);
    });

    testWidgets('show an escaped marker as text', (tester) async {
      await show(tester, r'\*not bold\* and \_not italic\_');

      expect(find.text('*not bold* and _not italic_'), findsOneWidget);
    });

    testWidgets('show an unmatched marker as written', (tester) async {
      await show(tester, '**open and _also open');

      expect(find.text('**open and _also open'), findsOneWidget);
    });
  });

  group('lists', () {
    testWidgets('draw a 6px primary dot for each bullet', (tester) async {
      await show(tester, '- one\n- two\n- three');
      final primary = themeOf(tester).colorScheme.primary;

      final dots = find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).shape == BoxShape.circle &&
            (widget.decoration as BoxDecoration).color == primary,
      );

      expect(dots, findsNWidgets(3));
      for (final dot in dots.evaluate()) {
        expect(tester.getSize(find.byWidget(dot.widget)), const Size(6, 6));
      }
      expect(find.text('one'), findsOneWidget);
    });

    testWidgets('number ordered items with tabular numerals', (tester) async {
      await show(tester, '1. one\n2. two\n3. three');

      for (final number in ['1.', '2.', '3.']) {
        expect(find.text(number), findsOneWidget);
        expect(
          styleOf(tester, number).fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
      }
      expect(find.text('two'), findsOneWidget);
    });

    testWidgets('start from the first number written', (tester) async {
      await show(tester, '3. a\n3. b');

      expect(find.text('3.'), findsOneWidget);
      expect(find.text('4.'), findsOneWidget);
    });

    testWidgets('items sit 4 apart', (tester) async {
      await show(tester, '- one\n- two');

      expect(
        topLeft(tester, 'two').dy - bottomLeft(tester, 'one').dy,
        AppSpacing.xs,
      );
    });

    testWidgets('a wrapped line hangs under the text', (tester) async {
      await show(tester, '- ${List.filled(30, 'word').join(' ')}', width: 200);

      final text = find.textContaining('word');
      expect(tester.getTopLeft(text).dx, 22);
      expect(tester.getSize(text).height, greaterThan(40));
    });

    testWidgets('nest to three levels, each 22 further in', (tester) async {
      await show(tester, '- a\n  - b\n    - c\n      - d');

      expect(topLeft(tester, 'a').dx, 22);
      expect(topLeft(tester, 'b').dx, 44);
      expect(topLeft(tester, 'c').dx, 66);
      expect(topLeft(tester, 'd').dx, 66);
    });

    testWidgets('mix ordered and bullet levels', (tester) async {
      await show(tester, '1. a\n   - b\n     1. c\n2. d');

      expect(find.text('1.'), findsNWidgets(2));
      expect(find.text('2.'), findsOneWidget);
      expect(topLeft(tester, 'c').dx, 66);
    });

    testWidgets('read as one node with their marker', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester, '- bullet item\n\n1. first\n2. second');

      expect(
        tester.getSemantics(find.text('bullet item')),
        matchesSemantics(
          label: '\u2022\nbullet item',
          textDirection: TextDirection.ltr,
        ),
      );
      expect(
        tester.getSemantics(find.text('first')),
        matchesSemantics(label: '1.\nfirst', textDirection: TextDirection.ltr),
      );
      expect(
        tester.getSemantics(find.text('second')),
        matchesSemantics(label: '2.\nsecond', textDirection: TextDirection.ltr),
      );
      expect(find.bySemanticsLabel('1.'), findsNothing);
      handle.dispose();
    });

    testWidgets('keep a link a link inside an item', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester, '- see [the guide](https://x.test/g) now');

      final link = find.semantics.byLabel('the guide');

      expect(link, findsOneWidget);
      expect(link.evaluate().single.flagsCollection.isLink, isTrue);
      expect(find.semantics.byLabel('\u2022'), findsOneWidget);
      handle.dispose();
    });
  });

  group('quote, code and rule', () {
    testWidgets('a quote is a tonal block with muted text and no border', (
      tester,
    ) async {
      await show(tester, '> be careful');
      final scheme = themeOf(tester).colorScheme;

      final block = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.text('be careful'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );

      final decoration = block.decoration as BoxDecoration;
      expect(decoration.color, scheme.surfaceContainer);
      expect(decoration.borderRadius, BorderRadius.circular(AppRadius.md));
      expect(decoration.border, isNull);
      expect(styleOf(tester, 'be careful').color, scheme.onSurfaceVariant);
      expect(tester.getTopLeft(find.text('be careful')).dx, AppSpacing.md);
    });

    testWidgets('a quote can hold a list and keeps the muted colour', (
      tester,
    ) async {
      await show(tester, '> note\n>\n> - a\n> - b');

      expect(
        styleOf(tester, 'a').color,
        themeOf(tester).colorScheme.onSurfaceVariant,
      );
    });

    testWidgets('code is a tonal monospace block with the slot size', (
      tester,
    ) async {
      await show(tester, '```dart\nvar a = 1;\n```');
      final scheme = themeOf(tester).colorScheme;

      final style = styleOf(tester, 'var a = 1;');
      final block = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.text('var a = 1;'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );

      expect(style.fontFamily, 'monospace');
      expect(style.fontSize, themeOf(tester).textTheme.bodyMedium!.fontSize);
      final decoration = block.decoration as BoxDecoration;
      expect(decoration.color, scheme.surfaceContainer);
      expect(decoration.borderRadius, BorderRadius.circular(AppRadius.md));
      expect(decoration.border, isNull);
    });

    testWidgets('a long code line scrolls sideways without overflow', (
      tester,
    ) async {
      final line = List.filled(40, 'flutter-build').join(' ');
      await show(tester, '```sh\n$line\n```\n\nafter', width: 320);

      final scrollView = find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      );
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: scrollView, matching: find.byType(Scrollable)),
      );
      expect(tester.takeException(), isNull);
      expect(scrollable.position.maxScrollExtent, greaterThan(200));
      expect(scrollable.position.pixels, 0);

      await tester.drag(scrollView, const Offset(-150, 0));
      await tester.pump();

      expect(scrollable.position.pixels, greaterThan(100));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(MarkdownBody)).width, 320);
    });

    testWidgets('code is selectable through the body', (tester) async {
      await show(tester, '```\ncode\n```');

      expect(
        find.ancestor(
          of: find.text('code'),
          matching: find.byType(SelectionArea),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a body that is not selectable has no selection area', (
      tester,
    ) async {
      await show(tester, 'text', selectable: false);

      expect(find.byType(SelectionArea), findsNothing);
    });

    testWidgets('a rule is a hairline divider', (tester) async {
      await show(tester, 'above\n\n---\n\nbelow');

      final divider = find.byType(Divider);
      expect(divider, findsOneWidget);
      expect(tester.getSize(divider).height, 1);
    });
  });

  group('links', () {
    testWidgets('a web link opens in the external browser', (tester) async {
      final calls = <MethodCall>[];
      mockLauncher(tester, calls);
      await show(tester, 'Read [the notes](https://example.com/notes) now');

      await tester.tapOnText(find.textRange.ofSubstring('the notes'));
      await tester.pump();

      final args = calls.single.arguments as Map<Object?, Object?>;
      expect(calls.single.method, 'launch');
      expect(args['url'], 'https://example.com/notes');
      expect(args['useWebView'], false);
    });

    testWidgets('a bare address opens too', (tester) async {
      final calls = <MethodCall>[];
      mockLauncher(tester, calls);
      await show(tester, 'See https://example.com/a.');

      await tester.tapOnText(
        find.textRange.ofSubstring('https://example.com/a'),
      );
      await tester.pump();

      expect(
        (calls.single.arguments as Map<Object?, Object?>)['url'],
        'https://example.com/a',
      );
    });

    testWidgets('an address with parentheses opens whole', (tester) async {
      final calls = <MethodCall>[];
      mockLauncher(tester, calls);
      await show(tester, '[wiki](https://en.wikipedia.org/wiki/Foo_(bar))');

      await tester.tapOnText(find.textRange.ofSubstring('wiki'));
      await tester.pump();

      expect(
        (calls.single.arguments as Map<Object?, Object?>)['url'],
        'https://en.wikipedia.org/wiki/Foo_(bar)',
      );
    });

    testWidgets('a javascript or file link is plain text and never opens', (
      tester,
    ) async {
      final calls = <MethodCall>[];
      mockLauncher(tester, calls);
      await show(
        tester,
        '[run](javascript:alert(1)) [local](file:///etc/passwd) '
        '[mail](mailto:a@b.c) [data](data:text/html,x) [rel](./a.md)',
      );

      final text = tester.widget<Text>(find.textContaining('run'));
      final runs = (text.textSpan! as TextSpan).children!.cast<TextSpan>();
      expect(runs.every((run) => run.recognizer == null), isTrue);
      expect(find.text('run local mail data rel'), findsOneWidget);

      await tester.tapOnText(find.textRange.ofSubstring('run'));
      await tester.tapOnText(find.textRange.ofSubstring('local'));
      await tester.pump();

      expect(calls, isEmpty);
    });

    testWidgets('an AniList link goes to the browser, not into the app', (
      tester,
    ) async {
      final calls = <MethodCall>[];
      mockLauncher(tester, calls);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => const Scaffold(
              body: MarkdownBody(
                'See [Gon](https://anilist.co/character/30/Gon-Freecss)',
              ),
            ),
          ),
          GoRoute(
            path: '/character/:id',
            name: 'characterProfile',
            builder: (context, state) =>
                Scaffold(body: Text('CHARACTER ${state.pathParameters['id']}')),
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp.router(theme: buildLightTheme(), routerConfig: router),
      );
      await tester.pumpAndSettle();

      await tester.tapOnText(find.textRange.ofSubstring('Gon'));
      await tester.pumpAndSettle();

      expect(find.textContaining('CHARACTER'), findsNothing);
      expect(
        (calls.single.arguments as Map<Object?, Object?>)['url'],
        'https://anilist.co/character/30/Gon-Freecss',
      );
    });

    testWidgets('a link that cannot open says so', (tester) async {
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => false,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: const Scaffold(body: MarkdownBody('[go](https://example.com)')),
        ),
      );

      await tester.tapOnText(find.textRange.ofSubstring('go'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Could not open the link'), findsOneWidget);
    });
  });

  group('never drawn', () {
    testWidgets('an image shows its alt text', (tester) async {
      await show(tester, 'Look: ![a cat sitting](https://example.com/cat.png)');

      expect(find.byType(Image), findsNothing);
      expect(find.text('Look: a cat sitting'), findsOneWidget);
    });

    testWidgets('html is shown as text', (tester) async {
      await show(tester, '<script>alert(1)</script>\n\n<b>bold</b>');

      expect(find.text('<script>alert(1)</script>'), findsOneWidget);
      expect(find.text('<b>bold</b>'), findsOneWidget);
    });

    testWidgets('an html comment is a plain paragraph of its text', (
      tester,
    ) async {
      await show(tester, '<!-- a **note** -->\n\ntext');

      expect(find.text('<!-- a **note** -->'), findsOneWidget);
    });

    testWidgets('a table is a plain paragraph of its text', (tester) async {
      await show(tester, '| a | b |\n|---|---|\n| **1** | 2 |');

      expect(find.text('| a | b |\n|---|---|\n| **1** | 2 |'), findsOneWidget);
    });
  });

  group('release notes', () {
    testWidgets('the changelog draws headings and bullets', (tester) async {
      await show(tester, _changelog);

      expect(find.text('[2.19.0] - 2026-12-07'), findsOneWidget);
      expect(find.text('Chores'), findsOneWidget);
      expect(find.text('Features'), findsOneWidget);
      expect(find.text('Bump version to 2.18.0+26 [skip ci]'), findsOneWidget);
      expect(
        find.text('Add a pure black option for OLED screens'),
        findsOneWidget,
      );
      expect(find.text('##'), findsNothing);
      expect(find.textContaining(RegExp('^- ')), findsNothing);
    });

    testWidgets('a GitHub generated body draws its list and links', (
      tester,
    ) async {
      final calls = <MethodCall>[];
      mockLauncher(tester, calls);
      await show(tester, _generated);

      expect(find.text("What's Changed"), findsOneWidget);
      expect(find.text('New Contributors'), findsOneWidget);
      expect(
        find.textContaining('<!-- Release notes generated'),
        findsOneWidget,
      );
      expect(find.textContaining('* '), findsNothing);

      await tester.tapOnText(
        find.textRange.ofSubstring(
          'https://github.com/andrizan/AniMAL/compare/v2.18.0...v2.19.0',
        ),
      );
      await tester.pump();

      expect(
        (calls.single.arguments as Map<Object?, Object?>)['url'],
        'https://github.com/andrizan/AniMAL/compare/v2.18.0...v2.19.0',
      );
    });
  });

  group('layout', () {
    testWidgets('fits 320 wide at text scale 1.5 without overflow', (
      tester,
    ) async {
      await show(
        tester,
        '$_changelog\n$_generated\n> quote with a long line that has to wrap '
        'because it is long\n\n```\n${'x' * 120}\n```\n\n1. one\n   - two\n'
        '     - three\n\n---\n\nhttps://example.com/${'a' * 150}',
        width: 320,
        scale: 1.5,
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(MarkdownBody)).width, 320);
    });

    testWidgets('fits in the light and dark themes and pure black', (
      tester,
    ) async {
      for (final theme in [
        buildLightTheme(),
        buildDarkTheme(),
        buildDarkTheme(amoled: true),
      ]) {
        await show(tester, _generated, theme: theme, width: 320);

        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('empty and blank bodies draw nothing', (tester) async {
      for (final data in ['', '   ', '\n\n \t\n', '\r\n']) {
        await show(tester, data);

        expect(tester.getSize(find.byType(MarkdownBody)).height, 0);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a malformed body never throws', (tester) async {
      await show(
        tester,
        '#\n>\n- \n1.\n```\n~~~\n<!--\n|---|\n**\n[](\n![](\n\u0000\n``\n'
        '[a](b\n* * *\n- - -\n> > > >\n',
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('several thousand lines build', (tester) async {
      final lines = [
        for (var i = 0; i < 500; i++) ...[
          '## Heading $i',
          '- item **$i** with `code` and https://example.com/$i',
          '  - nested $i',
          '',
        ],
      ];

      await show(tester, lines.join('\n'));

      expect(tester.takeException(), isNull);
      expect(find.text('Heading 0'), findsOneWidget);
    });

    testWidgets('follows a changed body and keeps one for the same one', (
      tester,
    ) async {
      await show(tester, '## One');
      expect(find.text('One'), findsOneWidget);

      await show(tester, '## Two');

      expect(find.text('One'), findsNothing);
      expect(find.text('Two'), findsOneWidget);
    });
  });
}
