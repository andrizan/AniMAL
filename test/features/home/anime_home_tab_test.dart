import 'dart:async';

import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/data/local/airing_cache.dart';
import 'package:animal/data/local/anime_cache.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/home/presentation/widgets/anime_home_tab.dart';
import 'package:animal/shared/providers/airing_entry.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:animal/shared/widgets/anime_card.dart';
import 'package:animal/shared/widgets/empty_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/theme_fonts.dart';

class _Repo extends Fake implements AnimeRepository {
  final loads = <WatchStatus>[];
  final lists = <WatchStatus, List<Anime>>{};
  Completer<void>? gate;

  @override
  Future<List<Anime>> getUserAnimeList({
    WatchStatus status = WatchStatus.watching,
  }) async {
    loads.add(status);
    await gate?.future;
    return lists[status] ??
        [
          for (final (i, name) in ['Charlie', 'alpha', 'Bravo'].indexed)
            Anime(
              id: status.index * 10 + i,
              title: '$name ${status.label}',
              mean: 7.0 + i,
              numEpisodes: 30 - i,
              myListStatus: MyListStatus(status: status),
            ),
        ];
  }
}

class _Cache extends Fake implements AnimeCache {
  final invalidated = <(String, int, int)>[];

  @override
  Future<void> invalidateUserAnimeList(
    String status,
    int limit,
    int offset,
  ) async {
    invalidated.add((status, limit, offset));
  }
}

class _Airing extends Fake implements AiringRepository {
  int refreshes = 0;

  @override
  Future<Map<String, List<AiringEntry>>> refreshWeeklySchedule() async {
    refreshes++;
    return {};
  }
}

class _AiringCache extends Fake implements AiringCache {
  int syncs = 0;

  @override
  Future<void> syncMyListStatuses() async {
    syncs++;
  }
}

class _Notifications extends Fake implements AnimeNotificationService {
  @override
  bool get permissionGranted => true;

  @override
  Set<int> get notificationIds => const {};
}

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  late _Repo repo;
  late _Cache cache;
  late _Airing airing;
  late _AiringCache airingCache;

  Future<void> open(
    WidgetTester tester, [
    Map<String, Object> prefs = const {},
    Map<WatchStatus, List<Anime>> lists = const {},
    ThemeData? theme,
  ]) async {
    SharedPreferences.setMockInitialValues(prefs);
    repo = _Repo()..lists.addAll(lists);
    cache = _Cache();
    airing = _Airing();
    airingCache = _AiringCache();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(_Notifications()),
          airingByMalIdProvider.overrideWith((ref) async => {}),
          animeRepositoryProvider.overrideWithValue(repo),
          animeCacheProvider.overrideWithValue(cache),
          airingRepositoryProvider.overrideWithValue(airing),
          airingCacheProvider.overrideWithValue(airingCache),
        ],
        child: MaterialApp(
          theme: theme,
          home: const Scaffold(body: AnimeHomeTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> titles(WidgetTester tester) => tester
      .widgetList<AnimeCard>(find.byType(AnimeCard))
      .map((c) => c.anime.title.split(' ').first)
      .toList();

  Future<String?> pref(String key) async =>
      (await SharedPreferences.getInstance()).get(key)?.toString();

  testWidgets('shows the five status tabs', (tester) async {
    await open(tester);

    for (final label in [
      'Watching',
      'Plan to Watch',
      'On Hold',
      'Completed',
      'Dropped',
    ]) {
      expect(find.widgetWithText(Tab, label), findsOneWidget, reason: label);
    }
  });

  testWidgets('every tab but the selected one leads with its status dot', (
    tester,
  ) async {
    await open(tester);

    Finder dotOf(String label, Color color) => find.descendant(
      of: find.widgetWithText(Tab, label),
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).shape == BoxShape.circle &&
            (w.decoration as BoxDecoration).color == color,
      ),
    );
    final colors = StatusColors.of(tester.element(find.byType(AnimeHomeTab)));

    expect(dotOf('Watching', colors.listWatching), findsNothing);
    expect(dotOf('Plan to Watch', colors.listPlanToWatch), findsOneWidget);
    expect(dotOf('On Hold', colors.listOnHold), findsOneWidget);
    expect(dotOf('Completed', colors.listCompleted), findsOneWidget);
    expect(dotOf('Dropped', colors.listDropped), findsOneWidget);

    await tester.tap(find.widgetWithText(Tab, 'Completed'));
    await tester.pumpAndSettle();

    expect(dotOf('Watching', colors.listWatching), findsOneWidget);
    expect(dotOf('Completed', colors.listCompleted), findsNothing);
  });

  testWidgets('starts on Watching sorted by name, ascending', (tester) async {
    await open(tester);

    expect(repo.loads, [WatchStatus.watching]);
    expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    expect(find.text('Title'), findsOneWidget);
    expect(find.text('All airing'), findsOneWidget);
  });

  group('saved preferences', () {
    testWidgets('restore the sort field and direction', (tester) async {
      await open(tester, {'list_sort': 1, 'list_ascending': false});

      expect(find.text('Score'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
      expect(titles(tester), ['Bravo', 'alpha', 'Charlie']);
    });

    testWidgets('restore the airing filter', (tester) async {
      await open(tester, {'airing_filter': 1});

      expect(find.text('Airing'), findsOneWidget);
      expect(find.text('No anime here yet'), findsOneWidget);
    });

    testWidgets('keep the meaning of every sort saved before My score', (
      tester,
    ) async {
      for (final (index, label) in [
        (0, 'Title'),
        (1, 'Score'),
        (2, 'Episodes'),
        (3, 'Airing'),
      ]) {
        await open(tester, {'list_sort': index});

        expect(find.text(label), findsOneWidget, reason: 'list_sort $index');
      }
    });

    testWidgets('restore My score and Updated', (tester) async {
      for (final (index, label) in [(4, 'My score'), (5, 'Updated')]) {
        await open(tester, {'list_sort': index, 'list_ascending': false});

        expect(find.text(label), findsOneWidget, reason: 'list_sort $index');
        expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
      }
    });

    testWidgets('sort the stored lists by the restored option', (tester) async {
      await open(
        tester,
        {'list_sort': 4, 'list_ascending': false},
        {
          WatchStatus.watching: [
            const Anime(
              id: 1,
              title: 'Charlie',
              myListStatus: MyListStatus(
                status: WatchStatus.watching,
                score: 6,
              ),
            ),
            const Anime(id: 2, title: 'Delta'),
            const Anime(
              id: 3,
              title: 'Bravo',
              myListStatus: MyListStatus(
                status: WatchStatus.watching,
                score: 9,
              ),
            ),
          ],
        },
      );

      expect(titles(tester), ['Bravo', 'Charlie', 'Delta']);
    });

    testWidgets('an unknown sort falls back to Title, a filter is clamped', (
      tester,
    ) async {
      await open(tester, {'list_sort': 99, 'airing_filter': 99});

      expect(tester.takeException(), isNull);
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Upcoming'), findsOneWidget);
    });

    testWidgets('a sort saved as something else falls back to Title', (
      tester,
    ) async {
      for (final unknown in <Object>[-1, 6, 'Score', 1.5]) {
        await open(tester, {'list_sort': unknown});

        expect(tester.takeException(), isNull, reason: '$unknown');
        expect(find.text('Title'), findsOneWidget, reason: '$unknown');
        expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);
      }
    });
  });

  group('sorting controls', () {
    testWidgets('the sort menu flips the order and is remembered', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.text('Title'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descending'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward), findsNothing);
      expect(titles(tester), ['Charlie', 'Bravo', 'alpha']);
      expect(await pref('list_ascending'), 'false');
    });

    testWidgets('the sort menu reorders the list and is remembered', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.text('Title'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Episodes').last);
      await tester.pumpAndSettle();

      expect(titles(tester).first, 'Bravo');
      expect(await pref('list_sort'), '2');
      expect(find.text('Episodes'), findsOneWidget);
    });

    testWidgets('the sort menu lists the six fields, then the directions', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.text('Title'));
      await tester.pumpAndSettle();

      final labels = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(PopupMenuItem<Object>),
              matching: find.byType(Text),
            ),
          )
          .map((text) => text.data)
          .toList();
      expect(labels, [
        'Title',
        'Score',
        'Episodes',
        'Airing',
        'My score',
        'Updated',
        'Ascending',
        'Descending',
      ]);
    });

    testWidgets('My score and Updated are chosen and remembered', (
      tester,
    ) async {
      await open(tester);

      for (final (label, index) in [('My score', 4), ('Updated', 5)]) {
        await tester.tap(find.byTooltip('Sort by'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();

        expect(await pref('list_sort'), '$index');
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('the filter menu is remembered', (tester) async {
      await open(tester);

      await tester.tap(find.text('All airing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finished').last);
      await tester.pumpAndSettle();

      expect(await pref('airing_filter'), '2');
    });
  });

  testWidgets('opening another tab loads that status', (tester) async {
    await open(tester);

    await tester.tap(find.widgetWithText(Tab, 'Completed'));
    await tester.pumpAndSettle();

    expect(repo.loads, contains(WatchStatus.completed));
    expect(
      tester.widgetList<AnimeCard>(find.byType(AnimeCard)).first.anime.title,
      endsWith('Completed'),
    );
  });

  group('refresh', () {
    testWidgets('reloads the active list and syncs the stored week, '
        'leaving the schedule alone', (tester) async {
      await open(tester);
      final before = repo.loads.length;

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(repo.loads.length, greaterThan(before));
      expect(repo.loads.last, WatchStatus.watching);
      expect(cache.invalidated.single.$1, 'watching');
      expect(airingCache.syncs, 1);
      expect(airing.refreshes, 0);
    });

    testWidgets('shows a spinner and ignores taps while refreshing', (
      tester,
    ) async {
      await open(tester);
      repo.gate = Completer<void>();

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byIcon(Icons.refresh), findsNothing);
      final button = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Refresh',
      );
      expect(tester.widget<IconButton>(button).onPressed, isNull);

      repo.gate!.complete();
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.refresh), findsOneWidget);
      expect(airingCache.syncs, 1);
    });

    testWidgets('refreshes the tab that is open, not always Watching', (
      tester,
    ) async {
      await open(tester);
      await tester.ensureVisible(find.widgetWithText(Tab, 'Dropped'));
      await tester.tap(find.widgetWithText(Tab, 'Dropped'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(cache.invalidated.single.$1, 'dropped');
    });
  });
  group('find in list', () {
    final catalogue = [
      const Anime(
        id: 1,
        title: 'Shingeki no Kyojin',
        alternativeTitles: AlternativeTitles(
          en: 'Attack on Titan',
          ja: '進撃の巨人',
          synonyms: ['AoT'],
        ),
      ),
      const Anime(
        id: 2,
        title: 'Shōwa Genroku Rakugo Shinjū',
        alternativeTitles: AlternativeTitles(en: 'Descending Stories'),
      ),
      const Anime(id: 3, title: 'Bocchi the Rock!'),
    ];

    Finder field() => find.byType(TextField);

    Future<void> openFind(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Find in list'));
      await tester.pumpAndSettle();
    }

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(field(), text);
      await tester.pump();
    }

    String inField(WidgetTester tester) =>
        tester.widget<TextField>(field()).controller!.text;

    testWidgets('the field stays out of the way until asked for', (
      tester,
    ) async {
      await open(tester);

      expect(field(), findsNothing);
      expect(find.byTooltip('Find in list'), findsOneWidget);
      expect(find.byIcon(Icons.find_in_page_outlined), findsOneWidget);
    });

    testWidgets('opens a focused pill field named after the tab', (
      tester,
    ) async {
      await open(tester);

      await openFind(tester);

      expect(field(), findsOneWidget);
      expect(find.text('Find in Watching'), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).focusNode,
        isA<FocusNode>().having((n) => n.hasFocus, 'hasFocus', isTrue),
      );
      expect(find.byTooltip('Clear'), findsNothing);
    });

    testWidgets('opening it again keeps the text and focuses it', (
      tester,
    ) async {
      await open(tester);
      await openFind(tester);
      await type(tester, 'bra');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      await openFind(tester);

      expect(inField(tester), 'bra');
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).focusNode,
        isA<FocusNode>().having((n) => n.hasFocus, 'hasFocus', isTrue),
      );
      expect(titles(tester), ['Bravo']);
    });

    testWidgets('filters as the text changes, without a request', (
      tester,
    ) async {
      await open(tester);
      final loads = repo.loads.length;
      await openFind(tester);

      await tester.enterText(field(), 'bra');
      await tester.pump();

      expect(titles(tester), ['Bravo']);
      await type(tester, 'a');
      expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);
      await type(tester, 'ph');
      expect(titles(tester), ['alpha']);
      expect(repo.loads.length, loads);
      expect(cache.invalidated, isEmpty);
    });

    testWidgets('matches the main, English and Japanese titles and synonyms', (
      tester,
    ) async {
      await open(tester, const {}, {WatchStatus.watching: catalogue});
      await openFind(tester);

      for (final (query, id) in [
        ('kyojin', 1),
        ('attack on', 1),
        ('進撃', 1),
        ('aot', 1),
        ('descending', 2),
        ('rakugo', 2),
        ('rock', 3),
      ]) {
        await type(tester, query);

        expect(
          tester.widgetList<AnimeCard>(find.byType(AnimeCard)).single.anime.id,
          id,
          reason: query,
        );
      }
    });

    testWidgets('ignores case and accents', (tester) async {
      await open(tester, const {}, {WatchStatus.watching: catalogue});
      await openFind(tester);

      for (final query in ['SHOWA', 'shōwa', 'ShInJu', 'DESCENDING stories']) {
        await type(tester, query);

        expect(
          tester.widgetList<AnimeCard>(find.byType(AnimeCard)).single.anime.id,
          2,
          reason: query,
        );
      }
    });

    testWidgets('works together with the sort and the airing filter', (
      tester,
    ) async {
      Anime show(int id, String title, double mean, String status) =>
          Anime(id: id, title: title, mean: mean, status: status);
      await open(
        tester,
        {'list_sort': 1, 'list_ascending': false, 'airing_filter': 1},
        {
          WatchStatus.watching: [
            show(1, 'Naruto', 8, 'currently_airing'),
            show(2, 'Nana', 9.5, 'finished_airing'),
            show(3, 'Naruto Shippuden', 9, 'currently_airing'),
            show(4, 'Bleach', 8.5, 'currently_airing'),
          ],
        },
      );
      expect(titles(tester), ['Naruto', 'Bleach', 'Naruto']);
      await openFind(tester);

      await type(tester, 'na');

      expect(
        tester
            .widgetList<AnimeCard>(find.byType(AnimeCard))
            .map((c) => c.anime.id),
        [3, 1],
      );
    });

    testWidgets('is not saved', (tester) async {
      await open(tester);
      await openFind(tester);

      await type(tester, 'bra');

      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });

    testWidgets('Clear empties the field, keeps it open and shows everything', (
      tester,
    ) async {
      await open(tester);
      await openFind(tester);
      await type(tester, 'bra');

      await tester.tap(find.byTooltip('Clear'));
      await tester.pumpAndSettle();

      expect(inField(tester), isEmpty);
      expect(find.byTooltip('Clear'), findsNothing);
      expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).focusNode,
        isA<FocusNode>().having((n) => n.hasFocus, 'hasFocus', isTrue),
      );
    });

    testWidgets('Close hides the field and brings the whole list back', (
      tester,
    ) async {
      await open(tester);
      await openFind(tester);
      await type(tester, 'bra');

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(field(), findsNothing);
      expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);

      await openFind(tester);

      expect(inField(tester), isEmpty);
      expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);
    });

    testWidgets('changing tab empties the text and names the new tab', (
      tester,
    ) async {
      await open(tester);
      await openFind(tester);
      await type(tester, 'bra');
      expect(titles(tester), ['Bravo']);

      await tester.tap(find.widgetWithText(Tab, 'Completed'));
      await tester.pumpAndSettle();

      expect(field(), findsOneWidget);
      expect(inField(tester), isEmpty);
      expect(find.text('Find in Completed'), findsOneWidget);
      expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);

      await type(tester, 'char');
      expect(titles(tester), ['Charlie']);

      await tester.ensureVisible(find.widgetWithText(Tab, 'Watching'));
      await tester.tap(find.widgetWithText(Tab, 'Watching'));
      await tester.pumpAndSettle();

      expect(inField(tester), isEmpty);
      expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);
    });

    testWidgets('a swipe to the next tab empties the text too', (tester) async {
      await open(tester);
      await openFind(tester);
      await type(tester, 'bra');

      await tester.fling(
        find.byType(AnimeCard).first,
        const Offset(-600, 0),
        1500,
      );
      await tester.pumpAndSettle();

      expect(find.text('Find in Plan to Watch'), findsOneWidget);
      expect(inField(tester), isEmpty);
      expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);
    });

    testWidgets('keeps the filtered list while the tab slides away', (
      tester,
    ) async {
      await open(tester);
      await openFind(tester);
      await type(tester, 'bra');

      await tester.tap(find.widgetWithText(Tab, 'Completed'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(inField(tester), 'bra');
      expect(
        tester
            .widgetList<AnimeCard>(find.byType(AnimeCard))
            .where((c) => c.anime.title.endsWith('Watching'))
            .map((c) => c.anime.title.split(' ').first),
        ['Bravo'],
      );
      await tester.pumpAndSettle();
    });

    group('with nothing to show', () {
      testWidgets('says so and offers Clear', (tester) async {
        await open(tester);
        await openFind(tester);

        await type(tester, 'zzz');

        expect(find.byType(AnimeCard), findsNothing);
        expect(find.text('No matches'), findsOneWidget);
        expect(find.text('Try another title'), findsOneWidget);
        expect(find.byType(EmptyView), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Clear'), findsOneWidget);
        expect(find.text('No anime here yet'), findsNothing);
      });

      testWidgets('Clear brings the list back and empties the field', (
        tester,
      ) async {
        await open(tester);
        await openFind(tester);
        await type(tester, 'zzz');

        await tester.tap(find.widgetWithText(FilledButton, 'Clear'));
        await tester.pumpAndSettle();

        expect(find.text('No matches'), findsNothing);
        expect(inField(tester), isEmpty);
        expect(titles(tester), ['alpha', 'Bravo', 'Charlie']);
      });

      testWidgets('typing again finds the list again', (tester) async {
        await open(tester);
        await openFind(tester);
        await type(tester, 'zzz');

        await type(tester, 'alp');

        expect(find.text('No matches'), findsNothing);
        expect(titles(tester), ['alpha']);
      });

      testWidgets('an empty list or filter keeps its own message', (
        tester,
      ) async {
        await open(tester, {'airing_filter': 1});
        await openFind(tester);

        await type(tester, 'zzz');

        expect(find.text('No anime here yet'), findsOneWidget);
        expect(find.text('No matches'), findsNothing);
      });
    });

    testWidgets('pull to refresh still reloads the open tab', (tester) async {
      await open(tester);
      await openFind(tester);
      await type(tester, 'bra');
      final before = repo.loads.length;

      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(cache.invalidated.single.$1, 'watching');
      expect(repo.loads.length, greaterThan(before));
      expect(titles(tester), ['Bravo']);
    });

    testWidgets('a new query starts at the top and clearing it comes back', (
      tester,
    ) async {
      final many = [
        for (var i = 1; i <= 40; i++)
          Anime(id: i, title: 'Show ${i.toString().padLeft(2, '0')}'),
      ];
      await open(tester, const {}, {WatchStatus.watching: many});
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      final scrolled = tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position
          .pixels;
      expect(scrolled, greaterThan(500));
      await openFind(tester);

      await type(tester, 'show');

      expect(find.text('Show 01'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -1500));
      await tester.pumpAndSettle();
      await type(tester, 'show 1');
      expect(find.text('Show 10'), findsOneWidget);

      await type(tester, '');

      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).last)
            .position
            .pixels,
        scrolled,
      );
    });

    group('controls', () {
      testWidgets('are 48px targets with a tooltip', (tester) async {
        await open(tester, const {}, const {}, buildLightTheme());
        await openFind(tester);
        await type(tester, 'bra');

        for (final tooltip in ['Find in list', 'Clear', 'Refresh']) {
          final size = tester.getSize(find.byTooltip(tooltip));
          expect(size.width, greaterThanOrEqualTo(48), reason: tooltip);
          expect(size.height, greaterThanOrEqualTo(48), reason: tooltip);
        }
        expect(
          tester.getSize(find.widgetWithText(TextButton, 'Close')).height,
          greaterThanOrEqualTo(48),
        );
      });

      testWidgets('the field is a 52px card-coloured pill', (tester) async {
        await open(tester, const {}, const {}, buildLightTheme());
        await openFind(tester);

        final pill = find.ancestor(of: field(), matching: find.byType(Card));
        final card = tester.widget<Card>(pill);

        expect(tester.getSize(pill).height, 52);
        expect(card.shape, isA<StadiumBorder>());
        expect(find.byIcon(Icons.search), findsOneWidget);
      });

      testWidgets('the find button is marked while the field is open', (
        tester,
      ) async {
        await open(tester);
        IconButton button() => tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.find_in_page_outlined),
        );
        expect(button().isSelected, isFalse);

        await openFind(tester);
        expect(button().isSelected, isTrue);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(button().isSelected, isFalse);
      });

      testWidgets('the filter row holds its four controls at large text', (
        tester,
      ) async {
        tester.view
          ..physicalSize = const Size(360, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        for (final scale in [1, 1.15, 1.3, 1.5]) {
          tester.platformDispatcher.textScaleFactorTestValue = scale.toDouble();
          await open(
            tester,
            {'list_sort': 2, 'airing_filter': 3},
            const {},
            buildLightTheme(),
          );

          expect(tester.takeException(), isNull, reason: 'x$scale');
          for (final tooltip in [
            'Sort by',
            'Filter by airing status',
            'Find in list',
            'Refresh',
          ]) {
            final rect = tester.getRect(find.byTooltip(tooltip));
            expect(
              rect.right,
              lessThanOrEqualTo(360),
              reason: '$tooltip x$scale',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(48),
              reason: '$tooltip x$scale',
            );
          }
        }
      });

      testWidgets('fit a compact phone in both themes', (tester) async {
        tester.view
          ..physicalSize = const Size(360, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        for (final theme in [buildLightTheme(), buildDarkTheme()]) {
          await open(tester, const {}, const {}, theme);
          await openFind(tester);
          await type(tester, 'bra');

          expect(tester.takeException(), isNull);
          expect(titles(tester), ['Bravo']);
        }
      });
    });
  });
}
