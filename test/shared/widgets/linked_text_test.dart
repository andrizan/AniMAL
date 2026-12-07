import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/widgets/linked_text.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _show(
  WidgetTester tester,
  String text, {
  int? maxLines,
  bool markdown = false,
  bool selectable = true,
  TextStyle? boldStyle,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: LinkedText(
        text,
        maxLines: maxLines,
        markdown: markdown,
        selectable: selectable,
        boldStyle: boldStyle,
      ),
    ),
  ),
);

List<TextSpan> _spans(WidgetTester tester) {
  final root = tester.widget<RichText>(find.byType(RichText).first).text;
  final content = (root as TextSpan).children!.single as TextSpan;
  return content.children!.cast<TextSpan>();
}

void _mockLauncher(WidgetTester tester, Object? Function(MethodCall) handler) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (call) async => handler(call),
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    ),
  );
}

Future<void> _tap(WidgetTester tester, String link) async {
  final span = _spans(tester).firstWhere((s) => s.text == link);
  (span.recognizer! as TapGestureRecognizer).onTap!();
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('underlines a link in the primary colour', (tester) async {
    await _show(tester, 'More at https://example.com today');
    final scheme = Theme.of(tester.element(find.byType(LinkedText)))
        .colorScheme;

    final spans = _spans(tester);
    expect(spans.map((s) => s.text), [
      'More at ',
      'https://example.com',
      ' today',
    ]);
    expect(spans[0].recognizer, isNull);
    expect(spans[1].recognizer, isA<TapGestureRecognizer>());
    expect(spans[1].style?.color, scheme.primary);
    expect(spans[1].style?.decoration, TextDecoration.underline);
    expect(spans[2].recognizer, isNull);
  });

  testWidgets('plain text has no tappable span', (tester) async {
    await _show(tester, 'No links here');

    expect(_spans(tester).single.recognizer, isNull);
  });

  testWidgets('tapping a link opens it in the external browser', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    _mockLauncher(tester, (call) {
      calls.add(call);
      return true;
    });
    await _show(tester, 'Go to https://example.com');

    await _tap(tester, 'https://example.com');

    expect(calls.single.method, 'launch');
    final args = calls.single.arguments as Map<Object?, Object?>;
    expect(args['url'], 'https://example.com');
    expect(args['useSafariVC'], false);
    expect(args['useWebView'], false);
    expect(find.text('Could not open the link'), findsNothing);
  });

  testWidgets('tapping a link that cannot open says so', (tester) async {
    _mockLauncher(tester, (_) => false);
    await _show(tester, 'Go to https://example.com');

    await _tap(tester, 'https://example.com');

    expect(find.text('Could not open the link'), findsOneWidget);
  });

  testWidgets('follows a changed text', (tester) async {
    await _show(tester, 'https://a.io');
    await _show(tester, 'plain now');

    expect(_spans(tester).single.text, 'plain now');
    expect(_spans(tester).single.recognizer, isNull);
  });

  group('markdown', () {
    testWidgets('draws bold, italic and struck runs', (tester) async {
      await _show(tester, '__Height:__ 164 *cm* ~~old~~', markdown: true);

      final spans = _spans(tester);
      expect(spans.map((s) => s.text), ['Height:', ' 164 ', 'cm', ' ', 'old']);
      expect(spans[0].style?.fontWeight, FontWeight.w700);
      expect(spans[1].style, isNull);
      expect(spans[2].style?.fontStyle, FontStyle.italic);
      expect(spans[4].style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('a bold link is bold, underlined and tappable', (tester) async {
      await _show(tester, '**[Gon](https://x.test/g)**', markdown: true);
      final scheme = Theme.of(tester.element(find.byType(LinkedText)))
          .colorScheme;

      final link = _spans(tester).single;
      expect(link.text, 'Gon');
      expect(link.recognizer, isA<TapGestureRecognizer>());
      expect(link.style?.fontWeight, FontWeight.w700);
      expect(link.style?.color, scheme.primary);
      expect(link.style?.decoration, TextDecoration.underline);
    });

    testWidgets('a struck link keeps both decorations', (tester) async {
      await _show(tester, '~~[Gon](https://x.test/g)~~', markdown: true);

      final decoration = _spans(tester).single.style?.decoration;
      expect(decoration?.contains(TextDecoration.underline), isTrue);
      expect(decoration?.contains(TextDecoration.lineThrough), isTrue);
    });

    testWidgets('without markdown the markers stay as written', (tester) async {
      await _show(tester, '__Height:__ 164 cm');

      expect(_spans(tester).single.text, '__Height:__ 164 cm');
    });

    testWidgets('draws an inline code run in monospace on a tonal fill', (
      tester,
    ) async {
      await _show(tester, 'Run `flutter test` now', markdown: true);
      final scheme = Theme.of(tester.element(find.byType(LinkedText)))
          .colorScheme;

      final spans = _spans(tester);

      expect(spans.map((s) => s.text), ['Run ', 'flutter test', ' now']);
      expect(spans[1].style?.fontFamily, 'monospace');
      expect(spans[1].style?.fontFamilyFallback, contains('Menlo'));
      expect(spans[1].style?.backgroundColor, scheme.surfaceContainerHigh);
      expect(spans[0].style, isNull);
    });

    testWidgets('code keeps bold and has no fill inside a link', (
      tester,
    ) async {
      await _show(tester, '**`a`** [`b`](https://x.test/b)', markdown: true);

      final spans = _spans(tester);

      expect(spans[0].text, 'a');
      expect(spans[0].style?.fontWeight, FontWeight.w700);
      expect(spans[0].style?.fontFamily, 'monospace');
      expect(spans[2].text, 'b');
      expect(spans[2].recognizer, isA<TapGestureRecognizer>());
      expect(spans[2].style?.backgroundColor, isNull);
    });

    testWidgets('a bold run takes the bold style it is given', (tester) async {
      const bold = TextStyle(fontSize: 14, fontWeight: FontWeight.w800);
      await _show(tester, 'a **b**', markdown: true, boldStyle: bold);

      final spans = _spans(tester);

      expect(spans[1].style?.fontWeight, FontWeight.w800);
      expect(spans[1].style?.fontSize, 14);
    });

    testWidgets('code without markdown stays as written', (tester) async {
      await _show(tester, 'Run `x`');

      expect(_spans(tester).single.text, 'Run `x`');
    });

    testWidgets('follows a switch to markdown', (tester) async {
      await _show(tester, '__a__');
      await _show(tester, '__a__', markdown: true);

      expect(_spans(tester).single.text, 'a');
      expect(_spans(tester).single.style?.fontWeight, FontWeight.w700);
    });
  });

  testWidgets('is selectable unless the caller selects', (tester) async {
    await _show(tester, 'text');
    expect(find.byType(SelectionArea), findsOneWidget);

    await _show(tester, 'text', selectable: false);
    expect(find.byType(SelectionArea), findsNothing);
    expect(find.text('text'), findsOneWidget);
  });

  group('AniList links open in the app', () {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    late List<MethodCall> launched;
    late _FakeAniList anilist;

    setUp(() {
      launched = [];
      anilist = _FakeAniList();
    });

    Future<void> openRouted(
      WidgetTester tester,
      String text, {
      bool withScope = true,
      bool aniListLinks = true,
    }) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher, (
        call,
      ) async {
        launched.add(call);
        return true;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          launcher,
          null,
        ),
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: LinkedText(
                text,
                markdown: true,
                aniListLinks: aniListLinks,
              ),
            ),
          ),
          GoRoute(
            path: '/character/:id',
            name: 'characterProfile',
            builder: (context, s) =>
                Scaffold(body: Text('CHARACTER ${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/staff/:id',
            name: 'staffProfile',
            builder: (context, s) =>
                Scaffold(body: Text('STAFF ${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/studio/:id',
            name: 'studioProfile',
            builder: (context, s) =>
                Scaffold(body: Text('STUDIO ${s.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/anime/:id',
            name: 'animeDetail',
            builder: (context, s) =>
                Scaffold(body: Text('ANIME ${s.pathParameters['id']}')),
          ),
        ],
      );
      final app = MaterialApp.router(routerConfig: router);
      await tester.pumpWidget(
        withScope
            ? ProviderScope(
                overrides: [anilistApiProvider.overrideWithValue(anilist)],
                child: app,
              )
            : app,
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapLink(WidgetTester tester) async {
      final link = _spans(tester).firstWhere((s) => s.recognizer != null);
      (link.recognizer! as TapGestureRecognizer).onTap!();
      await tester.pumpAndSettle();
    }

    testWidgets('a character page opens the character', (tester) async {
      await openRouted(
        tester,
        '[Gon](https://anilist.co/character/30/Gon-Freecss)',
      );

      await tapLink(tester);

      expect(find.text('CHARACTER 30'), findsOneWidget);
      expect(launched, isEmpty);
    });

    testWidgets('a staff page opens the staff member', (tester) async {
      await openRouted(tester, '[Saito](https://anilist.co/staff/95269)');

      await tapLink(tester);

      expect(find.text('STAFF 95269'), findsOneWidget);
      expect(launched, isEmpty);
    });

    testWidgets('a studio page opens the studio', (tester) async {
      await openRouted(tester, '[Madhouse](https://anilist.co/studio/11)');

      await tapLink(tester);

      expect(find.text('STUDIO 11'), findsOneWidget);
      expect(launched, isEmpty);
    });

    testWidgets('an anime page opens the anime by its MAL id', (tester) async {
      anilist.malIds[21] = 21;
      anilist.malIds[16498] = 25777;
      await openRouted(
        tester,
        '[Attack on Titan](https://anilist.co/anime/16498/Shingeki)',
      );

      await tapLink(tester);

      expect(anilist.asked, [16498]);
      expect(find.text('ANIME 25777'), findsOneWidget);
      expect(launched, isEmpty);
    });

    testWidgets('an anime with no MAL id goes to the browser', (tester) async {
      await openRouted(tester, '[Obscure](https://anilist.co/anime/999)');

      await tapLink(tester);

      expect(find.textContaining('ANIME'), findsNothing);
      expect(
        (launched.single.arguments as Map)['url'],
        'https://anilist.co/anime/999',
      );
    });

    testWidgets('a failed lookup goes to the browser too', (tester) async {
      anilist.failure = Exception('offline');
      await openRouted(tester, '[Show](https://anilist.co/anime/5)');

      await tapLink(tester);

      expect(
        (launched.single.arguments as Map)['url'],
        'https://anilist.co/anime/5',
      );
    });

    testWidgets('a manga page goes to the browser', (tester) async {
      await openRouted(tester, '[Manga](https://anilist.co/manga/30013)');

      await tapLink(tester);

      expect(launched, hasLength(1));
      expect(find.textContaining('CHARACTER'), findsNothing);
    });

    testWidgets('another site goes to the browser', (tester) async {
      await openRouted(tester, '[Site](https://example.com/character/30)');

      await tapLink(tester);

      expect(find.textContaining('CHARACTER'), findsNothing);
      expect(
        (launched.single.arguments as Map)['url'],
        'https://example.com/character/30',
      );
    });

    testWidgets('aniListLinks off sends an AniList link to the browser', (
      tester,
    ) async {
      await openRouted(
        tester,
        '[Gon](https://anilist.co/character/30/Gon-Freecss)',
        aniListLinks: false,
      );

      await tapLink(tester);

      expect(find.textContaining('CHARACTER'), findsNothing);
      expect(
        (launched.single.arguments as Map)['url'],
        'https://anilist.co/character/30/Gon-Freecss',
      );
    });

    testWidgets('an anime link without providers goes to the browser', (
      tester,
    ) async {
      await openRouted(
        tester,
        '[Show](https://anilist.co/anime/5)',
        withScope: false,
      );

      await tapLink(tester);

      expect(
        (launched.single.arguments as Map)['url'],
        'https://anilist.co/anime/5',
      );
    });
  });
}

class _FakeAniList extends Fake implements AniListClient {
  final asked = <int>[];
  final malIds = <int, int?>{};
  Exception? failure;

  @override
  Future<int?> getMalId(int anilistId) async {
    asked.add(anilistId);
    if (failure != null) throw failure!;
    return malIds[anilistId];
  }
}
