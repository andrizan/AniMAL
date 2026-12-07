import 'dart:async';

import 'package:animal/core/config/env.dart';
import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/utils/date_utils.dart';
import 'package:animal/data/models/anilist/anilist_models.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/data/models/broadcast.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/detail/presentation/screens/anime_detail_page.dart';
import 'package:animal/features/detail/presentation/widgets/detail_sections.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:animal/shared/widgets/full_screen_image.dart';
import 'package:animal/shared/widgets/linked_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

class _Repo extends Fake implements AnimeRepository {
  final updates = <Map<String, Object?>>[];
  int removals = 0;
  int refreshes = 0;
  Exception? failure;
  AnimeDetail? refreshed;

  @override
  Future<MyListStatus> updateAnimeListStatus(
    int animeId, {
    WatchStatus? status,
    int? numWatchedEpisodes,
    int? score,
    bool? isRewatching,
    int? priority,
    int? rewatchValue,
    String? comments,
  }) async {
    final error = failure;
    if (error != null) throw error;
    updates.add({'status': status, 'eps': numWatchedEpisodes, 'score': score});
    return MyListStatus(
      status: status ?? WatchStatus.watching,
      numEpisodesWatched: numWatchedEpisodes,
      score: score,
    );
  }

  @override
  Future<void> deleteAnimeFromList(int animeId) async {
    final error = failure;
    if (error != null) throw error;
    removals++;
  }

  @override
  Future<AnimeDetail?> refreshAnimeDetail(int animeId) async {
    refreshes++;
    final error = failure;
    if (error != null) throw error;
    return refreshed;
  }
}

class _Notifications extends Fake implements AnimeNotificationService {
  @override
  bool get permissionGranted => true;

  @override
  Set<int> get notificationIds => const {};
}

AnimeDetail _detail({
  MyListStatus? list,
  int? episodes = 12,
  String status = 'finished_airing',
  List<AnimeVideo> videos = const [],
  List<MainPicture> pictures = const [],
}) => AnimeDetail(
  id: 1,
  title: 'Sousou no Frieren',
  mean: 9.314,
  rank: 1,
  numEpisodes: episodes,
  mediaType: 'tv',
  status: status,
  rating: 'pg_13',
  source: 'manga',
  synopsis: 'An elf outlives her party.',
  startDate: '2023-09-29',
  endDate: '2024-03-22',
  averageEpisodeDuration: 1560,
  startSeason: const StartSeason(year: 2023, season: 'fall'),
  broadcast: const Broadcast(dayOfWeek: 'friday', startTime: '23:00'),
  genres: const [
    Genre(id: 1, name: 'Adventure'),
    Genre(id: 2, name: 'Fantasy'),
  ],
  alternativeTitles: const AlternativeTitles(
    ja: '葬送のフリーレン',
    en: "Frieren: Beyond Journey's End",
    synonyms: ['Frieren', ''],
  ),
  relatedAnime: const [
    RelatedAnime(
      node: AnimeNode(id: 2, title: 'Frieren Season 2'),
      relationTypeFormatted: 'Sequel',
    ),
  ],
  myListStatus: list,
  videos: videos,
  pictures: pictures,
);

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> scrollTo(WidgetTester tester, Finder finder) =>
    tester.dragUntilVisible(
      finder,
      find.byType(CustomScrollView),
      const Offset(0, -300),
    );

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  late _Repo repo;

  Future<void> open(
    WidgetTester tester, {
    FutureOr<AnimeDetail?> Function()? detail,
    FutureOr<AniListAnimeExtra> Function()? extra,
  }) async {
    repo = _Repo();
    final overrides = <Override>[
      notificationServiceProvider.overrideWithValue(_Notifications()),
      animeRepositoryProvider.overrideWithValue(repo),
      animeDetailProvider(1)
          .overrideWith((ref) async => await (detail ?? _detail)()),
      anilistAnimeExtraProvider(1).overrideWith(
        (ref) async => await (extra ?? () => const AniListAnimeExtra())(),
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: overrides,
        child: const MaterialApp(home: AnimeDetailPage(animeId: 1)),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('states', () {
    testWidgets('shows a spinner while loading', (tester) async {
      final gate = Completer<AnimeDetail?>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationServiceProvider.overrideWithValue(_Notifications()),
            animeDetailProvider(1).overrideWith((ref) => gate.future),
            anilistAnimeExtraProvider(1)
                .overrideWith((ref) async => const AniListAnimeExtra()),
          ],
          child: const MaterialApp(home: AnimeDetailPage(animeId: 1)),
        ),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete(_detail());
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('reports an unknown anime', (tester) async {
      await open(tester, detail: () => null);

      expect(find.text('Anime not found'), findsOneWidget);
    });

    testWidgets('shows the error and retries', (tester) async {
      var fail = true;
      await open(
        tester,
        detail: () {
          if (fail) throw Exception('offline');
          return _detail();
        },
      );
      expect(find.text('Failed to load anime detail'), findsOneWidget);

      fail = false;
      await tapVisible(tester, find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Failed to load anime detail'), findsNothing);
      await scrollTo(tester, find.text('Synopsis'));
      expect(find.text('Synopsis'), findsOneWidget);
    });
  });

  group('information', () {
    testWidgets('shows the headline chips', (tester) async {
      await open(tester);

      expect(find.text('9.31'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('12 eps'), findsOneWidget);
      expect(find.text('TV'), findsOneWidget);
      expect(find.text('Finished'), findsOneWidget);
      expect(find.text('PG-13'), findsOneWidget);
    });

    testWidgets('hides the episode chip when the count is unknown', (
      tester,
    ) async {
      await open(tester, detail: () => _detail(episodes: 0));

      expect(find.textContaining('eps'), findsNothing);
    });

    testWidgets('lists alternative titles and skips empty synonyms', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('葬送のフリーレン'), findsOneWidget);

      await scrollTo(tester, find.text('Alternative Titles'));

      expect(find.text("Frieren: Beyond Journey's End"), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Synonym'), findsOneWidget);
      expect(find.text('Frieren'), findsOneWidget);
      expect(find.text('Japanese'), findsNothing);
    });

    testWidgets('shows the synopsis with the genres', (tester) async {
      await open(tester);
      await scrollTo(tester, find.text('Synopsis'));

      expect(find.text('An elf outlives her party.'), findsOneWidget);
      expect(find.text('Adventure'), findsOneWidget);
      expect(find.text('Fantasy'), findsOneWidget);
    });

    testWidgets('lists the facts in the information card', (tester) async {
      await open(tester);
      await scrollTo(tester, find.text('Information'));

      final local = convertJstBroadcastToLocal('friday', '23:00')!;
      expect(find.text('Broadcast'), findsOneWidget);
      expect(
        find.text(
          '${local.day[0].toUpperCase()}${local.day.substring(1)}s, '
          '${local.time} your time',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('JST'), findsNothing);
      expect(find.text('Aired'), findsOneWidget);
      expect(find.text('Sep 29, 2023 to Mar 22, 2024'), findsOneWidget);
      expect(find.text('Fall 2023'), findsOneWidget);
      expect(find.text('26 min per episode'), findsOneWidget);
      expect(find.text('Manga'), findsOneWidget);
    });

    testWidgets('a long synopsis is cut until Read more is tapped', (
      tester,
    ) async {
      final long = List.filled(60, 'word').join(' ');
      await open(tester, detail: () => _detail().copyWith(synopsis: long));
      await scrollTo(tester, find.text('Synopsis'));

      final text = find.descendant(
        of: find.byType(AboutCard),
        matching: find.byType(LinkedText),
      );
      final collapsed = tester.getSize(text).height;
      await tapVisible(tester, find.text('Read more'));
      final expanded = tester.getSize(text).height;

      expect(expanded, greaterThan(collapsed));
      expect(find.text('Show less'), findsOneWidget);
    });

    testWidgets('no alternative titles card when only Japanese is known', (
      tester,
    ) async {
      await open(
        tester,
        detail: () => _detail().copyWith(
          alternativeTitles: const AlternativeTitles(ja: '葬送のフリーレン'),
        ),
      );

      expect(find.text('葬送のフリーレン'), findsOneWidget);
      expect(find.text('Alternative Titles'), findsNothing);
    });

    testWidgets('a short synopsis has no Read more', (tester) async {
      await open(tester);
      await scrollTo(tester, find.text('Synopsis'));

      expect(find.text('Read more'), findsNothing);
    });

    testWidgets('without a synopsis the card is just the genres', (
      tester,
    ) async {
      await open(tester, detail: () => _detail().copyWith(synopsis: null));
      await scrollTo(tester, find.text('Genres'));

      expect(find.text('Synopsis'), findsNothing);
      expect(find.text('Adventure'), findsOneWidget);
    });

    testWidgets('shows score, rank, popularity and how many rated', (
      tester,
    ) async {
      await open(
        tester,
        detail: () =>
            _detail().copyWith(popularity: 42, numScoringUsers: 123456),
      );

      expect(find.text('9.31'), findsOneWidget);
      expect(find.text('123,456 ratings'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('Rank'), findsOneWidget);
      expect(find.text('#42'), findsOneWidget);
      expect(find.text('Popularity'), findsOneWidget);
    });

    testWidgets('leaves out the numbers MAL did not give', (tester) async {
      await open(
        tester,
        detail: () => _detail().copyWith(mean: null, rank: null),
      );

      expect(find.text('Rank'), findsNothing);
      expect(find.text('Popularity'), findsNothing);
      expect(find.text('Score'), findsNothing);
    });

    testWidgets('a broadcast without a time shows only the day', (
      tester,
    ) async {
      await open(
        tester,
        detail: () =>
            _detail().copyWith(broadcast: const Broadcast(dayOfWeek: 'friday')),
      );
      await tester.dragUntilVisible(
        find.text('Broadcast'),
        find.byType(CustomScrollView),
        const Offset(0, -300),
      );

      expect(find.text('Fridays'), findsOneWidget);
    });

    testWidgets('an unreadable broadcast time falls back to the JST text', (
      tester,
    ) async {
      await open(
        tester,
        detail: () => _detail().copyWith(
          broadcast: const Broadcast(dayOfWeek: 'friday', startTime: '??'),
        ),
      );
      await tester.dragUntilVisible(
        find.text('Broadcast'),
        find.byType(CustomScrollView),
        const Offset(0, -300),
      );

      expect(find.text('Fridays, ?? JST'), findsOneWidget);
    });

    testWidgets('a running anime says Airing and omits the end date', (
      tester,
    ) async {
      await open(tester, detail: () => _detail().copyWith(endDate: null));
      await scrollTo(tester, find.text('Information'));

      expect(find.text('Airing'), findsOneWidget);
      expect(find.text('Sep 29, 2023'), findsOneWidget);
      expect(find.text('Aired'), findsNothing);
    });

    testWidgets('lists related anime', (tester) async {
      await open(tester);
      await tester.dragUntilVisible(
        find.text('Related Anime'),
        find.byType(CustomScrollView),
        const Offset(0, -300),
      );

      expect(find.text('Frieren Season 2'), findsOneWidget);
      expect(find.text('Sequel'), findsOneWidget);
    });
  });

  group('order', () {
    testWidgets('puts what matters first and the reference material last', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 12000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await open(
        tester,
        detail: () => _detail(
          videos: const [AnimeVideo(id: 1, url: 'https://youtu.be/a')],
          pictures: const [MainPicture(medium: 'https://img.test/p.jpg')],
        ),
        extra: () => AniListAnimeExtra(
          nextAiring: AniListNextAiring(
            airingAt: DateTime.now().add(const Duration(hours: 5)),
            episode: 3,
            timeUntilAiring: 18000,
          ),
          studios: const [AniListStudio(id: 7, name: 'Madhouse')],
          externalLinks: const [
            AniListExternalLink(
              id: 1,
              url: 'https://official.test',
              site: 'Official Site',
              type: 'INFO',
            ),
          ],
          people: const AniListAnimePeople(
            characters: [AniListCharacter(id: 1, name: 'Frieren')],
            staff: [AniListStaff(id: 2, name: 'Keiichiro Saito')],
          ),
        ),
      );

      const order = [
        'Add to Watching',
        'Next Episode',
        'Synopsis',
        'Information',
        'Alternative Titles',
        'Characters & Voice Actors',
        'Staff',
        'Media',
        'Videos',
        'Gallery',
        'Related Anime',
        'External Links',
      ];
      final tops = [for (final t in order) tester.getTopLeft(find.text(t)).dy];

      expect(tops, orderedEquals([...tops]..sort()));
      expect(
        tester.getTopLeft(find.text('9.31')).dy,
        lessThan(tops.first),
        reason: 'the score summary comes before everything else',
      );
    });

    testWidgets('leaves out the videos and the gallery when MAL lists none', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 9000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await open(tester);

      expect(find.text('Videos'), findsNothing);
      expect(find.text('Gallery'), findsNothing);
    });

    testWidgets('leaves out videos whose address is not a web link', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 9000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await open(
        tester,
        detail: () => _detail(
          videos: const [AnimeVideo(id: 1, url: 'intent://x#Intent;end')],
          pictures: const [MainPicture()],
        ),
      );

      expect(find.text('Videos'), findsNothing);
      expect(find.text('Gallery'), findsNothing);
    });

    testWidgets('an in-list anime shows its progress before the synopsis', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 9000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await open(
        tester,
        detail: () => _detail(
          list: const MyListStatus(
            status: WatchStatus.watching,
            numEpisodesWatched: 3,
          ),
        ),
      );

      expect(
        tester.getTopLeft(find.text('Watching')).dy,
        lessThan(tester.getTopLeft(find.text('Synopsis')).dy),
      );
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
    });
  });

  group('my list card', () {
    const watching = MyListStatus(
      status: WatchStatus.watching,
      numEpisodesWatched: 5,
      score: 7,
    );

    testWidgets('is absent for an anime that is not in the list', (
      tester,
    ) async {
      await open(tester);

      expect(find.byTooltip('Change status'), findsNothing);
      expect(find.text('Add to Watching'), findsOneWidget);
    });

    testWidgets('shows status, progress and score', (tester) async {
      await open(tester, detail: () => _detail(list: watching));

      expect(find.text('Watching'), findsOneWidget);
      expect(find.byTooltip('Change status'), findsOneWidget);
      expect(find.text('5 / 12'), findsOneWidget);
      expect(find.text('Mark episode 6 watched'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('7'), findsWidgets);
      expect(find.text('Remove from List'), findsOneWidget);
    });

    testWidgets('the mark button advances one episode', (tester) async {
      await open(tester, detail: () => _detail(list: watching));

      await tapVisible(tester, find.text('Mark episode 6 watched'));
      await tester.pumpAndSettle();

      expect(repo.updates.last['eps'], 6);
      expect(find.text('Mark episode 7 watched'), findsOneWidget);
    });

    testWidgets('an unrated anime says so on the score button', (tester) async {
      await open(
        tester,
        detail: () =>
            _detail(list: const MyListStatus(status: WatchStatus.watching)),
      );

      expect(find.text('None'), findsOneWidget);
    });

    testWidgets('fits a narrow screen with large text', (tester) async {
      tester.view.physicalSize = const Size(960, 4000);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      await open(tester, detail: () => _detail(list: watching));

      expect(tester.takeException(), isNull);
      expect(find.text('Remove from List'), findsOneWidget);
    });

    testWidgets('+ and - change the watched episodes by one', (tester) async {
      await open(tester, detail: () => _detail(list: watching));

      await tapVisible(tester, find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(repo.updates.last['eps'], 6);
      expect(find.text('Episodes updated to 6'), findsOneWidget);

      await tapVisible(tester, find.byIcon(Icons.remove));
      await tester.pumpAndSettle();
      expect(repo.updates.last['eps'], 5);
    });

    testWidgets('- is disabled at zero episodes', (tester) async {
      await open(
        tester,
        detail: () => _detail(
          list: const MyListStatus(
            status: WatchStatus.watching,
            numEpisodesWatched: 0,
          ),
        ),
      );

      final minus = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.remove),
      );
      expect(minus.onPressed, isNull);
    });

    testWidgets('a completed entry reads as every episode watched', (
      tester,
    ) async {
      await open(
        tester,
        detail: () => _detail(
          list: const MyListStatus(
            status: WatchStatus.completed,
            numEpisodesWatched: 5,
          ),
        ),
      );

      expect(find.text('12 / 12'), findsOneWidget);
      expect(find.text('All episodes watched'), findsOneWidget);
      expect(find.textContaining('Mark episode'), findsNothing);
    });

    testWidgets('+ is disabled once every episode is watched', (tester) async {
      await open(
        tester,
        detail: () => _detail(
          list: const MyListStatus(
            status: WatchStatus.watching,
            numEpisodesWatched: 12,
          ),
        ),
      );

      final plus = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.add),
      );
      expect(plus.onPressed, isNull);
      expect(find.text('All episodes watched'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'All episodes watched'),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('changing the score saves it', (tester) async {
      await open(tester, detail: () => _detail(list: watching));

      await tapVisible(tester, find.byTooltip('Change score'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('9').last);
      await tester.pumpAndSettle();

      expect(repo.updates.last['score'], 9);
      expect(find.text('Score set to 9'), findsOneWidget);
    });

    testWidgets('tapping the current score clears it', (tester) async {
      await open(tester, detail: () => _detail(list: watching));

      await tapVisible(tester, find.byTooltip('Change score'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('7').last);
      await tester.pumpAndSettle();

      expect(repo.updates.last['score'], 0);
      expect(find.text('Score cleared'), findsOneWidget);
    });

    testWidgets('the status picker changes the status', (tester) async {
      await open(tester, detail: () => _detail(list: watching));

      await tapVisible(tester, find.byTooltip('Change status'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('On Hold'));
      await tester.pumpAndSettle();

      expect(repo.updates.last['status'], WatchStatus.onHold);
      expect(find.text('Status changed to On Hold'), findsOneWidget);
    });

    testWidgets('completing sends every episode of a finished anime', (
      tester,
    ) async {
      await open(tester, detail: () => _detail(list: watching));

      await tapVisible(tester, find.byTooltip('Change status'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Completed'));
      await tester.pumpAndSettle();

      expect(repo.updates.last['status'], WatchStatus.completed);
      expect(repo.updates.last['eps'], 12);
    });

    testWidgets('an airing anime cannot be marked completed', (tester) async {
      await open(
        tester,
        detail: () => _detail(list: watching, status: 'currently_airing'),
      );

      await tapVisible(tester, find.byTooltip('Change status'));
      await tester.pumpAndSettle();

      expect(find.text('Only available for finished anime'), findsOneWidget);
      await tapVisible(tester, find.text('Completed'));
      await tester.pumpAndSettle();
      expect(repo.updates, isEmpty);
    });

    testWidgets('a failed save is reported', (tester) async {
      await open(tester, detail: () => _detail(list: watching));
      repo.failure = Exception('server down');

      await tapVisible(tester, find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(find.textContaining('Failed:'), findsOneWidget);
    });
  });

  group('add and remove', () {
    testWidgets('adds the anime to Watching', (tester) async {
      await open(tester);

      await tapVisible(tester, find.text('Add to Watching'));
      await tester.pumpAndSettle();

      expect(repo.updates.single['status'], WatchStatus.watching);
      expect(find.text('Added to Watching'), findsOneWidget);
      expect(find.text('Remove from List'), findsOneWidget);
    });

    testWidgets('an anime that has not aired yet is added to Plan to Watch', (
      tester,
    ) async {
      await open(tester, detail: () => _detail(status: 'not_yet_aired'));

      expect(find.text('Add to Watching'), findsNothing);
      await tapVisible(tester, find.text('Add to Plan to Watch'));
      await tester.pumpAndSettle();

      expect(repo.updates.single['status'], WatchStatus.planToWatch);
      expect(find.text('Added to Plan to Watch'), findsOneWidget);
      expect(find.text('Remove from List'), findsOneWidget);
      expect(find.text('Plan to Watch'), findsWidgets);
    });

    testWidgets('an anime that is airing is added to Watching', (tester) async {
      await open(tester, detail: () => _detail(status: 'currently_airing'));

      await tapVisible(tester, find.text('Add to Watching'));
      await tester.pumpAndSettle();

      expect(repo.updates.single['status'], WatchStatus.watching);
    });

    testWidgets('a failed add of an unaired anime is reported and nothing '
        'changes', (tester) async {
      await open(tester, detail: () => _detail(status: 'not_yet_aired'));
      repo.failure = Exception('server down');

      await tapVisible(tester, find.text('Add to Plan to Watch'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Failed to add'), findsOneWidget);
      expect(find.text('Add to Plan to Watch'), findsOneWidget);
      expect(find.text('Added to Plan to Watch'), findsNothing);
    });

    testWidgets('removing asks for confirmation first', (tester) async {
      await open(
        tester,
        detail: () =>
            _detail(list: const MyListStatus(status: WatchStatus.watching)),
      );

      await tapVisible(tester, find.text('Remove from List'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Remove "Sousou no Frieren"'), findsOneWidget);
      await tapVisible(tester, find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repo.removals, 0);
    });

    testWidgets('confirming removes the anime', (tester) async {
      await open(
        tester,
        detail: () =>
            _detail(list: const MyListStatus(status: WatchStatus.watching)),
      );

      await tapVisible(tester, find.text('Remove from List'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Remove'));
      await tester.pumpAndSettle();

      expect(repo.removals, 1);
      expect(find.text('Removed from list'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 1000));
      await tester.pumpAndSettle();
      expect(find.text('Add to Watching'), findsOneWidget);
    });

    testWidgets('a failed add is reported and nothing changes', (tester) async {
      await open(tester);
      repo.failure = Exception('server down');

      await tapVisible(tester, find.text('Add to Watching'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Failed to add'), findsOneWidget);
      expect(find.text('Add to Watching'), findsOneWidget);
    });
  });

  group('AniList extras', () {
    AniListAnimeExtra people({int characters = 6, int staff = 6}) =>
        AniListAnimeExtra(
          people: AniListAnimePeople(
            characters: [
              for (var i = 1; i <= characters; i++)
                AniListCharacter(id: i, name: 'Character $i', role: 'MAIN'),
            ],
            staff: [
              for (var i = 1; i <= staff; i++)
                AniListStaff(id: i, name: 'Staff $i', role: 'Director'),
            ],
          ),
        );

    testWidgets('shows only four characters until See All is tapped', (
      tester,
    ) async {
      await open(tester, extra: people);
      await tester.dragUntilVisible(
        find.text('Characters & Voice Actors'),
        find.byType(CustomScrollView),
        const Offset(0, -300),
      );

      expect(find.text('Character 4'), findsOneWidget);
      expect(find.text('Character 5'), findsNothing);

      await tapVisible(tester, find.text('See All (6)'));
      expect(find.text('Character 6'), findsOneWidget);
      expect(find.text('Show Less'), findsOneWidget);
    });

    testWidgets('shows readable roles and the voice actor', (tester) async {
      await open(
        tester,
        extra: () => const AniListAnimeExtra(
          people: AniListAnimePeople(
            characters: [
              AniListCharacter(
                id: 1,
                name: 'Frieren',
                role: 'MAIN',
                voiceActors: [
                  AniListVoiceActor(
                    id: 9,
                    name: 'Atsumi Tanezaki',
                    language: 'Japanese',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await scrollTo(tester, find.text('Characters & Voice Actors'));

      expect(find.text('Main'), findsOneWidget);
      expect(find.text('Atsumi Tanezaki'), findsOneWidget);
      expect(find.text('Japanese'), findsOneWidget);
    });

    testWidgets('has no See All for four people or fewer', (tester) async {
      await open(tester, extra: () => people(characters: 4, staff: 2));

      expect(find.textContaining('See All'), findsNothing);
    });

    testWidgets('shows the next episode with its countdown', (tester) async {
      await open(
        tester,
        extra: () => AniListAnimeExtra(
          nextAiring: AniListNextAiring(
            airingAt: DateTime.now().add(const Duration(hours: 2, minutes: 1)),
            episode: 7,
            timeUntilAiring: 7260,
          ),
        ),
      );

      await scrollTo(tester, find.text('Next Episode'));
      expect(find.text('Next Episode'), findsOneWidget);
      expect(find.text('Episode 7'), findsOneWidget);
      expect(find.textContaining('2h 0m'), findsOneWidget);
      expect(find.text('Remind me before it airs'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
    });

    testWidgets('counts down from the air time, not from the stored seconds', (
      tester,
    ) async {
      await open(
        tester,
        extra: () => AniListAnimeExtra(
          nextAiring: AniListNextAiring(
            airingAt: DateTime.now().add(const Duration(hours: 5, minutes: 1)),
            episode: 7,
            timeUntilAiring: 3 * 86400,
          ),
        ),
      );

      await scrollTo(tester, find.text('Next Episode'));
      expect(find.textContaining('5h 0m'), findsOneWidget);
      expect(find.textContaining('3d'), findsNothing);
    });

    testWidgets('says Aired once the next episode has aired', (tester) async {
      await open(
        tester,
        extra: () => AniListAnimeExtra(
          nextAiring: AniListNextAiring(
            airingAt: DateTime.now().subtract(const Duration(hours: 3)),
            episode: 7,
            timeUntilAiring: 600,
          ),
        ),
      );

      await scrollTo(tester, find.text('Next Episode'));
      expect(find.text('Aired'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^in \d')), findsNothing);
    });

    testWidgets('the heading sits under the cover and the bar title is '
        'hidden while expanded', (tester) async {
      await open(tester);

      final titles = find.text('Sousou no Frieren');
      expect(titles, findsNWidgets(2));
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: titles.first, matching: find.byType(Opacity)),
      );
      expect(opacity.opacity, 0);
      expect(
        tester.getTopLeft(titles.last).dy,
        greaterThan(tester.getTopLeft(titles.first).dy),
      );
    });

    group('air time', () {
      // A moment well in the future so the countdown is stable.
      final airingAt = DateTime.now().toUtc().add(
        const Duration(days: 2, hours: 1, minutes: 7),
      );
      final slot = resolveAirSlot(nextAiringAt: airingAt)!;

      AniListAnimeExtra extra() => AniListAnimeExtra(
        nextAiring: AniListNextAiring(
          airingAt: airingAt,
          episode: 7,
          timeUntilAiring: airingAt
              .difference(DateTime.now().toUtc())
              .inSeconds,
        ),
      );

      testWidgets('Information and Next Episode show the same time', (
        tester,
      ) async {
        // _detail() has a MAL slot of Fridays 23:00 JST that disagrees.
        await open(tester, extra: extra);
        await scrollTo(tester, find.text('Information'));

        expect(find.text(weeklyAirSlotLabel(slot)), findsOneWidget);

        await scrollTo(tester, find.text('Next Episode'));
        expect(find.text(nextAirSlotLabel(slot)), findsOneWidget);
      });

      testWidgets('the MAL slot is not shown while AniList knows better', (
        tester,
      ) async {
        await open(
          tester,
          detail: () => _detail().copyWith(
            broadcast: const Broadcast(dayOfWeek: 'monday', startTime: '04:13'),
          ),
          extra: extra,
        );
        await scrollTo(tester, find.text('Information'));

        final mal = broadcastLabel(
          const Broadcast(dayOfWeek: 'monday', startTime: '04:13'),
        );
        expect(find.text(weeklyAirSlotLabel(slot)), findsOneWidget);
        expect(mal, isNot(weeklyAirSlotLabel(slot)));
        expect(find.text(mal), findsNothing);
      });

      testWidgets('a MAL-only broadcast keeps its own slot', (tester) async {
        await open(tester);
        await scrollTo(tester, find.text('Information'));

        expect(find.text(broadcastLabel(_detail().broadcast)), findsOneWidget);
      });

      testWidgets('AniList alone is enough to show a broadcast row', (
        tester,
      ) async {
        await open(
          tester,
          detail: () => _detail().copyWith(broadcast: null),
          extra: extra,
        );
        await scrollTo(tester, find.text('Information'));

        expect(find.text('Broadcast'), findsOneWidget);
        expect(find.text(weeklyAirSlotLabel(slot)), findsOneWidget);
      });
    });

    testWidgets('groups external links and names them by site', (tester) async {
      await open(
        tester,
        extra: () => const AniListAnimeExtra(
          externalLinks: [
            AniListExternalLink(
              id: 1,
              url: 'https://official.test',
              site: 'Official Site',
              type: 'INFO',
            ),
            AniListExternalLink(
              id: 2,
              url: 'https://crunchyroll.test',
              site: 'Crunchyroll',
              type: 'STREAMING',
            ),
            AniListExternalLink(
              id: 3,
              url: 'https://x.test',
              site: 'Twitter',
              type: 'SOCIAL',
            ),
          ],
        ),
      );

      await scrollTo(tester, find.text('External Links'));

      expect(find.text('External Links'), findsOneWidget);
      for (final site in ['Official Site', 'Crunchyroll', 'Twitter']) {
        expect(find.text(site), findsOneWidget, reason: site);
      }
    });

    testWidgets(
      'does not show an empty External Links header for unknown link types',
      (tester) async {
        await open(
          tester,
          extra: () => const AniListAnimeExtra(
            externalLinks: [
              AniListExternalLink(
                id: 1,
                url: 'https://x.test',
                site: 'Mystery',
              ),
            ],
          ),
        );

        expect(find.text('External Links'), findsNothing);
      },
    );

    testWidgets('shows the studios', (tester) async {
      await open(
        tester,
        extra: () => const AniListAnimeExtra(
          studios: [
            AniListStudio(id: 7, name: 'Madhouse', isAnimationStudio: true),
          ],
        ),
      );

      await scrollTo(tester, find.text('Studios'));

      expect(find.text('Studios'), findsOneWidget);
      expect(find.text('Madhouse'), findsOneWidget);
    });

    testWidgets('a failing extra does not break the page', (tester) async {
      await open(tester, extra: () => throw Exception('anilist down'));

      expect(find.text('Sousou no Frieren'), findsWidgets);
      expect(find.text('Next Episode'), findsNothing);
    });
  });

  group('cover and share', () {
    const cover = MainPicture(
      medium: 'https://img.test/m.jpg',
      large: 'https://img.test/l.jpg',
    );

    testWidgets('tapping the cover opens it full screen', (tester) async {
      await open(tester, detail: () => _detail().copyWith(mainPicture: cover));

      await tester.tapAt(const Offset(200, 150));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final viewer = tester.widget<FullScreenImageViewer>(
        find.byType(FullScreenImageViewer),
      );
      expect(viewer.imageUrl, 'https://img.test/l.jpg');
      expect(viewer.heroTag, 'anime_cover');
      expect(viewer.caption, 'Sousou no Frieren');
    });

    testWidgets('the full-screen cover can be closed again', (tester) async {
      await open(tester, detail: () => _detail().copyWith(mainPicture: cover));
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(FullScreenImageViewer), findsNothing);
      expect(find.byType(AnimeDetailPage), findsOneWidget);
    });

    testWidgets('an anime without a cover opens nothing', (tester) async {
      await open(tester);

      await tester.tapAt(const Offset(200, 150));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(FullScreenImageViewer), findsNothing);
    });

    testWidgets('a cover with only a small size opens nothing', (tester) async {
      await open(
        tester,
        detail: () => _detail().copyWith(
          mainPicture: const MainPicture(medium: 'https://img.test/m.jpg'),
        ),
      );

      await tester.tapAt(const Offset(200, 150));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(FullScreenImageViewer), findsNothing);
    });

    testWidgets('Share sends the title and the MyAnimeList link', (
      tester,
    ) async {
      const channel = MethodChannel('dev.fluttercommunity.plus/share');
      final shared = <Map<Object?, Object?>>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            shared.add(call.arguments as Map<Object?, Object?>);
            return 'dev.fluttercommunity.plus/share/success';
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await open(tester);

      await tester.tap(find.byTooltip('Share'));
      await tester.pumpAndSettle();

      expect(shared, hasLength(1));
      expect(shared.single['text'], 'Sousou no Frieren\n${Env.malAnimeUrl(1)}');
    });
  });

  group('pull to refresh', () {
    testWidgets('refreshes from the network and shows the new data', (
      tester,
    ) async {
      await open(tester);
      repo.refreshed = _detail().copyWith(title: 'Renamed Title');

      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(repo.refreshes, 1);
      expect(find.text('Renamed Title'), findsWidgets);
    });

    testWidgets('a failed refresh keeps the cached page and says so', (
      tester,
    ) async {
      await open(tester);
      repo.failure = Exception('offline');

      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text('Refresh failed, showing cached data'), findsOneWidget);
      expect(find.text('Sousou no Frieren'), findsWidgets);
    });
  });
}
