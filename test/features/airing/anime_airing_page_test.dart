import 'dart:async';

import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/utils/date_utils.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/airing/presentation/screens/anime_airing_page.dart';
import 'package:animal/shared/providers/airing_entry.dart';
import 'package:animal/shared/providers/clock_provider.dart';
import 'package:animal/shared/widgets/anime_card.dart';
import 'package:animal/shared/widgets/countdown_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _days = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

class _Airing extends Fake implements AiringRepository {
  int refreshes = 0;
  Exception? failure;
  Map<String, List<AiringEntry>> result = {};
  Completer<void>? gate;

  @override
  Future<Map<String, List<AiringEntry>>> refreshWeeklySchedule() async {
    refreshes++;
    await gate?.future;
    final error = failure;
    if (error != null) throw error;
    return result;
  }
}

class _Notifications extends Fake implements AnimeNotificationService {
  @override
  bool get permissionGranted => true;

  @override
  Set<int> get notificationIds => const {};
}

AiringEntry _entry(
  int id, {
  Duration airsIn = const Duration(hours: 3),
  int episode = 4,
  bool mal = true,
  MyListStatus? list,
}) => AiringEntry(
  anilistId: id,
  malId: mal ? id : null,
  title: 'Show $id',
  airingAt: DateTime.now().toUtc().add(airsIn),
  episode: episode,
  timeUntilAiring: airsIn.inSeconds,
  malScore: 8.1,
  episodes: 12,
  myListStatus: list,
);

void main() {
  late _Airing airing;
  late String today;

  Map<String, List<AiringEntry>> week({
    List<AiringEntry>? onToday,
    Map<String, List<AiringEntry>> other = const {},
  }) => {for (final d in _days) d: <AiringEntry>[], ...other, today: ?onToday};

  Future<void> open(
    WidgetTester tester,
    FutureOr<Map<String, List<AiringEntry>>> Function() schedule, {
    Stream<DateTime>? clock,
  }) async {
    airing = _Airing();
    today = _days[DateTime.now().toUtc().weekday - 1];
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          notificationServiceProvider.overrideWithValue(_Notifications()),
          airingRepositoryProvider.overrideWithValue(airing),
          weeklyAiringProvider.overrideWith((ref) async => await schedule()),
          if (clock != null) clockProvider.overrideWith((ref) => clock),
        ],
        child: const MaterialApp(home: Scaffold(body: AnimeAiringPage())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows a spinner while the schedule loads', (tester) async {
    final gate = Completer<Map<String, List<AiringEntry>>>();
    airing = _Airing();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(_Notifications()),
          airingRepositoryProvider.overrideWithValue(airing),
          weeklyAiringProvider.overrideWith((ref) => gate.future),
        ],
        child: const MaterialApp(home: Scaffold(body: AnimeAiringPage())),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.complete({for (final d in _days) d: <AiringEntry>[]});
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('has one tab per weekday', (tester) async {
    await open(tester, () => week(onToday: [_entry(1)]));

    for (final label in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) {
      expect(find.widgetWithText(Tab, label), findsOneWidget, reason: label);
    }
  });

  testWidgets('opens on today and lists its anime with a countdown', (
    tester,
  ) async {
    await open(
      tester,
      () => week(
        onToday: [
          _entry(1),
          _entry(2, airsIn: const Duration(hours: 5)),
        ],
      ),
    );

    final cards = tester.widgetList<AnimeCard>(find.byType(AnimeCard)).toList();
    expect(cards.map((c) => c.anime.title), ['Show 1', 'Show 2']);
    expect(find.byType(CountdownBadge), findsNWidgets(2));
    expect(find.text('Episode 4'), findsNWidgets(2));
    expect(find.textContaining('Ep 4'), findsNothing);
  });

  testWidgets('cards use the compact cover and a 24px time in the accent', (
    tester,
  ) async {
    await open(tester, () => week(onToday: [_entry(1)]));

    expect(
      tester.widget<AnimeCard>(find.byType(AnimeCard)).coverSize,
      AnimeCard.compactCoverSize,
    );
    final time = tester.widget<Text>(
      find.descendant(
        of: find.byType(AnimeCard),
        matching: find.textContaining(RegExp(r'^\d\d:\d\d$')),
      ),
    );
    final theme = Theme.of(tester.element(find.byType(AnimeCard)));
    expect(time.style?.fontSize, theme.textTheme.headlineSmall?.fontSize);
    expect(time.style?.color, theme.colorScheme.primary);
  });

  testWidgets('the card shows the local airing time, converted only once', (
    tester,
  ) async {
    final airingAt = DateTime.now().toUtc().add(const Duration(hours: 5));
    await open(
      tester,
      () => week(
        onToday: [
          AiringEntry(
            anilistId: 1,
            malId: 1,
            title: 'Show 1',
            airingAt: airingAt,
            episode: 4,
            timeUntilAiring: const Duration(hours: 5).inSeconds,
          ),
        ],
      ),
    );

    final local = airingAt.toLocal();
    final expected =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    expect(find.text(expected), findsOneWidget);
    // No second clock time from a MAL broadcast on the same card.
    expect(find.byIcon(Icons.access_time), findsNothing);
    expect(
      find.text(resolveAirSlot(nextAiringAt: airingAt)!.time),
      findsOneWidget,
    );
  });

  testWidgets('an entry without a MAL id says so on the card', (tester) async {
    await open(
      tester,
      () => week(
        onToday: [
          AiringEntry(
            anilistId: 9,
            title: 'AniList only',
            airingAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
            episode: 1,
            timeUntilAiring: 3600,
          ),
        ],
      ),
    );

    expect(find.text('Not on MyAnimeList yet'), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });

  testWidgets('shows the personal list progress on the card', (tester) async {
    await open(
      tester,
      () => week(
        onToday: [
          _entry(
            1,
            list: const MyListStatus(
              status: WatchStatus.watching,
              numEpisodesWatched: 3,
            ),
          ),
        ],
      ),
    );

    expect(find.text('3 / 12'), findsOneWidget);
    expect(find.text('Watching'), findsOneWidget);
  });

  testWidgets('a day without anime says so', (tester) async {
    await open(tester, () => week(onToday: [_entry(1)]));
    final other = _days[(DateTime.now().toUtc().weekday) % 7];
    final label = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ][_days.indexOf(other)];

    await tester.tap(find.widgetWithText(Tab, label));
    await tester.pumpAndSettle();

    expect(find.text('No anime on $label'), findsOneWidget);
  });

  group('next up', () {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    Finder cardOf(String title) =>
        find.ancestor(of: find.text(title), matching: find.byType(AnimeCard));

    Finder tagOn(String title) =>
        find.descendant(of: cardOf(title), matching: find.text('Next up'));

    testWidgets('tags exactly one card: the one airing first', (tester) async {
      await open(
        tester,
        () => week(
          onToday: [
            _entry(1, airsIn: const Duration(hours: 5)),
            _entry(2, airsIn: const Duration(hours: 1)),
            _entry(3, airsIn: const Duration(hours: 4)),
          ],
        ),
      );

      expect(find.byType(AnimeCard), findsNWidgets(3));
      expect(find.text('Next up'), findsOneWidget);
      expect(tagOn('Show 2'), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
    });

    testWidgets('leaves out an entry that has already aired', (tester) async {
      await open(
        tester,
        () => week(
          onToday: [
            _entry(1, airsIn: const Duration(hours: -2)),
            _entry(2, airsIn: const Duration(hours: 2)),
          ],
        ),
      );

      expect(tagOn('Show 1'), findsNothing);
      expect(tagOn('Show 2'), findsOneWidget);
    });

    testWidgets('shows no tag when nothing is left to air this week', (
      tester,
    ) async {
      await open(
        tester,
        () => week(
          onToday: [
            _entry(1, airsIn: const Duration(hours: -2)),
            _entry(2, airsIn: const Duration(minutes: -5)),
          ],
        ),
      );

      expect(find.byType(AnimeCard), findsNWidgets(2));
      expect(find.text('Next up'), findsNothing);
    });

    testWidgets('can tag an entry that is not on MyAnimeList', (tester) async {
      await open(
        tester,
        () => week(
          onToday: [
            _entry(1, airsIn: const Duration(hours: 4)),
            _entry(2, airsIn: const Duration(hours: 1), mal: false),
          ],
        ),
      );

      expect(tagOn('Show 2'), findsOneWidget);
      expect(find.text('Next up'), findsOneWidget);
    });

    testWidgets('picks the lowest anime id when two air together', (
      tester,
    ) async {
      final at = DateTime.now().toUtc().add(const Duration(hours: 2));
      AiringEntry same(int id) => AiringEntry(
        anilistId: id,
        malId: id,
        title: 'Show $id',
        airingAt: at,
        episode: 1,
        timeUntilAiring: const Duration(hours: 2).inSeconds,
      );
      await open(tester, () => week(onToday: [same(8), same(3), same(5)]));

      expect(find.text('Next up'), findsOneWidget);
      expect(tagOn('Show 3'), findsOneWidget);
    });

    testWidgets('shows on the day tab the entry belongs to', (tester) async {
      await open(
        tester,
        () => week(
          onToday: [_entry(1, airsIn: const Duration(hours: 6))],
          other: {
            _days[DateTime.now().toUtc().weekday % 7]: [
              _entry(2, airsIn: const Duration(hours: 2)),
            ],
          },
        ),
      );

      expect(find.text('Show 1'), findsOneWidget);
      expect(find.text('Next up'), findsNothing);

      await tester.tap(
        find.widgetWithText(Tab, labels[DateTime.now().toUtc().weekday % 7]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Show 2'), findsOneWidget);
      expect(tagOn('Show 2'), findsOneWidget);
      expect(find.text('Next up'), findsOneWidget);
    });

    testWidgets('moves on by itself when the clock passes an airing time', (
      tester,
    ) async {
      final clock = StreamController<DateTime>();
      addTearDown(clock.close);
      final now = DateTime.now().toUtc();
      await open(
        tester,
        () => week(
          onToday: [
            _entry(1, airsIn: const Duration(hours: 1)),
            _entry(2, airsIn: const Duration(hours: 4)),
          ],
        ),
        clock: clock.stream,
      );
      expect(tagOn('Show 1'), findsOneWidget);
      expect(tagOn('Show 2'), findsNothing);

      clock.add(now.add(const Duration(minutes: 30)));
      await tester.pumpAndSettle();
      expect(tagOn('Show 1'), findsOneWidget);

      clock.add(now.add(const Duration(hours: 2)));
      await tester.pumpAndSettle();
      expect(tagOn('Show 1'), findsNothing);
      expect(tagOn('Show 2'), findsOneWidget);
      expect(find.text('Next up'), findsOneWidget);

      clock.add(now.add(const Duration(hours: 5)));
      await tester.pumpAndSettle();
      expect(find.text('Next up'), findsNothing);
    });

    testWidgets('moves on to a card on another day tab', (tester) async {
      final clock = StreamController<DateTime>();
      addTearDown(clock.close);
      final now = DateTime.now().toUtc();
      final tomorrow = DateTime.now().toUtc().weekday % 7;
      await open(
        tester,
        () => week(
          onToday: [_entry(1, airsIn: const Duration(hours: 1))],
          other: {
            _days[tomorrow]: [_entry(2, airsIn: const Duration(hours: 20))],
          },
        ),
        clock: clock.stream,
      );
      expect(tagOn('Show 1'), findsOneWidget);

      clock.add(now.add(const Duration(hours: 2)));
      await tester.pumpAndSettle();
      expect(find.text('Next up'), findsNothing);

      await tester.tap(find.widgetWithText(Tab, labels[tomorrow]));
      await tester.pumpAndSettle();
      expect(tagOn('Show 2'), findsOneWidget);
    });

    testWidgets('does not ask for the schedule again as the clock ticks', (
      tester,
    ) async {
      final clock = StreamController<DateTime>();
      addTearDown(clock.close);
      final now = DateTime.now().toUtc();
      var loads = 0;
      await open(tester, () {
        loads++;
        return week(onToday: [_entry(1, airsIn: const Duration(hours: 1))]);
      }, clock: clock.stream);

      for (var minute = 1; minute <= 5; minute++) {
        clock.add(now.add(Duration(minutes: minute * 30)));
        await tester.pumpAndSettle();
      }

      expect(loads, 1);
      expect(airing.refreshes, 0);
    });
  });

  group('when the week is empty', () {
    testWidgets('offers a retry that refreshes the schedule', (tester) async {
      await open(tester, week);
      expect(find.text('No airing schedule yet'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(airing.refreshes, 1);
    });
  });

  group('when loading fails', () {
    testWidgets('shows the error and retries', (tester) async {
      var fail = true;
      await open(tester, () {
        if (fail) throw Exception('offline');
        return week(onToday: [_entry(1)]);
      });
      expect(find.text('Failed to load airing schedule'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(airing.refreshes, 1);
      expect(find.byType(AnimeCard), findsOneWidget);
    });

    testWidgets('keeps the error visible if the retry also fails', (
      tester,
    ) async {
      await open(tester, () => throw Exception('offline'));
      airing.failure = Exception('still offline');

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Failed to load airing schedule'), findsOneWidget);
    });
  });

  group('pull to refresh', () {
    testWidgets('refreshes the schedule without a header button', (
      tester,
    ) async {
      await open(tester, () => week(onToday: [_entry(1)]));
      airing.result = week(onToday: [_entry(1)]);
      expect(find.byTooltip('Refresh'), findsNothing);

      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(airing.refreshes, 1);
      expect(find.textContaining('empty'), findsNothing);
    });

    testWidgets('reports a failure and keeps showing the cached schedule', (
      tester,
    ) async {
      await open(tester, () => week(onToday: [_entry(1)]));
      airing.failure = Exception('offline');

      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(
        find.text('Refresh failed, showing cached schedule'),
        findsOneWidget,
      );
      expect(find.byType(AnimeCard), findsOneWidget);
    });
  });
}
