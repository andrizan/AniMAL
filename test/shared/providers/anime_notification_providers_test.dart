import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/local/anilist_cache.dart';
import 'package:animal/data/local/anime_cache.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/providers/anime_notification_providers.dart';
import 'package:animal/shared/providers/reminder_settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_adapter.dart';

class FakeNotificationService extends Fake implements AnimeNotificationService {
  new({this.granted = true, this.result = ScheduleResult.scheduled});

  bool granted;
  bool? grantOnRequest;
  int requests = 0;
  ScheduleResult result;
  final ids = <int>{};
  final pending = <int>{};
  final followed = <int, String>{};
  final automatic = <int>{};
  final optedOut = <int>{};
  final scheduled = <({int id, int episode, bool follow})>[];
  final leads = <int>[];
  final events = <String>[];
  final keptEpisodes = <int, Set<int>>{};
  final cancelled = <int>[];

  @override
  Map<int, String> get followedAnime => Map.unmodifiable(followed);

  @override
  Set<int> get automaticAnime => Set.unmodifiable(automatic);

  @override
  Set<int> get optedOutAnime => Set.unmodifiable(optedOut);

  @override
  bool get permissionGranted => granted;

  @override
  Set<int> get notificationIds => Set.unmodifiable(ids);

  @override
  Future<bool> requestPermission() async {
    requests++;
    if (grantOnRequest != null) granted = grantOnRequest!;
    return granted;
  }

  @override
  Future<ScheduleResult> scheduleAnimeNotification({
    required int animeId,
    required String title,
    required int episode,
    required DateTime airingAt,
    bool follow = true,
    int leadMinutes = ApiConstants.notificationLeadMinutes,
  }) async {
    scheduled.add((id: animeId, episode: episode, follow: follow));
    leads.add(leadMinutes);
    events.add('schedule:$animeId');
    if (result == ScheduleResult.scheduled) {
      ids.add(animeId);
      pending.add(animeId);
      if (follow) {
        followed[animeId] = title;
        automatic.remove(animeId);
        optedOut.remove(animeId);
      } else if (!followed.containsKey(animeId)) {
        automatic.add(animeId);
      }
    }
    return result;
  }

  @override
  Future<void> cancelNotification(int animeId) async {
    await Future<void>.delayed(Duration.zero);
    ids.remove(animeId);
    pending.remove(animeId);
    followed.remove(animeId);
    automatic.remove(animeId);
    cancelled.add(animeId);
  }

  @override
  Future<void> optOutOfAutomatic(int animeId) async {
    optedOut.add(animeId);
  }

  @override
  Future<void> cancelAutomatic() async {
    events.add('cancelAutomatic');
    for (final animeId in automatic.toList()) {
      ids.remove(animeId);
      pending.remove(animeId);
    }
    automatic.clear();
    optedOut.clear();
  }

  @override
  Future<void> cancelOtherEpisodes(
    int animeId, {
    required Set<int> episodes,
  }) async {
    keptEpisodes[animeId] = episodes;
  }

  @override
  Future<bool> isNotificationScheduled(int animeId) async =>
      pending.contains(animeId);
}

class _AniListStore extends Fake implements AniListCache;

class _Cache extends Fake implements AnimeCache {
  List<Anime>? watching = const [];
  Exception? failure;
  final reads = <({String status, int limit, int offset})>[];

  @override
  Future<List<Anime>?> getUserAnimeList(
    String status,
    int limit,
    int offset,
  ) async {
    reads.add((status: status, limit: limit, offset: offset));
    if (failure != null) throw failure!;
    return watching;
  }
}

class _AniList extends Fake implements AniListClient {
  final asked = <List<int>>[];
  Exception? failure;
  Completer<void>? gate;
  Map<int, ({String? status, List<AniListNextAiring> episodes})> answer = {};

  @override
  Future<Map<int, ({String? status, List<AniListNextAiring> episodes})>>
  getUpcomingEpisodes(List<int> malIds) async {
    asked.add(malIds);
    if (gate case final held?) {
      gate = null;
      await held.future;
    }
    if (failure != null) throw failure!;
    return answer;
  }
}

AniListNextAiring _airing(int episode, {int days = 3}) => AniListNextAiring(
  airingAt: DateTime.now().toUtc().add(Duration(days: days)),
  episode: episode,
  timeUntilAiring: days * 86400,
);

Anime _anime(int id, {String? status = 'currently_airing'}) =>
    Anime(id: id, title: 'Anime $id', status: status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeNotificationService service;
  late _AniList anilist;
  late _Cache cache;
  late ProviderContainer container;

  AnimeNotificationNotifier notifier() =>
      container.read(animeNotificationProvider.notifier);

  bool enabled(int id) =>
      container.read(animeNotificationProvider).contains(id);

  Future<NotificationToggleResult> toggle(int id) => notifier().toggle(
    animeId: id,
    title: 'Anime $id',
    episode: 5,
    airingAt: DateTime.now().add(const Duration(hours: 2)),
  );

  void start(
    FakeNotificationService fake, {
    Map<String, Object> stored = const {},
    AniListClient? api,
  }) {
    SharedPreferences.setMockInitialValues(stored);
    service = fake;
    anilist = _AniList();
    cache = _Cache();
    container = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(service),
        anilistApiProvider.overrideWithValue(api ?? anilist),
        animeCacheProvider.overrideWithValue(cache),
      ],
    );
    addTearDown(container.dispose);
  }

  FakeNotificationService following(Map<int, String> anime) {
    final fake = FakeNotificationService()..followed.addAll(anime);
    start(fake);
    return fake;
  }

  group('toggle', () {
    test('schedules and reports enabled', () async {
      start(FakeNotificationService());

      expect(await toggle(1), NotificationToggleResult.enabled);
      expect(enabled(1), isTrue);
    });

    test('an active notification is disabled on the next toggle', () async {
      start(FakeNotificationService());
      await toggle(1);

      expect(await toggle(1), NotificationToggleResult.disabled);
      expect(enabled(1), isFalse);
    });

    test('a too-late schedule is reported, never as disabled', () async {
      start(FakeNotificationService(result: ScheduleResult.tooLate));

      expect(await toggle(1), NotificationToggleResult.tooLate);
      expect(enabled(1), isFalse);
    });

    test('a failed schedule is reported as failed', () async {
      start(FakeNotificationService(result: ScheduleResult.failed));

      expect(await toggle(1), NotificationToggleResult.failed);
      expect(enabled(1), isFalse);
    });

    test('a denied permission is reported as denied', () async {
      start(FakeNotificationService(granted: false));

      expect(await toggle(1), NotificationToggleResult.permissionDenied);
      expect(enabled(1), isFalse);
    });

    test('an id whose notification already fired is rescheduled', () async {
      final fake = FakeNotificationService()..ids.add(1);
      start(fake);
      expect(enabled(1), isTrue);

      expect(await toggle(1), NotificationToggleResult.enabled);
      expect(enabled(1), isTrue);
      expect(fake.pending, contains(1));
    });

    test('a stale id is dropped when rescheduling is too late', () async {
      final fake = FakeNotificationService(result: ScheduleResult.tooLate)
        ..ids.add(1);
      start(fake);

      expect(await toggle(1), NotificationToggleResult.tooLate);
      expect(enabled(1), isFalse);
    });
  });

  test('removeAnime refreshes the state after the cancel completes', () async {
    final fake = FakeNotificationService()
      ..ids.add(1)
      ..pending.add(1);
    start(fake);
    expect(enabled(1), isTrue);

    await notifier().removeAnime(1);

    expect(enabled(1), isFalse);
  });

  group('sync', () {
    test('asks AniList about every followed anime in one request', () async {
      following({1: 'One', 2: 'Two'});

      await notifier().sync();

      expect(anilist.asked, [
        [1, 2],
      ]);
    });

    test('does nothing when nobody is followed', () async {
      start(FakeNotificationService());

      await notifier().sync();

      expect(anilist.asked, isEmpty);
    });

    test('does nothing without the notification permission', () async {
      final fake = following({1: 'One'})..granted = false;

      await notifier().sync();

      expect(anilist.asked, isEmpty);
      expect(fake.scheduled, isEmpty);
    });

    test('schedules every upcoming episode without following again', () async {
      final fake = following({1: 'One'});
      anilist.answer = {
        1: (status: 'RELEASING', episodes: [_airing(4), _airing(5, days: 10)]),
      };

      await notifier().sync();

      expect(fake.scheduled, [
        (id: 1, episode: 4, follow: false),
        (id: 1, episode: 5, follow: false),
      ]);
      expect(fake.keptEpisodes, {
        1: {4, 5},
      });
      expect(enabled(1), isTrue);
    });

    test('stops following an anime that has finished', () async {
      final fake = following({1: 'One'});
      anilist.answer = {1: (status: 'FINISHED', episodes: const [])};

      await notifier().sync();

      expect(fake.cancelled, [1]);
      expect(fake.followed, isEmpty);
      expect(fake.scheduled, isEmpty);
      expect(enabled(1), isFalse);
    });

    test('stops following one that was cancelled', () async {
      final fake = following({1: 'One'});
      anilist.answer = {1: (status: 'CANCELLED', episodes: const [])};

      await notifier().sync();

      expect(fake.cancelled, [1]);
    });

    test(
      'keeps following one with no scheduled episode but still airing',
      () async {
        final fake = following({1: 'One'});
        anilist.answer = {1: (status: 'RELEASING', episodes: const [])};

        await notifier().sync();

        expect(fake.cancelled, isEmpty);
        expect(fake.followed, {1: 'One'});
        expect(fake.keptEpisodes, {1: <int>{}});
      },
    );

    test('leaves an anime AniList does not know untouched', () async {
      final fake = following({1: 'One', 2: 'Two'});
      anilist.answer = {
        2: (status: 'RELEASING', episodes: [_airing(1)]),
      };

      await notifier().sync();

      expect(fake.cancelled, isEmpty);
      expect(fake.keptEpisodes.keys, [2]);
    });

    test('asks at most once every half hour', () async {
      following({1: 'One'});

      await notifier().sync();
      await notifier().sync();

      expect(anilist.asked, hasLength(1));
    });

    test('a forced sync asks again', () async {
      following({1: 'One'});

      await notifier().sync();
      await notifier().sync(force: true);

      expect(anilist.asked, hasLength(2));
    });

    test(
      'a sync that found nobody to follow does not use up the wait',
      () async {
        final fake = FakeNotificationService();
        start(fake);
        await notifier().sync();

        fake.followed[1] = 'One';
        await notifier().sync();

        expect(anilist.asked, hasLength(1));
      },
    );

    test('a failed request is survived and retried next time', () async {
      following({1: 'One'});
      anilist.failure = Exception('offline');

      await notifier().sync();
      anilist.failure = null;
      await notifier().sync(force: true);

      expect(anilist.asked, hasLength(2));
    });

    test('turning a reminder on also looks ahead', () async {
      start(FakeNotificationService());

      await toggle(1);
      await Future<void>.delayed(Duration.zero);

      expect(anilist.asked, [
        [1],
      ]);
    });

    test('a reminder that could not be scheduled looks nowhere', () async {
      start(FakeNotificationService(result: ScheduleResult.tooLate));

      await toggle(1);
      await Future<void>.delayed(Duration.zero);

      expect(anilist.asked, isEmpty);
    });
  });

  group('lead time', () {
    test('is fifteen minutes until one is chosen', () async {
      final fake = FakeNotificationService();
      start(fake);

      await toggle(1);

      expect(fake.leads, [15]);
    });

    test('turning a reminder on uses the chosen lead time', () async {
      final fake = FakeNotificationService();
      start(fake, stored: {'reminder_lead_minutes': 30});
      await container.read(reminderSettingsProvider.notifier).ready;

      await toggle(1);

      expect(fake.leads, [30]);
    });

    test('changing it schedules the upcoming episodes again at the new '
        'time, at once', () async {
      final fake = following({1: 'One'});
      anilist.answer = {
        1: (status: 'RELEASING', episodes: [_airing(4), _airing(5, days: 10)]),
      };
      await notifier().sync();
      fake.leads.clear();

      await notifier().setLeadMinutes(60);

      expect(fake.leads, [60, 60]);
      expect(container.read(reminderSettingsProvider).leadMinutes, 60);
      expect(anilist.asked, hasLength(2));
      expect(fake.keptEpisodes, {
        1: {4, 5},
      });
    });

    test('is kept for the next launch', () async {
      following({1: 'One'});

      await notifier().setLeadMinutes(5);

      expect(
        (await SharedPreferences.getInstance()).getInt('reminder_lead_minutes'),
        5,
      );
    });

    test('choosing the one already set does nothing', () async {
      following({1: 'One'});

      await notifier().setLeadMinutes(15);

      expect(anilist.asked, isEmpty);
    });

    test('a value that is not offered does nothing', () async {
      following({1: 'One'});

      await notifier().setLeadMinutes(20);

      expect(anilist.asked, isEmpty);
      expect(container.read(reminderSettingsProvider).leadMinutes, 15);
    });

    test('changing it schedules nothing without the permission', () async {
      final fake = following({1: 'One'})..granted = false;

      await notifier().setLeadMinutes(30);

      expect(anilist.asked, isEmpty);
      expect(fake.scheduled, isEmpty);
      expect(container.read(reminderSettingsProvider).leadMinutes, 30);
    });

    test('changing it with nobody followed asks nobody', () async {
      start(FakeNotificationService());

      await notifier().setLeadMinutes(30);

      expect(anilist.asked, isEmpty);
    });

    test('the too-late message names the chosen lead time', () {
      expect(
        NotificationToggleResult.tooLate.message(5, leadMinutes: 60),
        allOf(contains('Episode 5'), contains('under 60 minutes')),
      );
      expect(
        NotificationToggleResult.tooLate.message(5),
        contains('under 15 minutes'),
      );
    });
  });

  group('sync with everything in Watching followed', () {
    FakeNotificationService watchingOn({
      Map<int, String> followed = const {},
      List<Anime>? watching = const [],
      AniListClient? api,
    }) {
      final fake = FakeNotificationService()..followed.addAll(followed);
      start(fake, stored: {'reminders_follow_watching': true}, api: api);
      cache.watching = watching;
      return fake;
    }

    test(
      'asks AniList for the followed and the watched in one request',
      () async {
        watchingOn(followed: {1: 'One'}, watching: [_anime(2), _anime(3)]);

        await notifier().sync();

        expect(anilist.asked, [
          [1, 2, 3],
        ]);
      },
    );

    test(
      'schedules the next episodes of every airing anime in Watching',
      () async {
        final fake = watchingOn(watching: [_anime(2)]);
        anilist.answer = {
          2: (
            status: 'RELEASING',
            episodes: [_airing(4), _airing(5, days: 10)],
          ),
        };

        await notifier().sync();

        expect(fake.scheduled, [
          (id: 2, episode: 4, follow: false),
          (id: 2, episode: 5, follow: false),
        ]);
        expect(fake.automatic, {2});
        expect(fake.followed, isEmpty);
        expect(fake.keptEpisodes, {
          2: {4, 5},
        });
        expect(enabled(2), isTrue);
      },
    );

    test('uses the chosen lead time for both kinds', () async {
      final fake = FakeNotificationService()..followed[1] = 'One';
      start(
        fake,
        stored: {
          'reminders_follow_watching': true,
          'reminder_lead_minutes': 30,
        },
      );
      cache.watching = [_anime(2)];
      anilist.answer = {
        1: (status: 'RELEASING', episodes: [_airing(4)]),
        2: (status: 'RELEASING', episodes: [_airing(7)]),
      };

      await notifier().sync();

      expect(fake.leads, [30, 30]);
    });

    test('only anime that are airing are followed', () async {
      watchingOn(
        watching: [
          _anime(2),
          _anime(3, status: 'finished_airing'),
          _anime(4, status: 'not_yet_aired'),
          _anime(5, status: null),
        ],
      );

      await notifier().sync();

      expect(anilist.asked, [
        [2],
      ]);
    });

    test('reads the stored Watching list and never asks MAL', () async {
      watchingOn(watching: [_anime(2)]);

      await notifier().sync();

      expect(cache.reads, [(status: 'watching', limit: 500, offset: 0)]);
    });

    test('is not read at all while the setting is off', () async {
      final fake = following({1: 'One'});
      cache.watching = [_anime(2)];

      await notifier().sync();

      expect(cache.reads, isEmpty);
      expect(anilist.asked, [
        [1],
      ]);
      expect(fake.automatic, isEmpty);
    });

    test(
      'an anime followed by hand is asked about and scheduled once',
      () async {
        final fake = watchingOn(
          followed: {1: 'One'},
          watching: [_anime(1), _anime(2)],
        );
        anilist.answer = {
          1: (status: 'RELEASING', episodes: [_airing(4)]),
          2: (status: 'RELEASING', episodes: [_airing(7)]),
        };

        await notifier().sync();

        expect(anilist.asked, [
          [1, 2],
        ]);
        expect(fake.scheduled, [
          (id: 1, episode: 4, follow: false),
          (id: 2, episode: 7, follow: false),
        ]);
        expect(fake.followed, {1: 'One'});
        expect(fake.automatic, {2});
      },
    );

    test('an anime the user switched off is left out', () async {
      final fake = watchingOn(watching: [_anime(2), _anime(3)]);
      fake.optedOut.add(2);

      await notifier().sync();

      expect(anilist.asked, [
        [3],
      ]);
    });

    test(
      'an anime that left Watching is cancelled, the followed stay',
      () async {
        final fake = watchingOn(followed: {1: 'One'}, watching: [_anime(3)]);
        fake.automatic.addAll({2, 3});
        anilist.answer = {
          3: (status: 'RELEASING', episodes: [_airing(4)]),
        };

        await notifier().sync();

        expect(fake.cancelled, [2]);
        expect(fake.followed, {1: 'One'});
        expect(anilist.asked, [
          [1, 3],
        ]);
      },
    );

    test(
      'an anime that left Watching is cancelled without asking AniList',
      () async {
        final fake = watchingOn();
        fake.automatic.add(2);
        fake.ids.add(2);

        await notifier().sync();

        expect(fake.cancelled, [2]);
        expect(anilist.asked, isEmpty);
        expect(enabled(2), isFalse);
      },
    );

    test(
      'an anime that left Watching is cancelled even when AniList is down',
      () async {
        final fake = watchingOn(watching: [_anime(3)]);
        fake.automatic.add(2);
        anilist.failure = Exception('offline');

        await notifier().sync();

        expect(fake.cancelled, [2]);
      },
    );

    test(
      'a list that was never stored leaves the automatic ones alone',
      () async {
        final fake = watchingOn(followed: {1: 'One'}, watching: null);
        fake.automatic.add(2);

        await notifier().sync();

        expect(fake.cancelled, isEmpty);
        expect(anilist.asked, [
          [1],
        ]);
      },
    );

    test('a list that cannot be read still syncs the followed anime', () async {
      final fake = watchingOn(followed: {1: 'One'});
      fake.automatic.add(2);
      cache.failure = Exception('database is locked');

      await notifier().sync();

      expect(anilist.asked, [
        [1],
      ]);
      expect(fake.cancelled, isEmpty);
    });

    test('an anime that has finished airing stops being reminded', () async {
      final fake = watchingOn(watching: [_anime(2)]);
      anilist.answer = {2: (status: 'FINISHED', episodes: const [])};

      await notifier().sync();

      expect(fake.cancelled, [2]);
      expect(fake.scheduled, isEmpty);
      expect(fake.optedOut, isEmpty);
    });

    test('an airing anime between episodes keeps its place', () async {
      final fake = watchingOn(watching: [_anime(2)]);
      anilist.answer = {2: (status: 'RELEASING', episodes: const [])};

      await notifier().sync();

      expect(fake.cancelled, isEmpty);
      expect(fake.keptEpisodes, {2: <int>{}});
    });

    test('nothing airing and nobody followed asks nobody', () async {
      watchingOn(watching: [_anime(3, status: 'finished_airing')]);

      await notifier().sync();

      expect(anilist.asked, isEmpty);
    });

    test('a sync with nothing to do does not use up the wait', () async {
      final fake = watchingOn();
      await notifier().sync();

      cache.watching = [_anime(2)];
      await notifier().sync();

      expect(anilist.asked, [
        [2],
      ]);
      expect(fake.automatic, isEmpty);
    });

    test('still asks at most once every half hour', () async {
      watchingOn(watching: [_anime(2)]);

      await notifier().sync();
      await notifier().sync();

      expect(anilist.asked, hasLength(1));
    });

    test('does nothing without the notification permission', () async {
      final fake = watchingOn(watching: [_anime(2)])..granted = false;

      await notifier().sync();

      expect(cache.reads, isEmpty);
      expect(anilist.asked, isEmpty);
      expect(fake.scheduled, isEmpty);
    });

    test('a long list reaches AniList fifty ids at a time', () async {
      final requests = FakeAdapter(
        (_) async => const FakeResponse.json({
          'data': {
            'Page': {'media': <Object>[]},
          },
        }),
      );
      final client = AniListClient(
        cache: _AniListStore(),
        logger: Logger(level: Level.off),
      )..dio.httpClientAdapter = requests;
      watchingOn(
        followed: {1000: 'One'},
        watching: [for (var i = 1; i <= 120; i++) _anime(i)],
        api: client,
      );

      await notifier().sync();

      expect(
        [
          for (final r in requests.requests)
            (((r.data as Map<String, dynamic>)['variables']
                        as Map<String, dynamic>)['ids']
                    as List<dynamic>)
                .length,
        ],
        [50, 50, 21],
      );
      expect(cache.reads, hasLength(1));
    });
  });

  group('following everything in Watching', () {
    test(
      'turning it on keeps it, asks AniList at once and says enabled',
      () async {
        final fake = FakeNotificationService();
        start(fake);
        cache.watching = [_anime(2)];
        anilist.answer = {
          2: (status: 'RELEASING', episodes: [_airing(4)]),
        };

        final result = await notifier().setFollowWatching(value: true);

        expect(result, NotificationToggleResult.enabled);
        expect(container.read(reminderSettingsProvider).followWatching, isTrue);
        expect(
          (await SharedPreferences.getInstance()).getBool(
            'reminders_follow_watching',
          ),
          isTrue,
        );
        expect(anilist.asked, [
          [2],
        ]);
        expect(fake.automatic, {2});
        expect(enabled(2), isTrue);
      },
    );

    test('turning it on is not held back by the half hour wait', () async {
      final fake = FakeNotificationService()..followed[1] = 'One';
      start(fake);
      await notifier().sync();
      cache.watching = [_anime(2)];

      await notifier().setFollowWatching(value: true);

      expect(anilist.asked, [
        [1],
        [1, 2],
      ]);
    });

    test('asks for the permission first, and a grant turns it on', () async {
      final fake = FakeNotificationService(granted: false)
        ..grantOnRequest = true;
      start(fake);

      final result = await notifier().setFollowWatching(value: true);

      expect(result, NotificationToggleResult.enabled);
      expect(fake.requests, 1);
      expect(container.read(reminderSettingsProvider).followWatching, isTrue);
      expect(container.read(notificationPermissionProvider), isTrue);
    });

    test('does not ask again when the permission is already there', () async {
      final fake = FakeNotificationService();
      start(fake);

      await notifier().setFollowWatching(value: true);

      expect(fake.requests, 0);
    });

    test('a refused permission leaves it off', () async {
      final fake = FakeNotificationService(granted: false);
      start(fake);
      cache.watching = [_anime(2)];

      final result = await notifier().setFollowWatching(value: true);

      expect(result, NotificationToggleResult.permissionDenied);
      expect(container.read(reminderSettingsProvider).followWatching, isFalse);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'reminders_follow_watching',
        ),
        isNull,
      );
      expect(anilist.asked, isEmpty);
      expect(cache.reads, isEmpty);
    });

    test('turning it off cancels only the automatic reminders', () async {
      final fake = FakeNotificationService()
        ..followed[1] = 'One'
        ..ids.addAll({1, 2, 3})
        ..pending.addAll({1, 2, 3})
        ..automatic.addAll({2, 3})
        ..optedOut.add(4);
      start(fake, stored: {'reminders_follow_watching': true});

      final result = await notifier().setFollowWatching(value: false);

      expect(result, NotificationToggleResult.disabled);
      expect(container.read(reminderSettingsProvider).followWatching, isFalse);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'reminders_follow_watching',
        ),
        isFalse,
      );
      expect(fake.followed, {1: 'One'});
      expect(fake.automatic, isEmpty);
      expect(fake.optedOut, isEmpty);
      expect(fake.pending, {1});
      expect(container.read(animeNotificationProvider), {1});
    });

    test('once off, the next sync no longer reads the list', () async {
      final fake = FakeNotificationService()..followed[1] = 'One';
      start(fake, stored: {'reminders_follow_watching': true});
      cache.watching = [_anime(2)];
      await notifier().setFollowWatching(value: false);
      cache.reads.clear();

      await notifier().sync(force: true);

      expect(cache.reads, isEmpty);
      expect(anilist.asked.last, [1]);
    });

    test('turning it off waits for a sync already running', () async {
      final fake = FakeNotificationService();
      start(fake, stored: {'reminders_follow_watching': true});
      cache.watching = [_anime(2)];
      anilist
        ..gate = Completer<void>()
        ..answer = {
          2: (status: 'RELEASING', episodes: [_airing(4)]),
        };
      final gate = anilist.gate!;

      final running = notifier().sync();
      await Future<void>.delayed(Duration.zero);
      final turningOff = notifier().setFollowWatching(value: false);
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await Future.wait([running, turningOff]);

      expect(fake.events, ['schedule:2', 'cancelAutomatic']);
      expect(fake.automatic, isEmpty);
    });
  });

  group('turning a reminder off by hand', () {
    FakeNotificationService automaticOn(Map<String, Object> stored) {
      final fake = FakeNotificationService()
        ..ids.add(2)
        ..pending.add(2)
        ..automatic.add(2);
      start(fake, stored: stored);
      return fake;
    }

    test(
      'while Watching is followed keeps the anime from coming back',
      () async {
        final fake = automaticOn({'reminders_follow_watching': true});
        await container.read(reminderSettingsProvider.notifier).ready;

        expect(await toggle(2), NotificationToggleResult.disabled);

        expect(fake.automatic, isEmpty);
        expect(fake.optedOut, {2});
        expect(enabled(2), isFalse);
      },
    );

    test(
      'turning it on again follows it by hand and ends the opt-out',
      () async {
        final fake = automaticOn({'reminders_follow_watching': true});
        await container.read(reminderSettingsProvider.notifier).ready;
        await toggle(2);

        expect(await toggle(2), NotificationToggleResult.enabled);

        expect(fake.optedOut, isEmpty);
        expect(fake.followed, {2: 'Anime 2'});
        expect(fake.automatic, isEmpty);
      },
    );

    test('without it remembers nothing', () async {
      final fake = automaticOn(const {});
      await container.read(reminderSettingsProvider.notifier).ready;

      await toggle(2);

      expect(fake.optedOut, isEmpty);
    });
  });

  group('syncs', () {
    test('run one after the other, so the new lead time wins', () async {
      final fake = following({1: 'One'});
      anilist
        ..gate = Completer<void>()
        ..answer = {
          1: (status: 'RELEASING', episodes: [_airing(4)]),
        };
      final gate = anilist.gate!;

      final running = notifier().sync();
      await Future<void>.delayed(Duration.zero);
      final changing = notifier().setLeadMinutes(60);
      await Future<void>.delayed(Duration.zero);
      expect(anilist.asked, hasLength(1));
      gate.complete();
      await Future.wait([running, changing]);

      expect(fake.leads, [15, 60]);
    });
  });

  test('messages never call a failed schedule "disabled"', () {
    expect(
      NotificationToggleResult.disabled.message(5),
      'Notification disabled',
    );
    expect(
      NotificationToggleResult.tooLate.message(5),
      allOf(contains('Episode 5'), contains('15 minutes')),
    );
    expect(NotificationToggleResult.tooLate.changedState, isFalse);
    expect(NotificationToggleResult.enabled.changedState, isTrue);
  });
}
