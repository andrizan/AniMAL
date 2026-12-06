import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/providers/anime_notification_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeNotificationService extends Fake implements AnimeNotificationService {
  FakeNotificationService({
    this.granted = true,
    this.result = ScheduleResult.scheduled,
  });

  bool granted;
  ScheduleResult result;
  final ids = <int>{};
  final pending = <int>{};
  final followed = <int, String>{};
  final scheduled = <({int id, int episode, bool follow})>[];
  final keptEpisodes = <int, Set<int>>{};
  final cancelled = <int>[];

  @override
  Map<int, String> get followedAnime => Map.unmodifiable(followed);

  @override
  bool get permissionGranted => granted;

  @override
  Set<int> get notificationIds => Set.unmodifiable(ids);

  @override
  Future<bool> requestPermission() async => granted;

  @override
  Future<ScheduleResult> scheduleAnimeNotification({
    required int animeId,
    required String title,
    required int episode,
    required DateTime airingAt,
    bool follow = true,
  }) async {
    scheduled.add((id: animeId, episode: episode, follow: follow));
    if (result == ScheduleResult.scheduled) {
      ids.add(animeId);
      pending.add(animeId);
      if (follow) followed[animeId] = title;
    }
    return result;
  }

  @override
  Future<void> cancelNotification(int animeId) async {
    await Future<void>.delayed(Duration.zero);
    ids.remove(animeId);
    pending.remove(animeId);
    followed.remove(animeId);
    cancelled.add(animeId);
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

class _AniList extends Fake implements AniListClient {
  final asked = <List<int>>[];
  Object? failure;
  Map<int, ({String? status, List<AniListNextAiring> episodes})> answer = {};

  @override
  Future<Map<int, ({String? status, List<AniListNextAiring> episodes})>>
  getUpcomingEpisodes(List<int> malIds) async {
    asked.add(malIds);
    if (failure != null) throw failure!;
    return answer;
  }
}

AniListNextAiring _airing(int episode, {int days = 3}) => AniListNextAiring(
  airingAt: DateTime.now().toUtc().add(Duration(days: days)),
  episode: episode,
  timeUntilAiring: days * 86400,
);

void main() {
  late FakeNotificationService service;
  late _AniList anilist;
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

  void start(FakeNotificationService fake) {
    service = fake;
    anilist = _AniList();
    container = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(service),
        anilistApiProvider.overrideWithValue(anilist),
      ],
    );
    addTearDown(container.dispose);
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
    FakeNotificationService following(Map<int, String> anime) {
      final fake = FakeNotificationService()..followed.addAll(anime);
      start(fake);
      return fake;
    }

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
