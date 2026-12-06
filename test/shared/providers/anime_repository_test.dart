import 'dart:io';
import 'dart:typed_data';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/network/api_exception.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/local/anilist_cache.dart';
import 'package:animal/data/local/anime_cache.dart';
import 'package:animal/data/local/app_database.dart';
import 'package:animal/data/local/sqlite_anime_cache.dart';
import 'package:animal/data/mal/mal_api_client.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/season.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/fake_adapter.dart';

Map<String, dynamic> _list(List<int> ids) => {
  'data': [
    for (final id in ids)
      {
        'node': {'id': id, 'title': 'Anime $id'},
      },
  ],
};

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late AppDatabase appDb;
  late AnimeCache cache;
  late ProviderContainer container;
  late FakeAdapter adapter;
  late AnimeRepository repo;
  late FakeResponse Function(RequestOptions o) respond;

  int calls(String pathPart) =>
      adapter.requests.where((o) => o.path.contains(pathPart)).length;

  setUp(() async {
    final tmp = Directory.systemTemp.createTempSync('anime_repo_');
    appDb = await AppDatabase.open(
      pathOverride: '${tmp.path}/test.db',
      runMigrations: false,
    );
    cache = SqliteAnimeCache(appDb);
    respond = (_) => FakeResponse.json(_list([1, 2]));
    adapter = FakeAdapter((o) async {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      return respond(o);
    });
    final dio = fakeDio(adapter);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(appDb),
        animeRepositoryProvider.overrideWith(
          (ref) => AnimeRepository(ref, MalApiClient(dio), cache),
        ),
      ],
    );
    repo = container.read(animeRepositoryProvider);
  });

  tearDown(() async {
    container.dispose();
    await appDb.close();
  });

  group('search', () {
    test('sends the query and caches the result per query', () async {
      final first = await repo.searchAnime('naruto');
      final again = await repo.searchAnime('naruto');

      expect(first.map((a) => a.id), [1, 2]);
      expect(again.map((a) => a.id), [1, 2]);
      expect(calls('/anime'), 1);
      expect(adapter.requests.single.queryParameters['q'], 'naruto');
      expect(adapter.requests.single.queryParameters['limit'], 20);
    });

    test('treats different queries as different cache entries', () async {
      await repo.searchAnime('naruto');
      await repo.searchAnime('bleach');

      expect(calls('/anime'), 2);
    });

    test('caches each limit on its own, and a limit only once', () async {
      await repo.searchAnime('naruto', limit: 100);
      await repo.searchAnime('naruto');
      await repo.searchAnime('naruto', limit: 100);
      await repo.searchAnime('naruto');

      expect(calls('/anime'), 2);
      expect(adapter.requests.map((o) => o.queryParameters['limit']), [
        100,
        20,
      ]);
    });

    test(
      'keeps the year an anime started when it is read back from the cache',
      () async {
        respond = (_) => const FakeResponse.json({
          'data': [
            {
              'node': {'id': 1, 'title': 'A', 'start_date': '2008-04-05'},
            },
            {
              'node': {
                'id': 2,
                'title': 'B',
                'start_season': {'year': 2011, 'season': 'winter'},
              },
            },
            {
              'node': {'id': 3, 'title': 'C'},
            },
          ],
        });

        final fresh = await repo.searchAnime('naruto', limit: 100);
        final cached = await repo.searchAnime('naruto', limit: 100);

        expect(calls('/anime'), 1);
        expect(fresh.map((a) => a.startYear), [2008, 2011, null]);
        expect(cached.map((a) => a.startYear), [2008, 2011, null]);
      },
    );

    test('a later list without the year does not erase it', () async {
      respond = (_) => const FakeResponse.json({
        'data': [
          {
            'node': {'id': 1, 'title': 'A', 'start_date': '2008-04-05'},
          },
        ],
      });
      await repo.searchAnime('naruto', limit: 100);

      respond = (_) => FakeResponse.json(_list([1]));
      await repo.getAnimeRanking();

      expect((await cache.getCachedAnime(1))?.startYear, 2008);
    });

    test('merges concurrent identical searches into one request', () async {
      await Future.wait([
        repo.searchAnime('xxx'),
        repo.searchAnime('xxx'),
        repo.searchAnime('xxx'),
      ]);

      expect(calls('/anime'), 1);
    });
  });

  group('short search through AniList', () {
    late FakeAdapter anilistAdapter;
    late AniListClient anilist;
    late AnimeRepository withAniList;
    var anilistMedia = <Map<String, dynamic>>[];

    Map<String, dynamic> media(
      int? idMal,
      String romaji, {
      String? english,
      String? status = 'RELEASING',
      int? episodes = 12,
      num? score = 67,
      String? format = 'TV',
      int? year = 2025,
    }) => {
      'idMal': idMal,
      'title': {'romaji': romaji, 'english': english, 'native': 'ネイティブ'},
      'coverImage': {'medium': 'm.jpg', 'large': 'l.jpg'},
      'status': status,
      'episodes': episodes,
      'averageScore': score,
      'format': format,
      'startDate': {'year': year, 'month': null, 'day': null},
    };

    int anilistCalls() => anilistAdapter.requests.length;

    setUp(() {
      anilistMedia = [
        media(
          63337,
          'FX Senshi Kurumi-chan',
          english: 'FX Fighter Kurumi-chan',
        ),
      ];
      anilistAdapter = FakeAdapter(
        (o) async => FakeResponse.json({
          'data': {
            'Page': {'media': anilistMedia},
          },
        }),
      );
      anilist = AniListClient(cache: SqliteAniListCache(appDb));
      anilist.dio.httpClientAdapter = anilistAdapter;
      withAniList = container.read(
        Provider<AnimeRepository>(
          (ref) => AnimeRepository(
            ref,
            MalApiClient(fakeDio(adapter)),
            cache,
            null,
            anilist,
          ),
        ),
      );
    });

    test(
      'a query under three letters goes to AniList and never to MAL',
      () async {
        final results = await withAniList.searchAnime('fx');

        expect(anilistCalls(), 1);
        expect(calls('/anime'), 0);
        expect(results, hasLength(1));
      },
    );

    test('a hit is shown in MAL terms', () async {
      final hit = (await withAniList.searchAnime('fx')).single;

      expect(hit.id, 63337);
      expect(hit.title, 'FX Senshi Kurumi-chan');
      expect(hit.alternativeTitles?.en, 'FX Fighter Kurumi-chan');
      expect(hit.alternativeTitles?.ja, 'ネイティブ');
      expect(hit.mainPicture?.large, 'l.jpg');
      expect(hit.mean, 6.7);
      expect(hit.numEpisodes, 12);
      expect(hit.status, 'currently_airing');
      expect(hit.mediaType, 'tv');
      expect(hit.myListStatus, isNull);
    });

    test('a hit carries the year it started', () async {
      anilistMedia = [
        media(1, 'Dated', year: 2021),
        media(2, 'Undated', year: null),
      ];

      final results = await withAniList.searchAnime('fx');

      expect(results.map((a) => a.startYear), [2021, null]);
    });

    test('a stored anime without a year takes the one AniList knows', () async {
      await cache.saveUserAnimeList('watching', 50, 0, [
        const Anime(id: 63337, title: 'FX Senshi Kurumi-chan', mean: 7.16),
      ]);

      final hit = (await withAniList.searchAnime('fx')).single;

      expect(hit.mean, 7.16);
      expect(hit.startYear, 2025);
    });

    test('a stored anime keeps the year MAL gave it', () async {
      await cache.saveSearchResults('frieren', 100, [
        const Anime(id: 63337, title: 'FX Senshi Kurumi-chan', startYear: 2019),
      ]);

      final hit = (await withAniList.searchAnime('fx')).single;

      expect(hit.startYear, 2019);
    });

    test('an anime AniList cannot map to MAL is left out', () async {
      anilistMedia = [media(null, 'No MAL id'), ...anilistMedia];

      final results = await withAniList.searchAnime('fx');

      expect(results.map((a) => a.id), [63337]);
    });

    test(
      'an anime MAL data is stored for keeps that data, status included',
      () async {
        await cache.saveUserAnimeList('watching', 50, 0, [
          const Anime(
            id: 63337,
            title: 'FX Senshi Kurumi-chan',
            mean: 7.16,
            numEpisodes: 12,
            myListStatus: MyListStatus(
              status: WatchStatus.watching,
              numEpisodesWatched: 3,
              score: 8,
            ),
          ),
        ]);

        final hit = (await withAniList.searchAnime('fx')).single;

        expect(hit.mean, 7.16);
        expect(hit.myListStatus?.status, WatchStatus.watching);
        expect(hit.myListStatus?.numEpisodesWatched, 3);
        expect(hit.myListStatus?.score, 8);
      },
    );

    test('never writes AniList data over the stored anime', () async {
      await withAniList.searchAnime('fx');

      expect(await cache.getCachedAnime(63337), isNull);
    });

    test('is remembered for a minute, whatever the case or spacing', () async {
      await withAniList.searchAnime('fx');
      await withAniList.searchAnime(' FX ');

      expect(anilistCalls(), 1);
    });

    test('merges concurrent identical searches into one request', () async {
      await Future.wait([
        withAniList.searchAnime('fx'),
        withAniList.searchAnime('fx'),
      ]);

      expect(anilistCalls(), 1);
    });

    test('a different short query asks again', () async {
      await withAniList.searchAnime('fx');
      await withAniList.searchAnime('hz');

      expect(anilistCalls(), 2);
    });

    test('a failing AniList surfaces as an API error', () async {
      anilistAdapter = FakeAdapter(
        (_) async => const FakeResponse.json({}, status: 500),
      );
      anilist.dio.httpClientAdapter = anilistAdapter;

      expect(withAniList.searchAnime('fx'), throwsA(isA<ApiException>()));
    });

    test(
      'without an AniList client it finds nothing and does not ask MAL',
      () async {
        final results = await repo.searchAnime('fx');

        expect(results, isEmpty);
        expect(calls('/anime'), 0);
      },
    );

    test('three letters still go to MAL', () async {
      await withAniList.searchAnime('fxx');

      expect(calls('/anime'), 1);
      expect(anilistCalls(), 0);
    });
  });

  group('seasonal', () {
    test('requests the season endpoint and caches the list', () async {
      await repo.getSeasonalAnime(year: 2026, season: Season.fall);
      await repo.getSeasonalAnime(year: 2026, season: Season.fall);

      expect(calls('/anime/season/2026/fall'), 1);
    });

    test(
      'a season that is not published yet is an empty cached list',
      () async {
        respond = (_) => const FakeResponse.json({}, status: 404);

        final first = await repo.getSeasonalAnime(
          year: 2030,
          season: Season.winter,
        );
        final second = await repo.getSeasonalAnime(
          year: 2030,
          season: Season.winter,
        );

        expect(first, isEmpty);
        expect(second, isEmpty);
        expect(calls('/season/'), 1);
      },
    );

    test('other failures are not swallowed', () async {
      respond = (_) => const FakeResponse.json({}, status: 500);

      await expectLater(
        repo.getSeasonalAnime(year: 2026, season: Season.fall),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 500),
        ),
      );
    });

    test('asks for the whole season in one page', () async {
      await repo.getSeasonalAnime(year: 2026, season: Season.fall);

      expect(
        adapter.requests.single.queryParameters['limit'],
        ApiConstants.malSeasonPageSize,
      );
    });

    test(
      'refreshSeasonalAnime ignores the cache and stores the new list',
      () async {
        await repo.getSeasonalAnime(year: 2026, season: Season.fall);
        respond = (_) => FakeResponse.json(_list([3]));

        final refreshed = await repo.refreshSeasonalAnime(
          year: 2026,
          season: Season.fall,
        );

        expect(refreshed.map((a) => a.id), [3]);
        expect(calls('/anime/season/2026/fall'), 2);
        final again = await repo.getSeasonalAnime(
          year: 2026,
          season: Season.fall,
        );
        expect(again.map((a) => a.id), [3]);
        expect(calls('/anime/season/2026/fall'), 2);
      },
    );

    test(
      'refreshSeasonalAnime fails when MAL fails, keeping the cache',
      () async {
        await repo.getSeasonalAnime(year: 2026, season: Season.fall);
        respond = (_) => const FakeResponse.json({}, status: 500);

        await expectLater(
          repo.refreshSeasonalAnime(year: 2026, season: Season.fall),
          throwsA(isA<ServerException>()),
        );

        final kept = await repo.getSeasonalAnime(
          year: 2026,
          season: Season.fall,
        );
        expect(kept.map((a) => a.id), [1, 2]);
      },
    );
  });

  test('ranking sends its type and caches per type', () async {
    await repo.getAnimeRanking(rankingType: 'airing');
    await repo.getAnimeRanking(rankingType: 'airing');
    await repo.getAnimeRanking();

    expect(calls('/ranking'), 2);
    expect(adapter.requests.first.queryParameters['ranking_type'], 'airing');
  });

  group('undated upcoming', () {
    setUp(() {
      respond = (_) => const FakeResponse.json({
        'data': [
          {
            'node': {'id': 1, 'title': 'Undated'},
          },
          {
            'node': {'id': 2, 'title': 'Dated', 'start_date': '2027-04'},
          },
        ],
      });
    });

    test(
      'lists the anime without a start date and caches the result',
      () async {
        final first = await repo.getUndatedUpcomingAnime();
        final again = await repo.getUndatedUpcomingAnime();

        expect(first.map((a) => a.id), [1]);
        expect(again.map((a) => a.id), [1]);
        expect(calls('/ranking'), 1);
      },
    );

    test(
      'does not share a cache entry with the plain upcoming ranking',
      () async {
        await repo.getUndatedUpcomingAnime();
        final ranking = await repo.getAnimeRanking(rankingType: 'upcoming');

        expect(ranking.map((a) => a.id), [1, 2]);
        expect(calls('/ranking'), 2);
      },
    );

    test(
      'refreshUndatedUpcomingAnime ignores the cache and stores the new list',
      () async {
        await repo.getUndatedUpcomingAnime();
        respond = (_) => const FakeResponse.json({
          'data': [
            {
              'node': {'id': 3, 'title': 'Newly announced'},
            },
          ],
        });

        final refreshed = await repo.refreshUndatedUpcomingAnime();

        expect(refreshed.map((a) => a.id), [3]);
        expect(calls('/ranking'), 2);
        expect((await repo.getUndatedUpcomingAnime()).map((a) => a.id), [3]);
        expect(calls('/ranking'), 2);
      },
    );
  });

  group('detail', () {
    setUp(() {
      respond = (_) => const FakeResponse.json({
        'id': 5,
        'title': 'Detail',
        'synopsis': 'Long text',
        'genres': [
          {'id': 1, 'name': 'Action'},
        ],
      });
    });

    test('fetches once and then serves from the cache', () async {
      final first = await repo.getAnimeDetail(5);
      final second = await repo.getAnimeDetail(5);

      expect(first!.title, 'Detail');
      expect(second!.synopsis, 'Long text');
      expect(second.genres.single.name, 'Action');
      expect(calls('/anime/5'), 1);
    });

    test('an unknown anime is null and is asked about again later', () async {
      respond = (_) => const FakeResponse.json({}, status: 404);

      expect(await repo.getAnimeDetail(5), isNull);
      expect(await repo.getAnimeDetail(5), isNull);
      expect(calls('/anime/5'), 2);
    });

    test(
      'refreshAnimeDetail ignores the cache and stores the new data',
      () async {
        await repo.getAnimeDetail(5);
        respond = (_) => const FakeResponse.json({'id': 5, 'title': 'Renamed'});

        final refreshed = await repo.refreshAnimeDetail(5);

        expect(refreshed!.title, 'Renamed');
        expect(calls('/anime/5'), 2);
        expect((await repo.getAnimeDetail(5))!.title, 'Renamed');
      },
    );

    test(
      'refreshAnimeDetail fails when MAL fails, keeping the cache',
      () async {
        await repo.getAnimeDetail(5);
        respond = (_) => const FakeResponse.json({}, status: 500);

        await expectLater(
          repo.refreshAnimeDetail(5),
          throwsA(isA<DioException>()),
        );

        expect((await repo.getAnimeDetail(5))!.title, 'Detail');
      },
    );
  });

  group('user info', () {
    test('is cached after the first load', () async {
      respond = (_) => const FakeResponse.json({
        'id': 1,
        'name': 'andrizan',
        'anime_statistics': {'num_items_completed': 120, 'mean_score': 7.9},
      });

      final first = await repo.getUserInfo();
      final second = await repo.getUserInfo();

      expect(first!.name, 'andrizan');
      expect(second!.animeStatistics!.numItemsCompleted, 120);
      expect(second.animeStatistics!.meanScore, 7.9);
      expect(calls('/users/@me'), 1);
    });

    test('refreshUserInfo fetches again and stores the new profile', () async {
      respond = (_) => const FakeResponse.json({'id': 1, 'name': 'before'});
      await repo.getUserInfo();
      respond = (_) => const FakeResponse.json({'id': 1, 'name': 'after'});

      final refreshed = await repo.refreshUserInfo();

      expect(refreshed!.name, 'after');
      expect(calls('/users/@me'), 2);
      expect((await repo.getUserInfo())!.name, 'after');
      expect(calls('/users/@me'), 2);
    });

    test('refreshUserInfo fails when MAL fails, keeping the cache', () async {
      respond = (_) => const FakeResponse.json({'id': 1, 'name': 'before'});
      await repo.getUserInfo();
      respond = (_) => const FakeResponse.json({}, status: 500);

      await expectLater(
        repo.refreshUserInfo(),
        throwsA(isA<ServerException>()),
      );

      expect((await repo.getUserInfo())!.name, 'before');
    });
  });

  group('getCachedAnime', () {
    test('serves a stored anime and makes no request', () async {
      await cache.saveSearchResults('q', 20, [
        const Anime(id: 1, title: 'Stored'),
      ]);

      final anime = await repo.getCachedAnime(1);

      expect(anime!.title, 'Stored');
      expect(adapter.requests, isEmpty);
    });

    test('is null for an anime never fetched, without asking', () async {
      expect(await repo.getCachedAnime(1), isNull);
      expect(adapter.requests, isEmpty);
    });
  });

  group('error mapping', () {
    Future<Object?> failWith(FakeResponse Function(RequestOptions o) r) async {
      respond = r;
      try {
        await repo.searchAnime('boom');
      } on Object catch (e) {
        return e;
      }
      return null;
    }

    test('401 becomes unauthorized', () async {
      expect(
        await failWith((_) => const FakeResponse.json({}, status: 401)),
        isA<UnauthorizedException>(),
      );
    });

    test('other HTTP statuses carry their code', () async {
      final e = await failWith((_) => const FakeResponse.json({}, status: 503));

      expect(
        e,
        isA<ServerException>().having((x) => x.statusCode, 'code', 503),
      );
    });

    test('connection problems become a network error', () async {
      final dio = Dio(
        BaseOptions(baseUrl: 'https://api.test/v2'),
      )..httpClientAdapter = _ThrowingAdapter(DioExceptionType.connectionError);
      final broken = AnimeRepository(_ref(container), MalApiClient(dio), cache);

      await expectLater(
        broken.searchAnime('xxx'),
        throwsA(isA<NetworkException>()),
      );
    });

    test('timeouts become a network error', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test/v2'))
        ..httpClientAdapter = _ThrowingAdapter(DioExceptionType.receiveTimeout);
      final broken = AnimeRepository(_ref(container), MalApiClient(dio), cache);

      await expectLater(
        broken.searchAnime('xxx'),
        throwsA(isA<NetworkException>()),
      );
    });
  });

  group('cache writes', () {
    test('a list that cannot be stored is still returned', () async {
      final broken = AnimeRepository(
        _ref(container),
        MalApiClient(fakeDio(adapter)),
        _SaveFailingCache(appDb),
      );

      final list = await broken.getAnimeRanking();

      expect(list.map((a) => a.id), [1, 2]);
    });
  });

  group('stale fallback', () {
    test(
      'an invalidated user list is served from disk when the network fails',
      () async {
        respond = (_) => FakeResponse.json(_list([1, 2, 3]));
        await repo.getUserAnimeList(status: WatchStatus.completed);
        await cache.invalidateUserAnimeList('completed', 500, 0);
        respond = (_) => const FakeResponse.json({}, status: 500);

        final list = await repo.getUserAnimeList(status: WatchStatus.completed);

        expect(list.map((a) => a.id), [1, 2, 3]);
      },
    );

    test('with nothing cached the failure is reported', () async {
      respond = (_) => const FakeResponse.json({}, status: 500);

      await expectLater(
        repo.getUserAnimeList(status: WatchStatus.completed),
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('mutations', () {
    test(
      'a failed update is mapped and does not bump the list version',
      () async {
        respond = (_) => const FakeResponse.json({}, status: 500);
        final before = container.read(animeListVersionProvider);

        await expectLater(
          repo.updateAnimeListStatus(1, numWatchedEpisodes: 3),
          throwsA(isA<ServerException>()),
        );

        expect(container.read(animeListVersionProvider), before);
      },
    );

    test(
      'a failed removal is mapped and does not bump the list version',
      () async {
        respond = (_) => const FakeResponse.json({}, status: 500);
        final before = container.read(animeListVersionProvider);

        await expectLater(
          repo.deleteAnimeFromList(1),
          throwsA(isA<ServerException>()),
        );

        expect(container.read(animeListVersionProvider), before);
      },
    );

    test('a successful update bumps the version once', () async {
      respond = (_) => const FakeResponse.json({
        'status': 'watching',
        'num_episodes_watched': 4,
      });
      final before = container.read(animeListVersionProvider);

      final updated = await repo.updateAnimeListStatus(
        1,
        numWatchedEpisodes: 4,
      );

      expect(updated.numEpisodesWatched, 4);
      expect(container.read(animeListVersionProvider), before + 1);
    });
  });
}

Ref _ref(ProviderContainer c) => c.read(_refProvider);

final _refProvider = Provider<Ref>((ref) => ref);

class _SaveFailingCache extends SqliteAnimeCache {
  new(super._appDb);

  @override
  Future<void> saveAnimeRanking(
    String rankingType,
    int limit,
    List<Anime> results,
  ) async {
    throw StateError('database is locked');
  }
}

class _ThrowingAdapter implements HttpClientAdapter {
  new(this.type);

  final DioExceptionType type;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(requestOptions: options, type: type);
  }

  @override
  void close({bool force = false}) {}
}
