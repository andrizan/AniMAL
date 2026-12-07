import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/local/anime_cache.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/providers/anime_notification_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

class _Native {
  final pending = <int, ({String? payload, String time})>{};

  Future<Object?> handle(MethodCall call) async {
    final args = call.arguments;
    switch (call.method) {
      case 'initialize':
        return true;
      case 'areNotificationsEnabled':
      case 'canScheduleExactNotifications':
        return true;
      case 'zonedSchedule':
        final map = args as Map<Object?, Object?>;
        pending[map['id']! as int] = (
          payload: map['payload'] as String?,
          time: map['scheduledDateTime']! as String,
        );
        return null;
      case 'cancel':
        pending.remove((args as Map<Object?, Object?>)['id']);
        return null;
      case 'pendingNotificationRequests':
        return [
          for (final entry in pending.entries)
            {
              'id': entry.key,
              'title': 't',
              'body': 'b',
              'payload': entry.value.payload,
            },
        ];
      default:
        return null;
    }
  }
}

class _AniList extends Fake implements AniListClient {
  Map<int, ({String? status, List<AniListNextAiring> episodes})> answer = {};

  @override
  Future<Map<int, ({String? status, List<AniListNextAiring> episodes})>>
  getUpcomingEpisodes(List<int> malIds) async => {
    for (final id in malIds)
      if (answer[id] != null) id: answer[id]!,
  };
}

class _Cache extends Fake implements AnimeCache {
  List<Anime>? watching = const [];

  @override
  Future<List<Anime>?> getUserAnimeList(
    String status,
    int limit,
    int offset,
  ) async => watching;
}

AniListNextAiring _airing(int episode, Duration from) => AniListNextAiring(
  airingAt: DateTime.now().toUtc().add(from),
  episode: episode,
  timeUntilAiring: from.inSeconds,
);

Anime _anime(int id) =>
    Anime(id: id, title: 'Anime $id', status: 'currently_airing');

int _id(int animeId, int episode) =>
    AnimeNotificationService.reminderId(animeId, episode);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Native native;
  late _AniList anilist;
  late _Cache cache;
  late AnimeNotificationService service;
  late ProviderContainer container;

  setUpAll(() {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  setUp(() {
    native = _Native();
    anilist = _AniList();
    cache = _Cache();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, native.handle);
  });

  tearDown(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  Future<void> launch() async {
    service = AnimeNotificationService(logger: Logger(level: Level.off));
    await service.initialize();
    container = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(service),
        anilistApiProvider.overrideWithValue(anilist),
        animeCacheProvider.overrideWithValue(cache),
      ],
    );
    addTearDown(container.dispose);
  }

  AnimeNotificationNotifier notifier() =>
      container.read(animeNotificationProvider.notifier);

  Future<void> follow(int animeId, {int episode = 3}) =>
      service.scheduleAnimeNotification(
        animeId: animeId,
        title: 'Anime $animeId',
        episode: episode,
        airingAt: DateTime.now().add(const Duration(days: 2)),
      );

  DateTime at(int animeId, int episode) =>
      DateTime.parse('${native.pending[_id(animeId, episode)]!.time}Z');

  test('turning it off keeps the reminders the user asked for', () async {
    await launch();
    await follow(1);
    cache.watching = [_anime(2), _anime(3)];
    anilist.answer = {
      1: (
        status: 'RELEASING',
        episodes: [
          _airing(3, const Duration(days: 2)),
          _airing(4, const Duration(days: 9)),
        ],
      ),
      2: (status: 'RELEASING', episodes: [_airing(5, const Duration(days: 1))]),
      3: (
        status: 'RELEASING',
        episodes: [
          _airing(6, const Duration(days: 1)),
          _airing(7, const Duration(days: 8)),
        ],
      ),
    };

    await notifier().setFollowWatching(value: true);

    expect(native.pending.keys.toSet(), {
      _id(1, 3),
      _id(1, 4),
      _id(2, 5),
      _id(3, 6),
      _id(3, 7),
    });
    expect(service.followedAnime, {1: 'Anime 1'});
    expect(service.automaticAnime, {2, 3});

    await notifier().sync(force: true);

    expect(native.pending, hasLength(5));

    await notifier().setFollowWatching(value: false);

    expect(native.pending.keys.toSet(), {_id(1, 3), _id(1, 4)});
    expect(service.followedAnime, {1: 'Anime 1'});
    expect(service.automaticAnime, isEmpty);
    expect(container.read(animeNotificationProvider), {1});

    await launch();

    expect(service.followedAnime, {1: 'Anime 1'});
    expect(service.automaticAnime, isEmpty);
    expect(service.notificationIds, {1});
  });

  test('an anime that leaves Watching stops being reminded', () async {
    await launch();
    cache.watching = [_anime(2), _anime(3)];
    anilist.answer = {
      2: (status: 'RELEASING', episodes: [_airing(5, const Duration(days: 1))]),
      3: (status: 'RELEASING', episodes: [_airing(6, const Duration(days: 1))]),
    };
    await notifier().setFollowWatching(value: true);
    expect(native.pending.keys.toSet(), {_id(2, 5), _id(3, 6)});

    cache.watching = [_anime(3)];
    await notifier().sync(force: true);

    expect(native.pending.keys.toSet(), {_id(3, 6)});
    expect(service.automaticAnime, {3});
    expect(container.read(animeNotificationProvider), {3});
  });

  test('one that left Watching but was followed by hand stays', () async {
    await launch();
    await follow(2, episode: 5);
    cache.watching = [_anime(2)];
    anilist.answer = {
      2: (status: 'RELEASING', episodes: [_airing(5, const Duration(days: 2))]),
    };
    await notifier().setFollowWatching(value: true);
    expect(service.automaticAnime, isEmpty);

    cache.watching = [];
    await notifier().sync(force: true);

    expect(native.pending.keys.toSet(), {_id(2, 5)});
    expect(service.followedAnime, {2: 'Anime 2'});
  });

  test('one that finished airing stops being reminded', () async {
    await launch();
    cache.watching = [_anime(2)];
    anilist.answer = {
      2: (
        status: 'RELEASING',
        episodes: [_airing(12, const Duration(days: 1))],
      ),
    };
    await notifier().setFollowWatching(value: true);
    expect(native.pending.keys.toSet(), {_id(2, 12)});

    anilist.answer = {2: (status: 'FINISHED', episodes: const [])};
    await notifier().sync(force: true);

    expect(native.pending, isEmpty);
    expect(service.automaticAnime, isEmpty);
    expect(service.notificationIds, isEmpty);
  });

  test(
    'switching one off by hand keeps it off, also after a restart',
    () async {
      await launch();
      cache.watching = [_anime(2), _anime(3)];
      anilist.answer = {
        2: (
          status: 'RELEASING',
          episodes: [_airing(5, const Duration(days: 1))],
        ),
        3: (
          status: 'RELEASING',
          episodes: [_airing(6, const Duration(days: 1))],
        ),
      };
      await notifier().setFollowWatching(value: true);

      final result = await notifier().toggle(
        animeId: 2,
        title: 'Anime 2',
        episode: 5,
        airingAt: DateTime.now().add(const Duration(days: 1)),
      );
      expect(result, NotificationToggleResult.disabled);

      await notifier().sync(force: true);
      expect(native.pending.keys.toSet(), {_id(3, 6)});

      await launch();
      await notifier().sync(force: true);
      expect(native.pending.keys.toSet(), {_id(3, 6)});
      expect(service.optedOutAnime, {2});

      final again = await notifier().toggle(
        animeId: 2,
        title: 'Anime 2',
        episode: 5,
        airingAt: DateTime.now().add(const Duration(days: 1)),
      );
      expect(again, NotificationToggleResult.enabled);
      expect(service.followedAnime, {2: 'Anime 2'});
      expect(service.optedOutAnime, isEmpty);
      expect(service.automaticAnime, {3});
    },
  );

  test(
    'there is one reminder per anime and episode, however often it syncs',
    () async {
      await launch();
      await follow(1);
      cache.watching = [_anime(2)];
      anilist.answer = {
        1: (
          status: 'RELEASING',
          episodes: [_airing(3, const Duration(days: 2))],
        ),
        2: (
          status: 'RELEASING',
          episodes: [
            _airing(5, const Duration(days: 1)),
            _airing(6, const Duration(days: 8)),
          ],
        ),
      };
      await notifier().setFollowWatching(value: true);

      await notifier().sync(force: true);
      await notifier().sync(force: true);

      expect(native.pending.keys.toSet(), {_id(1, 3), _id(2, 5), _id(2, 6)});
    },
  );

  group('changing the lead time', () {
    test('moves the pending reminders and never makes a late one', () async {
      await launch();
      await follow(1);
      anilist.answer = {
        1: (
          status: 'RELEASING',
          episodes: [
            _airing(3, const Duration(minutes: 40)),
            _airing(4, const Duration(hours: 3)),
          ],
        ),
      };
      await notifier().sync(force: true);
      final early = at(1, 3);
      final later = at(1, 4);

      await notifier().setLeadMinutes(60);

      expect(native.pending.keys.toSet(), {_id(1, 3), _id(1, 4)});
      expect(at(1, 3), early);
      expect(at(1, 4), later.subtract(const Duration(minutes: 45)));

      await notifier().setLeadMinutes(5);

      expect(at(1, 4), later.add(const Duration(minutes: 10)));
      expect(at(1, 3), early.add(const Duration(minutes: 10)));
    });

    test('also moves the reminders made for Watching', () async {
      await launch();
      cache.watching = [_anime(2)];
      anilist.answer = {
        2: (
          status: 'RELEASING',
          episodes: [_airing(5, const Duration(days: 1))],
        ),
      };
      await notifier().setFollowWatching(value: true);
      final before = at(2, 5);

      await notifier().setLeadMinutes(30);

      expect(at(2, 5), before.subtract(const Duration(minutes: 15)));
      expect(native.pending, hasLength(1));
    });
  });
}
