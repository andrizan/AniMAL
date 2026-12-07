import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/core/utils/date_utils.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/anime_detail.dart' show Genre;
import 'package:animal/data/models/broadcast.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/detail/presentation/widgets/detail_sections.dart'
    show broadcastLabel;
import 'package:animal/shared/providers/airing_entry.dart';
import 'package:animal/shared/widgets/anime_card.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

class _Notifications extends Fake implements AnimeNotificationService {
  new(this.ids);

  final Set<int> ids;

  @override
  bool get permissionGranted => true;

  @override
  Set<int> get notificationIds => Set.unmodifiable(ids);
}

class _AiringLikeHeader extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('20:00', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(width: AppSpacing.sm),
        const Flexible(child: InfoChip(label: 'Episode 12', dense: true)),
      ],
    );
  }
}

void main() {
  Future<void> pumpCard(
    WidgetTester tester,
    Anime anime, {
    Widget? header,
    Widget? tag,
    Widget? trailing,
    AiringEntry? nextAiring,
    int? rank,
    String? note,
    bool showListStatus = true,
    Size coverSize = AnimeCard.defaultCoverSize,
    VoidCallback? onTap,
    Set<int> notifying = const {},
    GoRouter? router,
    ThemeData? theme,
    double textScale = 1,
  }) async {
    final card = AnimeCard(
      anime: anime,
      header: header,
      tag: tag,
      trailing: trailing,
      nextAiring: nextAiring,
      rank: rank,
      note: note,
      showListStatus: showListStatus,
      coverSize: coverSize,
      onTap: onTap,
    );
    Widget scaled(BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    );
    final app = router != null
        ? MaterialApp.router(routerConfig: router)
        : MaterialApp(
            theme: theme,
            builder: scaled,
            home: Scaffold(body: card),
          );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(
            _Notifications(notifying),
          ),
        ],
        child: app,
      ),
    );
    await tester.pump();
  }

  Anime anime({
    String title = 'Frieren',
    String? status,
    String? mediaType,
    String? rating,
    double? mean,
    int? episodes,
    List<Genre> genres = const [],
    MyListStatus? list,
    Broadcast? broadcast,
    AlternativeTitles? alt,
    int id = 1,
  }) => Anime(
    id: id,
    title: title,
    status: status,
    mediaType: mediaType,
    rating: rating,
    mean: mean,
    numEpisodes: episodes,
    genres: genres,
    myListStatus: list,
    broadcast: broadcast,
    alternativeTitles: alt,
  );

  group('title area', () {
    testWidgets('shows the title and the Japanese title when present', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(alt: const AlternativeTitles(ja: '葬送のフリーレン')),
      );

      expect(find.text('Frieren'), findsOneWidget);
      expect(find.text('葬送のフリーレン'), findsOneWidget);
    });

    testWidgets('hides an empty Japanese title', (tester) async {
      await pumpCard(tester, anime());
      final withoutTitles = find.byType(Text).evaluate().length;

      await pumpCard(tester, anime(alt: const AlternativeTitles(ja: '')));

      expect(find.byType(Text).evaluate().length, withoutTitles);
    });
  });

  group('meta line', () {
    testWidgets('joins the media type, episodes and airing status', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(status: 'currently_airing', mediaType: 'tv', episodes: 12),
      );

      expect(find.text('TV · 12 eps · Airing'), findsOneWidget);
    });

    testWidgets('leaves out what is unknown', (tester) async {
      await pumpCard(
        tester,
        anime(status: 'finished_airing', mediaType: 'movie'),
      );
      expect(find.text('Movie · Finished'), findsOneWidget);

      await pumpCard(tester, anime(status: 'not_yet_aired'));
      expect(find.text('Upcoming'), findsOneWidget);
    });

    testWidgets('keeps the rating and genres off the card', (tester) async {
      await pumpCard(
        tester,
        anime(
          rating: 'pg_13',
          genres: const [Genre(id: 1, name: 'Action')],
        ),
      );

      expect(find.text('PG-13'), findsNothing);
      expect(find.text('Action'), findsNothing);
    });
  });

  group('scores and progress', () {
    testWidgets('shows the MAL score with one decimal', (tester) async {
      await pumpCard(tester, anime(mean: 9.3));

      expect(find.text('9.3'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    });

    testWidgets('shows the personal score only when it is above zero', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(
          mean: 8,
          list: const MyListStatus(status: WatchStatus.completed, score: 9),
        ),
      );
      expect(find.text('You 9'), findsOneWidget);

      await pumpCard(
        tester,
        anime(
          mean: 8,
          list: const MyListStatus(status: WatchStatus.completed, score: 0),
        ),
      );
      expect(find.textContaining('You'), findsNothing);
    });

    testWidgets('shows a progress bar with watched over total episodes', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(
          episodes: 28,
          list: const MyListStatus(
            status: WatchStatus.watching,
            numEpisodesWatched: 12,
          ),
        ),
      );

      expect(find.text('12 / 28'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, closeTo(12 / 28, 0.001));
      expect(bar.semanticsLabel, '12 of 28 episodes watched');
    });

    testWidgets('a completed entry shows every episode watched', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(
          episodes: 12,
          list: const MyListStatus(
            status: WatchStatus.completed,
            numEpisodesWatched: 5,
          ),
        ),
      );

      expect(find.text('12 / 12'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, 1);
      expect(bar.semanticsLabel, '12 of 12 episodes watched');
    });

    testWidgets('the bar is 10px, in the colour of the list status', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(
          episodes: 12,
          list: const MyListStatus(
            status: WatchStatus.onHold,
            numEpisodesWatched: 4,
          ),
        ),
      );

      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      final context = tester.element(find.byType(LinearProgressIndicator));
      expect(bar.minHeight, 10);
      expect(bar.color, StatusColors.of(context).listOnHold);
      expect(
        bar.backgroundColor,
        Theme.of(context).colorScheme.surfaceContainer,
      );
    });

    testWidgets('shows only the episode count when not in the list', (
      tester,
    ) async {
      await pumpCard(tester, anime(episodes: 28));

      expect(find.text('28 eps'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows no episode text when the count is unknown', (
      tester,
    ) async {
      await pumpCard(tester, anime());

      expect(find.textContaining('ep'), findsNothing);
    });

    testWidgets('the personal score is a pill on the primary container', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(list: const MyListStatus(status: WatchStatus.watching, score: 9)),
      );

      final scheme = Theme.of(tester.element(find.text('You 9'))).colorScheme;
      final pill = tester.widget<Container>(
        find
            .ancestor(of: find.text('You 9'), matching: find.byType(Container))
            .first,
      );
      expect(
        (pill.decoration! as BoxDecoration).color,
        scheme.primaryContainer,
      );
      expect(
        tester.widget<Text>(find.text('You 9')).style!.color,
        scheme.onPrimaryContainer,
      );
    });

    testWidgets('shows the personal list status chip', (tester) async {
      await pumpCard(
        tester,
        anime(list: const MyListStatus(status: WatchStatus.onHold)),
      );

      expect(find.text('On Hold'), findsOneWidget);
    });

    testWidgets('has no list chip when the anime is not in the list', (
      tester,
    ) async {
      await pumpCard(tester, anime());

      for (final s in WatchStatus.values) {
        expect(find.text(s.label), findsNothing);
      }
    });

    testWidgets('the list chip can be left out where the list is implied', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(list: const MyListStatus(status: WatchStatus.onHold)),
        showListStatus: false,
      );

      expect(find.text('On Hold'), findsNothing);
    });
  });

  testWidgets('lines up with the page gutter', (tester) async {
    await pumpCard(tester, anime());

    expect(
      tester.widget<Card>(find.byType(Card)).margin,
      const EdgeInsets.symmetric(
        vertical: AppSpacing.sm,
        horizontal: AppSpacing.page,
      ),
    );
  });

  testWidgets('two cards stand 16px apart', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(_Notifications({})),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AnimeCard(anime: anime(title: 'First')),
                AnimeCard(anime: anime(id: 2, title: 'Second')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    Rect surface(int index) => tester.getRect(
      find
          .descendant(
            of: find.byType(Card).at(index),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(surface(1).top - surface(0).bottom, 16);
  });

  testWidgets('the menu button is a 48px target in the top right corner', (
    tester,
  ) async {
    await pumpCard(tester, anime());

    final button = find.byTooltip('Edit list entry');
    final surface = tester.getRect(
      find
          .descendant(of: find.byType(Card), matching: find.byType(Material))
          .first,
    );
    expect(tester.getSize(button), const Size.square(48));
    expect(surface.right - tester.getTopRight(button).dx, AppSpacing.xs);
    expect(tester.getTopRight(button).dy - surface.top, AppSpacing.xs);
  });

  testWidgets('the menu button does not push the details down', (tester) async {
    await pumpCard(tester, anime(mean: 8.1));

    final title = tester.getRect(find.text('Frieren'));
    final score = tester.getRect(find.text('8.1'));
    expect(score.top - title.bottom, lessThan(12));
  });

  group('broadcast time', () {
    testWidgets('shows a converted time when the broadcast has a start time', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(
          broadcast: const Broadcast(dayOfWeek: 'monday', startTime: '23:00'),
        ),
      );

      expect(find.byIcon(Icons.access_time), findsOneWidget);
    });

    testWidgets('shows nothing without a broadcast time', (tester) async {
      await pumpCard(
        tester,
        anime(broadcast: const Broadcast(dayOfWeek: 'monday')),
      );

      expect(find.byIcon(Icons.access_time), findsNothing);
    });
  });

  group('air time', () {
    // 2026-10-16 14:00 UTC, a Friday evening in Japan.
    final airingAt = DateTime.utc(2026, 10, 16, 14, 26);
    const malSlot = Broadcast(dayOfWeek: 'monday', startTime: '04:13');

    AiringEntry next() => AiringEntry(
      anilistId: 1,
      malId: 1,
      title: 'Frieren',
      airingAt: airingAt,
      episode: 5,
      timeUntilAiring: 90000,
    );

    String shown(WidgetTester tester) {
      final footer = find.byIcon(Icons.access_time);
      expect(footer, findsOneWidget);
      final row = find.ancestor(of: footer, matching: find.byType(Row)).first;
      return tester
          .widgetList<Text>(
            find.descendant(of: row, matching: find.byType(Text)),
          )
          .single
          .data!;
    }

    testWidgets('the next AniList airing wins over the MAL slot', (
      tester,
    ) async {
      await pumpCard(tester, anime(broadcast: malSlot), nextAiring: next());

      final fromAniList = shortAirSlotLabel(
        resolveAirSlot(nextAiringAt: airingAt)!,
      );
      final fromMal = shortAirSlotLabel(
        convertJstBroadcastToLocal('monday', '04:13')!,
      );
      expect(fromAniList, isNot(fromMal));
      expect(shown(tester), fromAniList);
      expect(find.text(fromMal), findsNothing);
    });

    testWidgets('shows the same time as the detail page would', (tester) async {
      await pumpCard(tester, anime(broadcast: malSlot), nextAiring: next());

      final slot = resolveAirSlot(nextAiringAt: airingAt)!;
      expect(shown(tester), shortAirSlotLabel(slot));
      expect(
        broadcastLabel(malSlot, nextAiringAt: airingAt),
        weeklyAirSlotLabel(slot),
      );
    });

    testWidgets('shows the AniList time even without a MAL broadcast', (
      tester,
    ) async {
      await pumpCard(tester, anime(), nextAiring: next());

      expect(
        shown(tester),
        shortAirSlotLabel(resolveAirSlot(nextAiringAt: airingAt)!),
      );
    });

    testWidgets('falls back to the MAL slot without an AniList airing', (
      tester,
    ) async {
      await pumpCard(tester, anime(broadcast: malSlot));

      expect(
        shown(tester),
        shortAirSlotLabel(convertJstBroadcastToLocal('monday', '04:13')!),
      );
    });

    testWidgets('a start time without a weekday still shows a time', (
      tester,
    ) async {
      await pumpCard(
        tester,
        anime(broadcast: const Broadcast(startTime: '23:00')),
      );

      expect(shown(tester), convertJstToLocal('23:00'));
    });

    testWidgets('shows no time at all without either source', (tester) async {
      await pumpCard(tester, anime());

      expect(find.byIcon(Icons.access_time), findsNothing);
    });
  });

  group('notification bell', () {
    testWidgets('shows for an airing anime that has a reminder', (
      tester,
    ) async {
      await pumpCard(tester, anime(status: 'currently_airing'), notifying: {1});

      expect(find.byIcon(Icons.notifications_active), findsOneWidget);
    });

    testWidgets('is hidden once the anime has finished airing', (tester) async {
      await pumpCard(tester, anime(status: 'finished_airing'), notifying: {1});

      expect(find.byIcon(Icons.notifications_active), findsNothing);
    });

    testWidgets('is hidden without a reminder', (tester) async {
      await pumpCard(tester, anime(status: 'currently_airing'));

      expect(find.byIcon(Icons.notifications_active), findsNothing);
    });
  });

  group('trailing and next airing', () {
    testWidgets('renders a trailing widget', (tester) async {
      await pumpCard(tester, anime(), trailing: const Text('TRAILING'));

      expect(find.text('TRAILING'), findsOneWidget);
    });
  });

  group('header, rank and note', () {
    testWidgets('a header goes above the title and keeps the edit button', (
      tester,
    ) async {
      await pumpCard(tester, anime(), header: const Text('HEADER'));

      expect(find.text('HEADER'), findsOneWidget);
      expect(find.text('Frieren'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('HEADER')).dy,
        lessThan(tester.getTopLeft(find.text('Frieren')).dy),
      );
      expect(find.byIcon(Icons.more_vert), findsOneWidget);
    });

    testWidgets('a rank is shown as a badge on the cover', (tester) async {
      await pumpCard(tester, anime(), rank: 3);

      expect(find.text('#3'), findsOneWidget);
    });

    testWidgets(
      'the rank badge is at least 30px square, on the primary container',
      (tester) async {
        await pumpCard(tester, anime(), rank: 3);

        final badge = find.ancestor(
          of: find.text('#3'),
          matching: find.byType(Container),
        );
        final scheme = Theme.of(tester.element(badge.first)).colorScheme;
        expect(tester.getSize(badge.first).height, 30);
        expect(tester.getSize(badge.first).width, greaterThanOrEqualTo(30));
        expect(
          (tester.widget<Container>(badge.first).decoration! as BoxDecoration)
              .color,
          scheme.primaryContainer,
        );
        expect(find.bySemanticsLabel(RegExp('Rank 3')), findsOneWidget);
      },
    );

    testWidgets('the cover is 84x120 with a soft shadow', (tester) async {
      await pumpCard(tester, anime());

      final cover = find
          .ancestor(
            of: find.byType(ClipRRect),
            matching: find.byType(DecoratedBox),
          )
          .first;
      expect(tester.getSize(cover), const Size(84, 120));
      final decoration =
          tester.widget<DecoratedBox>(cover).decoration as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(AppRadius.cover));
      expect(decoration.boxShadow, hasLength(1));
    });

    testWidgets('the compact cover is 72x104 with 16px corners', (
      tester,
    ) async {
      await pumpCard(tester, anime(), coverSize: AnimeCard.compactCoverSize);

      final cover = find
          .ancestor(
            of: find.byType(ClipRRect),
            matching: find.byType(DecoratedBox),
          )
          .first;
      expect(tester.getSize(cover), const Size(72, 104));
      final decoration =
          tester.widget<DecoratedBox>(cover).decoration as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(AppRadius.lg));
    });

    for (final (ratio, width) in [(1.5, 126), (2.0, 168), (3.0, 252)]) {
      testWidgets('the cover is decoded at $width px on a $ratio× screen', (
        tester,
      ) async {
        tester.view.devicePixelRatio = ratio;
        addTearDown(tester.view.reset);

        await pumpCard(tester, anime());

        final cover = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(cover.memCacheWidth, width);
      });
    }

    testWidgets('a note is shown under the footer', (tester) async {
      await pumpCard(tester, anime(), note: 'Not on MyAnimeList yet');

      expect(find.text('Not on MyAnimeList yet'), findsOneWidget);
      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    });
  });

  group('tag', () {
    setUpAll(loadThemeFonts);
    tearDownAll(restoreFontFetching);

    const tag = InfoChip(
      label: 'Next up',
      icon: Icons.auto_awesome_rounded,
      dense: true,
    );
    const header = _AiringLikeHeader();
    final episode = find.widgetWithText(InfoChip, 'Episode 12');
    final tagChip = find.widgetWithText(InfoChip, 'Next up');
    final menuDots = find.byIcon(Icons.more_vert);

    void screen(WidgetTester tester, double width) {
      tester.view
        ..physicalSize = Size(width, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    Rect cardRect(WidgetTester tester) => tester.getRect(find.byType(Card));

    testWidgets('is not on a card unless one is given', (tester) async {
      await pumpCard(tester, anime(), header: header, theme: buildLightTheme());

      expect(find.text('Next up'), findsNothing);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
    });

    testWidgets('shows next to the header, before the menu button', (
      tester,
    ) async {
      screen(tester, 900);
      await pumpCard(
        tester,
        anime(),
        header: header,
        tag: tag,
        theme: buildLightTheme(),
      );

      expect(find.text('Next up'), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
      expect(tester.getCenter(tagChip).dy, tester.getCenter(episode).dy);
      expect(
        tester.getTopLeft(tagChip).dx,
        greaterThanOrEqualTo(tester.getTopRight(episode).dx + AppSpacing.sm),
      );
      expect(
        tester.getTopRight(tagChip).dx,
        lessThanOrEqualTo(tester.getTopLeft(menuDots).dx),
      );
      expect(
        tester.getTopLeft(tagChip).dy,
        lessThan(tester.getTopLeft(find.text('Frieren')).dy),
      );
    });

    testWidgets('keeps to the right edge of a card that cannot be edited', (
      tester,
    ) async {
      screen(tester, 900);
      await pumpCard(
        tester,
        anime(),
        header: header,
        tag: tag,
        onTap: () {},
        theme: buildLightTheme(),
      );

      expect(menuDots, findsNothing);
      expect(tester.getCenter(tagChip).dy, tester.getCenter(episode).dy);
      expect(
        cardRect(tester).right - tester.getTopRight(tagChip).dx,
        lessThan(40),
      );
    });

    testWidgets('drops to its own line on a narrow card, header untouched', (
      tester,
    ) async {
      screen(tester, 360);
      await pumpCard(tester, anime(), header: header, theme: buildLightTheme());
      final plain = tester.getSize(episode);
      final plainTitle = tester.getTopLeft(find.text('Frieren'));

      await pumpCard(
        tester,
        anime(),
        header: header,
        tag: tag,
        theme: buildLightTheme(),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(episode), plain);
      expect(
        tester.getTopLeft(tagChip).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(episode).dy),
      );
      expect(
        tester.getTopLeft(tagChip).dx,
        tester.getTopLeft(find.text('20:00')).dx,
      );
      expect(
        tester.getTopLeft(find.text('Frieren')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(tagChip).dy),
      );
      expect(
        tester.getTopLeft(find.text('Frieren')).dy,
        greaterThan(plainTitle.dy),
      );
    });

    for (final (width, scale) in [(360.0, 1.0), (360.0, 1.3), (320.0, 1.3)]) {
      for (final dark in [false, true]) {
        testWidgets('never overflows at $width px and text scale $scale'
            '${dark ? ' in the dark theme' : ''}', (tester) async {
          screen(tester, width);
          for (final onTap in <VoidCallback?>[null, () {}]) {
            await pumpCard(
              tester,
              anime(),
              header: header,
              tag: tag,
              onTap: onTap,
              theme: dark ? buildDarkTheme() : buildLightTheme(),
              textScale: scale,
            );

            expect(tester.takeException(), isNull);
            final card = cardRect(tester);
            expect(
              tester.getRect(tagChip).right,
              lessThanOrEqualTo(card.right),
            );
            expect(
              tester.getRect(tagChip).left,
              greaterThanOrEqualTo(card.left),
            );
            if (onTap == null) {
              expect(
                tester.getRect(tagChip).overlaps(tester.getRect(menuDots)),
                isFalse,
              );
            }
          }
        });
      }
    }

    testWidgets('is announced with the card', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpCard(
        tester,
        anime(),
        header: header,
        tag: tag,
        theme: buildLightTheme(),
      );

      final card = tester.getSemantics(find.byType(InkWell).first);
      expect(card.label, contains('Next up'));
      expect(card.label, contains('Episode 12'));
      semantics.dispose();
    });
  });

  group('interaction', () {
    testWidgets(
      'a custom onTap replaces navigation and hides the edit button',
      (tester) async {
        var taps = 0;
        await pumpCard(tester, anime(), onTap: () => taps++);

        await tester.tap(find.byType(InkWell));

        expect(taps, 1);
        expect(find.byIcon(Icons.more_vert), findsNothing);
      },
    );

    testWidgets('a custom onTap disables the long-press edit modal', (
      tester,
    ) async {
      await pumpCard(tester, anime(), onTap: () {});

      await tester.longPress(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(find.text('Save'), findsNothing);
    });

    testWidgets('tapping opens the detail route of that anime', (tester) async {
      String? opened;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) =>
                Scaffold(body: AnimeCard(anime: anime(id: 77))),
          ),
          GoRoute(
            path: '/anime/:id',
            name: 'animeDetail',
            builder: (context, state) {
              opened = state.pathParameters['id'];
              return const Scaffold(body: Text('DETAIL'));
            },
          ),
        ],
      );
      await pumpCard(tester, anime(id: 77), router: router);

      await tester.tap(find.text('Frieren'));
      await tester.pumpAndSettle();

      expect(find.text('DETAIL'), findsOneWidget);
      expect(opened, '77');
    });

    testWidgets(
      'the more button opens the edit modal with the current values',
      (tester) async {
        await pumpCard(
          tester,
          anime(
            episodes: 12,
            list: const MyListStatus(
              status: WatchStatus.watching,
              numEpisodesWatched: 5,
              score: 7,
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();

        expect(find.text('Save'), findsOneWidget);
        expect(find.text('Episodes'), findsOneWidget);
        expect(find.text('7'), findsWidgets);
      },
    );
  });
}
