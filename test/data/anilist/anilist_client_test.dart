import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:animal/core/network/api_exception.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/local/anilist_cache.dart';
import 'package:animal/data/local/app_database.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/fake_adapter.dart';

class _SchedulePages implements HttpClientAdapter {
  _SchedulePages(this.total, {this.alwaysHasNext = false, this.failPage});

  final int total;
  final bool alwaysHasNext;
  final int? failPage;
  final requestedPages = <int>[];
  var _inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final variables =
        (options.data as Map<String, dynamic>)['variables']
            as Map<String, dynamic>;
    final page = variables['page'] as int;
    requestedPages.add(page);
    _inFlight++;
    if (_inFlight > maxInFlight) maxInFlight = _inFlight;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    _inFlight--;

    if (page == failPage) return ResponseBody.fromString('{}', 500);

    final start = (page - 1) * 50;
    final end = (start + 50).clamp(0, total);
    final body = {
      'data': {
        'Page': {
          'pageInfo': {'hasNextPage': alwaysHasNext || end < total},
          'airingSchedules': [
            for (var i = start; i < end; i++)
              {
                'id': i,
                'airingAt': 1700000000 + i * 60,
                'episode': 1,
                'timeUntilAiring': 0,
                'media': {
                  'id': i + 1,
                  'idMal': i + 1,
                  'title': {'romaji': 'T${i + 1}'},
                },
              },
          ],
        },
      },
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late AppDatabase appDb;
  late AniListClient client;

  setUp(() async {
    final tmp = Directory.systemTemp.createTempSync('anilist_client_');
    appDb = await AppDatabase.open(
      pathOverride: '${tmp.path}/test.db',
      runMigrations: false,
    );
    client = AniListClient(
      cache: SqliteAniListCache(appDb),
      logger: Logger(level: Level.off),
    );
  });

  tearDown(() async {
    await appDb.close();
  });

  Future<(_SchedulePages, int)> refresh(_SchedulePages adapter) async {
    client.dio.httpClientAdapter = adapter;
    final schedule = await client.refreshWeeklySchedule();
    return (adapter, schedule.values.fold<int>(0, (s, l) => s + l.length));
  }

  group('AniListClient weekly schedule paging', () {
    test('a single page needs a single request', () async {
      final (adapter, count) = await refresh(_SchedulePages(30));

      expect(count, 30);
      expect(adapter.requestedPages, [1]);
    });

    test('fetches pages in waves and returns every entry', () async {
      final (adapter, count) = await refresh(_SchedulePages(320));

      expect(count, 320);
      expect(adapter.requestedPages.toSet(), {1, 2, 3, 4, 5, 6, 7});
      expect(adapter.requestedPages.first, 1);
      expect(adapter.maxInFlight, 3);
    });

    test('stops right after the last page of a wave', () async {
      final (adapter, count) = await refresh(_SchedulePages(200));

      expect(count, 200);
      expect(adapter.requestedPages.toSet(), {1, 2, 3, 4});
    });

    test('never requests more pages than the page limit', () async {
      final (adapter, _) = await refresh(
        _SchedulePages(500, alwaysHasNext: true),
      );

      expect(adapter.requestedPages.toSet(), {1, 2, 3, 4, 5, 6, 7, 8, 9, 10});
    });

    test('a failing page fails the whole fetch', () async {
      client.dio.httpClientAdapter = _SchedulePages(320, failPage: 3);

      expect(client.refreshWeeklySchedule(), throwsA(isA<ApiException>()));
    });
  });

  group('AniListClient next airings', () {
    FakeAdapter nextAiringAdapter(Map<int, Map<String, dynamic>> media) =>
        FakeAdapter((o) async {
          final ids =
              ((o.data as Map<String, dynamic>)['variables']
                      as Map<String, dynamic>)['ids']
                  as List<dynamic>;
          return FakeResponse.json({
            'data': {
              'Page': {
                'media': [
                  for (final id in ids)
                    if (media[id] != null) {'idMal': id, ...media[id]!},
                ],
              },
            },
          });
        });

    test('maps each anime to its status and next episode', () async {
      final adapter = nextAiringAdapter({
        1: {
          'status': 'RELEASING',
          'nextAiringEpisode': {
            'airingAt': 1700000000,
            'episode': 4,
            'timeUntilAiring': 600,
          },
        },
        2: {'status': 'FINISHED', 'nextAiringEpisode': null},
      });
      client.dio.httpClientAdapter = adapter;

      final found = await client.getNextAirings([1, 2, 3]);

      expect(found.keys, unorderedEquals([1, 2]));
      expect(found[1]!.status, 'RELEASING');
      expect(found[1]!.next!.episode, 4);
      expect(
        found[1]!.next!.airingAt,
        DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000, isUtc: true),
      );
      expect(found[1]!.next!.timeUntilAiring, 600);
      expect(found[2]!.status, 'FINISHED');
      expect(found[2]!.next, isNull);
    });

    test('asks for fifty ids at a time', () async {
      final adapter = nextAiringAdapter({});
      client.dio.httpClientAdapter = adapter;

      await client.getNextAirings([for (var i = 1; i <= 120; i++) i]);

      final sizes = [
        for (final r in adapter.requests)
          (((r.data as Map<String, dynamic>)['variables']
                      as Map<String, dynamic>)['ids']
                  as List<dynamic>)
              .length,
      ];
      expect(sizes, [50, 50, 20]);
    });

    test('makes no request without ids', () async {
      final adapter = nextAiringAdapter({});
      client.dio.httpClientAdapter = adapter;

      expect(await client.getNextAirings([]), isEmpty);
      expect(adapter.requests, isEmpty);
    });

    test('a failing request fails the call', () async {
      client.dio.httpClientAdapter = FakeAdapter(
        (_) async => const FakeResponse.json({}, status: 500),
      );

      expect(client.getNextAirings([1]), throwsA(isA<ApiException>()));
    });
  });

  group('AniListClient upcoming episodes', () {
    FakeAdapter adapter(Map<int, Map<String, dynamic>> media) =>
        FakeAdapter((o) async {
          final ids =
              ((o.data as Map<String, dynamic>)['variables']
                      as Map<String, dynamic>)['ids']
                  as List<dynamic>;
          return FakeResponse.json({
            'data': {
              'Page': {
                'media': [
                  for (final id in ids)
                    if (media[id] != null) {'idMal': id, ...media[id]!},
                ],
              },
            },
          });
        });

    Map<String, dynamic> node(int episode, int at) => {
      'episode': episode,
      'airingAt': at,
      'timeUntilAiring': 600,
    };

    test('maps each anime to its status and scheduled episodes', () async {
      client.dio.httpClientAdapter = adapter({
        1: {
          'status': 'RELEASING',
          'airingSchedule': {
            'nodes': [node(4, 1700000000), node(5, 1700604800)],
          },
        },
        2: {
          'status': 'FINISHED',
          'airingSchedule': {'nodes': <Object>[]},
        },
        3: {'status': 'RELEASING', 'airingSchedule': null},
      });

      final found = await client.getUpcomingEpisodes([1, 2, 3, 4]);

      expect(found.keys, unorderedEquals([1, 2, 3]));
      expect(found[1]!.status, 'RELEASING');
      expect(found[1]!.episodes.map((e) => e.episode), [4, 5]);
      expect(
        found[1]!.episodes.first.airingAt,
        DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000, isUtc: true),
      );
      expect(found[2]!.episodes, isEmpty);
      expect(found[3]!.episodes, isEmpty);
    });

    test('asks for fifty ids at a time', () async {
      final fake = adapter({});
      client.dio.httpClientAdapter = fake;

      await client.getUpcomingEpisodes([for (var i = 1; i <= 120; i++) i]);

      expect(
        [
          for (final r in fake.requests)
            (((r.data as Map<String, dynamic>)['variables']
                        as Map<String, dynamic>)['ids']
                    as List<dynamic>)
                .length,
        ],
        [50, 50, 20],
      );
    });

    test('makes no request without ids', () async {
      final fake = adapter({});
      client.dio.httpClientAdapter = fake;

      expect(await client.getUpcomingEpisodes([]), isEmpty);
      expect(fake.requests, isEmpty);
    });

    test('a failing request fails the call', () async {
      client.dio.httpClientAdapter = FakeAdapter(
        (_) async => const FakeResponse.json({}, status: 500),
      );

      expect(client.getUpcomingEpisodes([1]), throwsA(isA<ApiException>()));
    });
  });

  group('AniListClient search', () {
    Map<String, dynamic> media(int? idMal, String romaji, {String? english}) =>
        {
          'idMal': idMal,
          'title': {'romaji': romaji, 'english': english, 'native': 'ネイティブ'},
          'coverImage': {'medium': 'm.jpg', 'large': 'l.jpg'},
          'status': 'RELEASING',
          'episodes': 12,
          'averageScore': 67,
          'format': 'TV',
        };

    FakeAdapter reply(List<Map<String, dynamic>> items) => FakeAdapter(
      (_) async => FakeResponse.json({
        'data': {
          'Page': {'media': items},
        },
      }),
    );

    test('maps a hit and sends the query and the page size', () async {
      final fake = reply([
        media(63337, 'FX Senshi Kurumi-chan', english: 'FX Fighter'),
      ]);
      client.dio.httpClientAdapter = fake;

      final hits = await client.searchAnime('fx', limit: 7);

      final variables =
          (fake.requests.single.data as Map<String, dynamic>)['variables']
              as Map<String, dynamic>;
      expect(variables, {'search': 'fx', 'perPage': 7});
      final hit = hits.single;
      expect(hit.malId, 63337);
      expect(hit.title, 'FX Senshi Kurumi-chan');
      expect(hit.titleEnglish, 'FX Fighter');
      expect(hit.titleNative, 'ネイティブ');
      expect(hit.imageMedium, 'm.jpg');
      expect(hit.imageLarge, 'l.jpg');
      expect(hit.status, 'RELEASING');
      expect(hit.episodes, 12);
      expect(hit.averageScore, 67);
      expect(hit.format, 'TV');
    });

    test('leaves out an anime with no MAL id', () async {
      client.dio.httpClientAdapter = reply([
        media(null, 'No MAL id'),
        media(5, 'Has one'),
      ]);

      final hits = await client.searchAnime('fx');

      expect(hits.map((h) => h.malId), [5]);
    });

    test('falls back to the English title when there is no romaji', () async {
      client.dio.httpClientAdapter = reply([
        {
          'idMal': 9,
          'title': {'romaji': null, 'english': 'Only English', 'native': null},
        },
      ]);

      final hit = (await client.searchAnime('fx')).single;

      expect(hit.title, 'Only English');
      expect(hit.imageMedium, isNull);
      expect(hit.averageScore, isNull);
    });

    test('finds nothing for nothing', () async {
      client.dio.httpClientAdapter = reply([]);

      expect(await client.searchAnime('zzzz'), isEmpty);
    });

    test('a failing request fails the call', () async {
      client.dio.httpClientAdapter = FakeAdapter(
        (_) async => const FakeResponse.json({}, status: 500),
      );

      expect(client.searchAnime('fx'), throwsA(isA<ApiException>()));
    });
  });

  group('AniListClient MAL id', () {
    FakeAdapter reply(Object? media) => FakeAdapter(
      (_) async => FakeResponse.json({
        'data': {'Media': media},
      }),
    );

    test('maps an AniList anime to its MAL id', () async {
      final fake = reply({'idMal': 21});
      client.dio.httpClientAdapter = fake;

      expect(await client.getMalId(21), 21);
      final variables =
          (fake.requests.single.data as Map<String, dynamic>)['variables']
              as Map<String, dynamic>;
      expect(variables, {'id': 21});
    });

    test('is null for an anime with no MAL id or none at all', () async {
      client.dio.httpClientAdapter = reply({'idMal': null});
      expect(await client.getMalId(1), isNull);

      client.dio.httpClientAdapter = reply(null);
      expect(await client.getMalId(2), isNull);
    });

    test('asks once per id for the whole session, answer or not', () async {
      final fake = reply({'idMal': 21});
      client.dio.httpClientAdapter = fake;

      await client.getMalId(21);
      await client.getMalId(21);
      final none = reply({'idMal': null});
      client.dio.httpClientAdapter = none;
      await client.getMalId(3);
      await client.getMalId(3);

      expect(fake.requests, hasLength(1));
      expect(none.requests, hasLength(1));
    });

    test('merges concurrent lookups into one request', () async {
      final fake = reply({'idMal': 21});
      client.dio.httpClientAdapter = fake;

      final results = await Future.wait([
        client.getMalId(21),
        client.getMalId(21),
      ]);

      expect(results, [21, 21]);
      expect(fake.requests, hasLength(1));
    });

    test('a failure is not remembered', () async {
      client.dio.httpClientAdapter = FakeAdapter(
        (_) async => const FakeResponse.json({}, status: 500),
      );
      await expectLater(client.getMalId(21), throwsA(isA<ApiException>()));

      client.dio.httpClientAdapter = reply({'idMal': 21});

      expect(await client.getMalId(21), 21);
    });
  });
}
