import 'dart:async';

import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/features/search/domain/search_filters.dart';
import 'package:animal/features/search/presentation/screens/anime_search_page.dart';
import 'package:animal/features/search/presentation/widgets/recent_searches.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:animal/shared/widgets/anime_card.dart';
import 'package:animal/shared/widgets/empty_view.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo extends Fake implements AnimeRepository {
  final searches = <String>[];
  final limits = <int>[];
  Exception? searchFailure;
  Exception? rankingFailure;
  List<Anime> ranking = [const Anime(id: 100, title: 'Top Ranked')];
  Map<String, List<Anime>> results = {};
  Completer<List<Anime>>? gate;

  @override
  Future<List<Anime>> getAnimeRanking({
    String rankingType = 'all',
    int limit = 20,
  }) async {
    final error = rankingFailure;
    if (error != null) throw error;
    return ranking;
  }

  @override
  Future<List<Anime>> searchAnime(String query, {int limit = 20}) async {
    searches.add(query);
    limits.add(limit);
    final error = searchFailure;
    if (error != null) throw error;
    if (gate != null) return await gate!.future;
    return results[query] ?? const <Anime>[];
  }
}

class _Notifications extends Fake implements AnimeNotificationService {
  @override
  bool get permissionGranted => true;

  @override
  Set<int> get notificationIds => const {};
}

void main() {
  late _Repo repo;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          notificationServiceProvider.overrideWithValue(_Notifications()),
          animeRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: AnimeSearchPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField), query);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _Repo();
  });

  testWidgets('starts with the ranking instead of an empty page', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Search anime'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.text('Top ranking'), findsOneWidget);
    expect(find.text('MyAnimeList'), findsOneWidget);
    expect(find.text('Top Ranked'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(repo.searches, isEmpty);
  });

  testWidgets('the ranking heading is a section title next to a chip', (
    tester,
  ) async {
    await open(tester);

    final theme = Theme.of(tester.element(find.text('Top ranking')));
    expect(
      tester.widget<Text>(find.text('Top ranking')).style?.fontSize,
      theme.textTheme.headlineSmall?.fontSize,
    );
    expect(
      find.ancestor(
        of: find.text('MyAnimeList'),
        matching: find.byType(InfoChip),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the ranking badge uses the MAL rank when known', (tester) async {
    repo.ranking = [
      const Anime(id: 100, title: 'First', rank: 7),
      const Anime(id: 101, title: 'Second'),
    ];
    await open(tester);

    expect(find.text('#7'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
  });

  testWidgets('shows the results of a submitted query', (tester) async {
    repo.results['frieren'] = [
      const Anime(id: 1, title: 'Sousou no Frieren'),
      const Anime(id: 2, title: 'Frieren Special'),
    ];
    await open(tester);

    await search(tester, 'frieren');

    expect(repo.searches, ['frieren']);
    expect(find.byType(AnimeCard), findsNWidgets(2));
    expect(find.text('Top Ranked'), findsNothing);
    expect(find.text('Top ranking'), findsNothing);
    expect(find.textContaining('#'), findsNothing);
  });

  testWidgets('typing alone does not search until it is submitted', (
    tester,
  ) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'frieren');
    await tester.pump(const Duration(seconds: 1));

    expect(repo.searches, isEmpty);
  });

  testWidgets('says so when nothing matches', (tester) async {
    await open(tester);

    await search(tester, 'zzzz');

    expect(find.text('No results'), findsOneWidget);
  });

  group('a short query', () {
    testWidgets('one letter is explained instead of searched', (tester) async {
      await open(tester);

      await search(tester, 'f');

      expect(find.text('Type at least 2 characters'), findsOneWidget);
      expect(find.text('Failed to load results'), findsNothing);
      expect(find.text('Top Ranked'), findsNothing);
      expect(repo.searches, isEmpty);
    });

    testWidgets('counts letters, not spaces around them', (tester) async {
      await open(tester);

      await search(tester, '  f ');

      expect(find.text('Type at least 2 characters'), findsOneWidget);
      expect(repo.searches, isEmpty);
    });

    testWidgets('two letters are searched', (tester) async {
      repo.results['fx'] = [const Anime(id: 1, title: 'FX Senshi Kurumi-chan')];
      await open(tester);

      await search(tester, 'fx');

      expect(find.text('Type at least 2 characters'), findsNothing);
      expect(repo.searches, ['fx']);
      expect(find.text('FX Senshi Kurumi-chan'), findsOneWidget);
    });

    testWidgets('searches once it is long enough', (tester) async {
      repo.results['fx'] = [const Anime(id: 1, title: 'FX Senshi Kurumi-chan')];
      await open(tester);
      await search(tester, 'f');

      await search(tester, 'fx');

      expect(find.text('Type at least 2 characters'), findsNothing);
      expect(repo.searches, ['fx']);
    });

    testWidgets('the clear button still brings back the ranking', (
      tester,
    ) async {
      await open(tester);
      await search(tester, 'f');

      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();

      expect(find.text('Type at least 2 characters'), findsNothing);
      expect(find.text('Top Ranked'), findsOneWidget);
    });
  });

  group('a failed search says why', () {
    DioException dio(DioExceptionType type, {int? status}) => DioException(
      requestOptions: RequestOptions(),
      type: type,
      response: status == null
          ? null
          : Response<void>(
              requestOptions: RequestOptions(),
              statusCode: status,
            ),
    );

    testWidgets('offline', (tester) async {
      repo.searchFailure = dio(DioExceptionType.connectionError);
      await open(tester);

      await search(tester, 'frieren');

      expect(
        find.text('No connection. Check your internet and try again.'),
        findsOneWidget,
      );
    });

    testWidgets('rejected by MyAnimeList', (tester) async {
      repo.searchFailure = dio(DioExceptionType.badResponse, status: 400);
      await open(tester);

      await search(tester, 'frieren');

      expect(
        find.text('MyAnimeList did not accept that request.'),
        findsOneWidget,
      );
    });

    testWidgets('MyAnimeList having trouble', (tester) async {
      repo.searchFailure = dio(DioExceptionType.badResponse, status: 503);
      await open(tester);

      await search(tester, 'frieren');

      expect(
        find.text(
          'MyAnimeList is having trouble right now. Try again in a bit.',
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('shows a spinner while searching', (tester) async {
    repo.gate = Completer<List<Anime>>();
    await open(tester);

    await tester.enterText(find.byType(TextField), 'slow');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.gate!.complete([const Anime(id: 1, title: 'Late result')]);
    await tester.pumpAndSettle();
    expect(find.text('Late result'), findsOneWidget);
  });

  testWidgets('reports a failed search and retries it', (tester) async {
    repo.results['frieren'] = [const Anime(id: 1, title: 'Sousou no Frieren')];
    repo.searchFailure = Exception('offline');
    await open(tester);

    await search(tester, 'frieren');
    expect(find.text('Failed to load results'), findsOneWidget);

    repo.searchFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Failed to load results'), findsNothing);
    expect(find.text('Sousou no Frieren'), findsOneWidget);
  });

  testWidgets('the clear button brings back the ranking', (tester) async {
    repo.results['frieren'] = [const Anime(id: 1, title: 'Sousou no Frieren')];
    await open(tester);
    await search(tester, 'frieren');
    expect(find.byIcon(Icons.clear), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();

    expect(find.text('Top Ranked'), findsOneWidget);
    expect(find.byIcon(Icons.clear), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('has no clear button before anything is searched', (
    tester,
  ) async {
    await open(tester);

    expect(find.byIcon(Icons.clear), findsNothing);
  });

  group('filters', () {
    final thisYear = DateTime.now().year;
    final catalogue = [
      Anime(
        id: 1,
        title: 'Frieren Series',
        mediaType: 'tv',
        status: 'finished_airing',
        startYear: thisYear - 3,
      ),
      Anime(
        id: 2,
        title: 'Frieren Film',
        mediaType: 'movie',
        status: 'finished_airing',
        startYear: thisYear,
      ),
      Anime(
        id: 3,
        title: 'Frieren Sequel',
        mediaType: 'tv',
        status: 'not_yet_aired',
        startYear: thisYear + 1,
      ),
      Anime(
        id: 4,
        title: 'Frieren Weekly',
        mediaType: 'tv',
        status: 'currently_airing',
        startYear: thisYear,
      ),
      const Anime(id: 5, title: 'Frieren Mystery'),
    ];

    void expectShown(List<String> titles) {
      expect(find.byType(AnimeCard), findsNWidgets(titles.length));
      for (final title in titles) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
    }

    Future<void> pick<T extends Object>(
      WidgetTester tester,
      String tooltip,
      String label,
    ) async {
      await tester.ensureVisible(find.byTooltip(tooltip).first);
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
      final item = find.widgetWithText(PopupMenuItem<T>, label);
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    Color? pillColor(WidgetTester tester, String tooltip) => tester
        .widget<Card>(
          find.descendant(
            of: find.byTooltip(tooltip),
            matching: find.byType(Card),
          ),
        )
        .color;

    Future<void> searchFrieren(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(800, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repo.results['frieren'] = catalogue;
      await open(tester);
      await search(tester, 'frieren');
    }

    testWidgets('are not offered on the ranking', (tester) async {
      await open(tester);

      expect(find.text('All formats'), findsNothing);
      expect(find.text('Any status'), findsNothing);
      expect(find.text('Any year'), findsNothing);
    });

    testWidgets('are not offered for a query that is too short', (
      tester,
    ) async {
      await open(tester);

      await search(tester, 'f');

      expect(find.text('All formats'), findsNothing);
    });

    testWidgets('appear once a search is active and go with it', (
      tester,
    ) async {
      await searchFrieren(tester);

      expect(find.text('All formats'), findsOneWidget);
      expect(find.text('Any status'), findsOneWidget);
      expect(find.text('Any year'), findsOneWidget);
      expect(find.text('Clear filters'), findsNothing);
      expectShown([for (final a in catalogue) a.title]);

      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();

      expect(find.text('All formats'), findsNothing);
    });

    testWidgets('the format menu lists every format with a check on the '
        'current one', (tester) async {
      await searchFrieren(tester);

      await tester.tap(find.byTooltip('Filter by format'));
      await tester.pumpAndSettle();

      for (final label in [
        'All formats',
        'TV',
        'Movie',
        'OVA',
        'ONA',
        'Special',
        'Music',
      ]) {
        expect(
          find.widgetWithText(PopupMenuItem<SearchFormat>, label),
          findsOneWidget,
          reason: label,
        );
      }
      expect(
        find.descendant(
          of: find.byType(PopupMenuItem<SearchFormat>),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.widgetWithText(PopupMenuItem<SearchFormat>, 'All formats'),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a format keeps only anime of that format', (tester) async {
      await searchFrieren(tester);

      await pick<SearchFormat>(tester, 'Filter by format', 'Movie');

      expectShown(['Frieren Film']);
      expect(find.text('Clear filters'), findsOneWidget);
    });

    testWidgets('a status keeps only anime with that status', (tester) async {
      await searchFrieren(tester);

      await pick<SearchStatus>(tester, 'Filter by status', 'Airing');

      expectShown(['Frieren Weekly']);

      await pick<SearchStatus>(tester, 'Filter by status', 'Upcoming');

      expectShown(['Frieren Sequel']);
    });

    testWidgets('the year menu runs from next year down to 1960', (
      tester,
    ) async {
      await searchFrieren(tester);

      await tester.tap(find.byTooltip('Filter by year'));
      await tester.pumpAndSettle();

      final labels = [
        for (final item in tester.widgetList<PopupMenuItem<int>>(
          find.byType(PopupMenuItem<int>),
        ))
          ((item.child! as Row).children.first as Expanded).child as Text,
      ].map((text) => text.data).toList();
      expect(labels.first, 'Any year');
      expect(labels[1], '${thisYear + 1}');
      expect(labels[2], '$thisYear');
      expect(labels.last, '1960');
      expect(labels, hasLength(thisYear + 1 - 1960 + 2));
    });

    testWidgets('a year keeps only anime that started that year', (
      tester,
    ) async {
      await searchFrieren(tester);

      await pick<int>(tester, 'Filter by year', '$thisYear');

      expectShown(['Frieren Film', 'Frieren Weekly']);
      expect(find.text('$thisYear'), findsOneWidget);
    });

    testWidgets('the oldest year can be reached by scrolling the menu', (
      tester,
    ) async {
      repo.results['frieren'] = [
        const Anime(id: 1, title: 'Oldie', startYear: 1960),
        const Anime(id: 2, title: 'Newer', startYear: 2000),
      ];
      await open(tester);
      await search(tester, 'frieren');

      await pick<int>(tester, 'Filter by year', '1960');

      expectShown(['Oldie']);
    });

    testWidgets('filters combine and anime missing a value drop out', (
      tester,
    ) async {
      await searchFrieren(tester);

      await pick<SearchFormat>(tester, 'Filter by format', 'TV');
      await pick<int>(tester, 'Filter by year', '$thisYear');

      expectShown(['Frieren Weekly']);
      expect(find.text('Frieren Mystery'), findsNothing);
    });

    testWidgets('a pill is filled only while its filter is set', (
      tester,
    ) async {
      await searchFrieren(tester);
      final primary = Theme.of(tester.element(find.byType(AnimeSearchPage)))
          .colorScheme
          .primaryContainer;

      expect(pillColor(tester, 'Filter by format'), isNot(primary));

      await pick<SearchFormat>(tester, 'Filter by format', 'TV');

      expect(pillColor(tester, 'Filter by format'), primary);
      expect(pillColor(tester, 'Filter by status'), isNot(primary));
      expect(pillColor(tester, 'Filter by year'), isNot(primary));

      await pick<SearchFormat>(tester, 'Filter by format', 'All formats');

      expect(pillColor(tester, 'Filter by format'), isNot(primary));
    });

    testWidgets('Clear filters drops them all and brings the results back', (
      tester,
    ) async {
      await searchFrieren(tester);
      await pick<SearchFormat>(tester, 'Filter by format', 'Movie');
      await pick<SearchStatus>(tester, 'Filter by status', 'Finished');
      await pick<int>(tester, 'Filter by year', '$thisYear');
      expectShown(['Frieren Film']);

      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();

      expect(find.text('Clear filters'), findsNothing);
      expect(find.text('All formats'), findsOneWidget);
      expect(find.text('Any status'), findsOneWidget);
      expect(find.text('Any year'), findsOneWidget);
      expectShown([for (final a in catalogue) a.title]);
    });

    testWidgets('ask MAL for 100 results while one is set, 20 otherwise', (
      tester,
    ) async {
      await searchFrieren(tester);
      expect(repo.limits, [20]);

      await pick<SearchFormat>(tester, 'Filter by format', 'TV');
      expect(repo.limits, [20, 100]);

      await pick<SearchStatus>(tester, 'Filter by status', 'Finished');
      expect(repo.limits, [20, 100], reason: 'one request serves every filter');
      expect(repo.searches, ['frieren', 'frieren']);

      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(repo.limits, [20, 100], reason: 'the first search is remembered');
    });

    testWidgets('stay while another query is searched', (tester) async {
      repo.results['bleach'] = [
        const Anime(id: 10, title: 'Bleach Series', mediaType: 'tv'),
        const Anime(id: 11, title: 'Bleach Film', mediaType: 'movie'),
      ];
      await searchFrieren(tester);
      await pick<SearchFormat>(tester, 'Filter by format', 'Movie');

      await search(tester, 'bleach');

      expectShown(['Bleach Film']);
      expect(
        find.descendant(
          of: find.byTooltip('Filter by format'),
          matching: find.text('Movie'),
        ),
        findsOneWidget,
      );
      expect(find.text('Clear filters'), findsOneWidget);
      expect(repo.limits.last, 100);
    });

    testWidgets('stay across clearing the field, which is not filtered', (
      tester,
    ) async {
      await searchFrieren(tester);
      await pick<SearchFormat>(tester, 'Filter by format', 'Movie');

      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();

      expect(find.text('Top Ranked'), findsOneWidget);
      expect(find.text('All formats'), findsNothing);

      await search(tester, 'frieren');

      expectShown(['Frieren Film']);
    });

    testWidgets('are reset when the page is closed and opened again', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(800, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repo.results['frieren'] = catalogue;
      await tester.pumpWidget(
        ProviderScope(
          retry: noProviderRetry,
          overrides: [
            notificationServiceProvider.overrideWithValue(_Notifications()),
            animeRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AnimeSearchPage(),
                    ),
                  ),
                  child: const Text('Open search'),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> visit() async {
        await tester.tap(find.text('Open search'));
        await tester.pumpAndSettle();
      }

      await visit();
      await search(tester, 'frieren');
      await pick<SearchFormat>(tester, 'Filter by format', 'Movie');
      expectShown(['Frieren Film']);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await visit();
      await search(tester, 'frieren');

      expect(find.text('Clear filters'), findsNothing);
      expect(find.text('All formats'), findsOneWidget);
      expectShown([for (final a in catalogue) a.title]);
    });

    testWidgets('are applied to a short query as well', (tester) async {
      repo.results['fx'] = [
        const Anime(id: 1, title: 'FX Series', mediaType: 'tv'),
        const Anime(id: 2, title: 'FX Film', mediaType: 'movie'),
      ];
      await open(tester);
      await search(tester, 'fx');

      await pick<SearchFormat>(tester, 'Filter by format', 'Movie');

      expectShown(['FX Film']);
    });

    testWidgets('empty out the list and the page says how to recover', (
      tester,
    ) async {
      await searchFrieren(tester);

      await pick<SearchFormat>(tester, 'Filter by format', 'Music');

      expect(find.byType(AnimeCard), findsNothing);
      expect(find.text('No results'), findsOneWidget);
      expect(find.text('Try removing a filter'), findsOneWidget);
      final button = find.descendant(
        of: find.byType(EmptyView),
        matching: find.text('Clear filters'),
      );
      expect(button, findsOneWidget);

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text('No results'), findsNothing);
      expectShown([for (final a in catalogue) a.title]);
    });

    testWidgets('a search that finds nothing at all does not blame them', (
      tester,
    ) async {
      await open(tester);
      await search(tester, 'zzzz');
      await pick<SearchFormat>(tester, 'Filter by format', 'TV');

      expect(find.text('No results'), findsOneWidget);
      expect(find.text('Try removing a filter'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(EmptyView),
          matching: find.text('Clear filters'),
        ),
        findsNothing,
      );
      expect(find.text('Clear filters'), findsOneWidget);
    });

    testWidgets('a plain search with nothing found has no hint', (
      tester,
    ) async {
      await open(tester);

      await search(tester, 'zzzz');

      expect(find.text('No results'), findsOneWidget);
      expect(find.text('Try removing a filter'), findsNothing);
    });

    testWidgets('a failed filtered search can be retried', (tester) async {
      await searchFrieren(tester);
      repo.searchFailure = Exception('offline');

      await pick<SearchFormat>(tester, 'Filter by format', 'Movie');
      expect(find.text('Failed to load results'), findsOneWidget);

      repo.searchFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expectShown(['Frieren Film']);
    });

    testWidgets('fit a compact phone and keep Clear filters in reach', (
      tester,
    ) async {
      await searchFrieren(tester);
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      await pick<SearchFormat>(tester, 'Filter by format', 'Special');
      await pick<SearchStatus>(tester, 'Filter by status', 'Upcoming');
      await pick<int>(tester, 'Filter by year', '${thisYear + 1}');

      final clear = find.widgetWithText(TextButton, 'Clear filters');
      expect(tester.takeException(), isNull);
      expect(tester.getRect(clear).right, lessThanOrEqualTo(360));
      expect(tester.getRect(clear).left, greaterThanOrEqualTo(0));
      for (final tooltip in [
        'Filter by format',
        'Filter by status',
        'Filter by year',
      ]) {
        expect(tester.getSize(find.byTooltip(tooltip).first).height, 48);
      }
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(find.text('Clear filters'), findsNothing);
    });
  });

  group('recent searches', () {
    const key = 'search_history';

    Future<List<String>?> saved() async =>
        (await SharedPreferences.getInstance()).getStringList(key);

    void remember(List<String> queries) =>
        SharedPreferences.setMockInitialValues({key: queries});

    testWidgets('are not shown before anything was searched', (tester) async {
      await open(tester);

      expect(find.text('Recent searches'), findsNothing);
      expect(find.text('Clear'), findsNothing);
      expect(find.text('Top Ranked'), findsOneWidget);
    });

    testWidgets('a submitted search is saved and listed above the ranking', (
      tester,
    ) async {
      repo.results['frieren'] = [
        const Anime(id: 1, title: 'Sousou no Frieren'),
      ];
      await open(tester);
      await search(tester, 'frieren');

      expect(find.text('Recent searches'), findsNothing);
      expect(await saved(), ['frieren']);

      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();

      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.text('frieren'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Recent searches')).dy,
        lessThan(tester.getTopLeft(find.text('Top ranking')).dy),
      );
      expect(
        tester.getTopLeft(find.text('frieren')).dy,
        lessThan(tester.getTopLeft(find.text('Top ranking')).dy),
      );
      expect(find.text('Top Ranked'), findsOneWidget);
    });

    testWidgets('are shown when the page opens, newest first', (tester) async {
      remember(['naruto', 'bleach', 'frieren']);
      await open(tester);

      expect(find.text('Recent searches'), findsOneWidget);
      final tops = [
        for (final q in ['naruto', 'bleach', 'frieren'])
          tester.getTopLeft(find.text(q)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.byTooltip('Remove'), findsNWidgets(3));
    });

    testWidgets('tapping a row fills the field and searches it', (
      tester,
    ) async {
      remember(['naruto', 'bleach']);
      repo.results['bleach'] = [const Anime(id: 5, title: 'Bleach TYBW')];
      await open(tester);

      await tester.tap(find.text('bleach'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'bleach',
      );
      expect(repo.searches, ['bleach']);
      expect(find.text('Bleach TYBW'), findsOneWidget);
      expect(find.text('Recent searches'), findsNothing);
      expect(find.text('Top Ranked'), findsNothing);
      expect(await saved(), ['bleach', 'naruto']);
    });

    testWidgets('searching again puts a repeated query in front, once', (
      tester,
    ) async {
      remember(['naruto', 'bleach']);
      await open(tester);

      await search(tester, 'BLEACH');
      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();

      expect(await saved(), ['BLEACH', 'naruto']);
      expect(find.byTooltip('Remove'), findsNWidgets(2));
      expect(find.text('BLEACH'), findsOneWidget);
    });

    testWidgets('a query too short to search is not saved', (tester) async {
      await open(tester);

      await search(tester, 'f');
      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();

      expect(find.text('Recent searches'), findsNothing);
      expect(await saved(), isNull);
    });

    testWidgets('Remove forgets one query', (tester) async {
      remember(['naruto', 'bleach', 'frieren']);
      await open(tester);

      await tester.tap(find.byTooltip('Remove').at(1));
      await tester.pumpAndSettle();

      expect(find.text('bleach'), findsNothing);
      expect(find.text('naruto'), findsOneWidget);
      expect(find.text('frieren'), findsOneWidget);
      expect(find.byTooltip('Remove'), findsNWidgets(2));
      expect(await saved(), ['naruto', 'frieren']);
    });

    testWidgets('removing the last one takes the whole section away', (
      tester,
    ) async {
      remember(['naruto']);
      await open(tester);

      await tester.tap(find.byTooltip('Remove'));
      await tester.pumpAndSettle();

      expect(find.text('Recent searches'), findsNothing);
      expect(find.text('Top ranking'), findsOneWidget);
    });

    testWidgets('Clear forgets everything and leaves the ranking', (
      tester,
    ) async {
      remember(['naruto', 'bleach']);
      await open(tester);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(find.text('Recent searches'), findsNothing);
      expect(find.text('naruto'), findsNothing);
      expect(find.text('Top Ranked'), findsOneWidget);
      expect(await saved(), isEmpty);
    });

    testWidgets('rows have a hairline between them and 48px targets', (
      tester,
    ) async {
      remember(['naruto', 'bleach', 'frieren']);
      await open(tester);

      expect(
        find.descendant(
          of: find.byType(RecentSearches),
          matching: find.byType(Divider),
        ),
        findsNWidgets(2),
      );
      for (var i = 0; i < 3; i++) {
        final size = tester.getSize(find.byTooltip('Remove').at(i));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      final row = find.ancestor(
        of: find.text('naruto'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(row.first).height, greaterThanOrEqualTo(48));
    });

    testWidgets('a long query stays on one line', (tester) async {
      remember(['x' * 300]);
      await open(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Recent searches'), findsOneWidget);
    });

    testWidgets('stay while the ranking cannot load', (tester) async {
      remember(['naruto']);
      repo.rankingFailure = Exception('offline');
      await open(tester);

      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.text('naruto'), findsOneWidget);
      expect(find.text('Failed to load results'), findsOneWidget);

      repo.rankingFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Top Ranked'), findsOneWidget);
      expect(find.text('Recent searches'), findsOneWidget);
    });

    testWidgets('fit a compact phone with the full ten', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      remember([for (var i = 1; i <= 10; i++) 'query number $i']);
      await open(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('query number 1'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Top ranking'),
        300,
        scrollable: find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('Top ranking'), findsOneWidget);
    });
  });
}
