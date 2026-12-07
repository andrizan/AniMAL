import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/network/api_exception.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/utils/anilist_mappings.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/local/anime_cache.dart';
import 'package:animal/data/local/sqlite_anime_cache.dart';
import 'package:animal/data/mal/mal_api_client.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/data/models/mal_user.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/season.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/shared/providers/anilist_providers.dart'
    show anilistApiProvider;
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:logger/logger.dart';

/// Bumped whenever the user mutates their anime list. Providers that show
/// `myListStatus` (user list, calendar, airing, search) watch this so the
/// updated value propagates everywhere without manually invalidating each
/// provider at every call site.
class AnimeListVersionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() {
    state = state + 1;
  }
}

final animeListVersionProvider =
    NotifierProvider<AnimeListVersionNotifier, int>(
      AnimeListVersionNotifier.new,
    );

/// Provider for [MalApiClient].
final malAnimeApiProvider = Provider<MalApiClient>((ref) {
  return MalApiClient(ref.watch(dioProvider));
});

/// High-level repository that wraps [MalApiClient] with error handling,
/// persistent caching, stale-while-revalidate, and in-flight deduplication.
class AnimeRepository {
  new(this._ref, this._api, this._cache, [this._logger, this._anilistApi]);

  final Ref _ref;
  final MalApiClient _api;
  final AnimeCache _cache;
  final Logger? _logger;
  final AniListClient? _anilistApi;

  static const _ttlShort = Duration(minutes: 1);
  static const _ttlUserList = Duration(minutes: 3);
  static const _ttlMedium = Duration(minutes: 10);
  static const _ttlLong = Duration(minutes: 15);

  final Map<String, Future<dynamic>> _inFlight = <String, Future<dynamic>>{};

  // ---------- Search / Seasonal / Ranking (SWR over List<Anime>) ----------

  Future<List<Anime>> searchAnime(String query, {int limit = 20}) {
    if (query.trim().length < ApiConstants.malSearchMinLength) {
      return _searchShort(query.trim(), limit);
    }
    final key = SqliteAnimeCache.searchKey(query, limit);
    return _swrList<Anime>(
      key: key,
      ttl: _ttlShort,
      readFresh: () => _cache.getSearchResults(query, limit),
      networkFetch: () => _api.searchAnime(query, limit: limit),
      writeCache: (list) => _cache.saveSearchResults(query, limit, list),
    );
  }

  final Map<String, ({DateTime at, List<Anime> results})> _shortSearches = {};

  /// MAL refuses a query this short, so AniList answers it. A hit MAL data is
  /// already stored for is shown from that, personal status included, so an
  /// anime on the list never looks as if it were not. The results live in
  /// memory only: stored, AniList's thinner data would replace MAL's.
  Future<List<Anime>> _searchShort(String query, int limit) {
    final key = 'search_short:${query.toLowerCase()}:$limit';
    final cached = _shortSearches[key];
    if (cached != null && DateTime.now().difference(cached.at) < _ttlShort) {
      return Future.syncValue(cached.results);
    }
    return _deduped<List<Anime>>(key, () async {
      final anilist = _anilistApi;
      if (anilist == null) return const <Anime>[];
      final hits = await anilist.searchAnime(query, limit: limit);
      final results = <Anime>[
        for (final hit in hits) await _shortSearchHit(hit),
      ];
      _shortSearches[key] = (at: DateTime.now(), results: results);
      return results;
    });
  }

  Future<Anime> _shortSearchHit(AniListSearchHit hit) async {
    final stored = await _cache.getCachedAnime(hit.malId);
    if (stored == null) return animeFromSearchHit(hit);
    return stored.startYear == null
        ? stored.copyWith(startYear: hit.startYear)
        : stored;
  }

  Future<List<Anime>> getSeasonalAnime({
    required int year,
    required Season season,
    int limit = ApiConstants.malSeasonPageSize,
  }) {
    final key = SqliteAnimeCache.seasonalKey(year, season.value, limit);
    // Empty results are cached too: a future/empty season would otherwise
    // hit the network on every provider rebuild because `fetchedAt` is
    // never written.
    return _swrList<Anime>(
      key: key,
      ttl: _ttlLong,
      readFresh: () => _cache.getSeasonalAnime(year, season.value, limit),
      networkFetch: () => _fetchSeasonalNetwork(year, season, limit),
      writeCache: (list) =>
          _cache.saveSeasonalAnime(year, season.value, limit, list),
    );
  }

  /// Force-fetches a season and stores it; see [_refresh].
  Future<List<Anime>> refreshSeasonalAnime({
    required int year,
    required Season season,
    int limit = ApiConstants.malSeasonPageSize,
  }) {
    return _refresh<List<Anime>>(
      key: SqliteAnimeCache.seasonalKey(year, season.value, limit),
      networkFetch: () => _fetchSeasonalNetwork(year, season, limit),
      writeCache: (list) =>
          _cache.saveSeasonalAnime(year, season.value, limit, list),
    );
  }

  /// A season MAL has not published yet is an empty list, not a failure.
  Future<List<Anime>> _fetchSeasonalNetwork(
    int year,
    Season season,
    int limit,
  ) async {
    try {
      return await _api.getSeasonalAnime(
        year: year,
        season: season,
        limit: limit,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        _logger?.i('Season $season $year not available yet');
        return <Anime>[];
      }
      rethrow;
    }
  }

  Future<List<Anime>> getAnimeRanking({
    String rankingType = 'all',
    int limit = 20,
  }) {
    final key = SqliteAnimeCache.rankingKey(rankingType, limit);
    return _swrList<Anime>(
      key: key,
      ttl: _ttlMedium,
      readFresh: () => _cache.getAnimeRanking(rankingType, limit),
      networkFetch: () =>
          _api.getAnimeRanking(rankingType: rankingType, limit: limit),
      writeCache: (list) => _cache.saveAnimeRanking(rankingType, limit, list),
    );
  }

  static const _undatedRankingType = 'upcoming_undated';

  Future<List<Anime>> getUndatedUpcomingAnime() {
    const limit = ApiConstants.malRankingPageSize;
    return _swrList<Anime>(
      key: SqliteAnimeCache.rankingKey(_undatedRankingType, limit),
      ttl: _ttlMedium,
      readFresh: () => _cache.getAnimeRanking(_undatedRankingType, limit),
      networkFetch: _api.getUndatedUpcomingAnime,
      writeCache: (list) =>
          _cache.saveAnimeRanking(_undatedRankingType, limit, list),
    );
  }

  /// Force-fetches the undated upcoming anime and stores them; see [_refresh].
  Future<List<Anime>> refreshUndatedUpcomingAnime() {
    const limit = ApiConstants.malRankingPageSize;
    return _refresh<List<Anime>>(
      key: SqliteAnimeCache.rankingKey(_undatedRankingType, limit),
      networkFetch: _api.getUndatedUpcomingAnime,
      writeCache: (list) =>
          _cache.saveAnimeRanking(_undatedRankingType, limit, list),
    );
  }

  // ---------- Detail (SWR over T?) ----------

  Future<AnimeDetail?> getAnimeDetail(int animeId) {
    final key = SqliteAnimeCache.detailKey(animeId);
    // SQLite first: only fetch MAL when cache is missing/expired.
    // AniList extra is loaded exclusively via `anilistAnimeExtraProvider`
    // so a detail open never fans out to AniList implicitly.
    return _swrNullable<AnimeDetail>(
      key: key,
      ttl: _ttlLong,
      readFresh: () => _cache.getAnimeDetail(animeId),
      networkFetch: () => _fetchAnimeDetailNetwork(animeId),
      writeCache: (d) async {
        if (d != null) await _cache.saveAnimeDetail(d);
      },
      isMissingNetworkValue: (v) => v == null,
    );
  }

  Future<AnimeDetail?> _fetchAnimeDetailNetwork(int animeId) async {
    try {
      return await _api.getAnimeDetail(animeId);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        _logger?.i('Anime $animeId not found on MAL');
        return null;
      }
      rethrow;
    }
  }

  /// Force refresh of a single anime across BOTH sources at once: MAL detail
  /// and AniList extra are fetched in parallel and merged into SQLite.
  /// Partial responses never erase existing cached data (merge-on-save).
  /// Throws when the MAL fetch fails; AniList failures are best-effort.
  Future<AnimeDetail?> refreshAnimeDetail(int animeId) async {
    final results = await Future.wait<Object?>([
      _fetchAnimeDetailNetwork(animeId),
      _refreshAniListExtra(animeId),
    ]);
    final detail = results[0] as AnimeDetail?;
    if (detail != null) {
      await _cache.saveAnimeDetail(detail);
    }
    return detail;
  }

  Future<Object?> _refreshAniListExtra(int malId) async {
    final api = _anilistApi;
    if (api == null) return null;
    try {
      return await api.refreshAnimeExtra(malId);
    } on Exception catch (e) {
      _logger?.w('AniList extra refresh failed for $malId', error: e);
      return null;
    }
  }

  // ---------- User list / User info (SWR with stale fallback) ----------

  Future<List<Anime>> getUserAnimeList({
    WatchStatus status = WatchStatus.watching,
  }) {
    const limit = ApiConstants.malUserListPageSize;
    final key = SqliteAnimeCache.userListKey(status.value, limit, 0);
    return _swrList<Anime>(
      key: key,
      ttl: _ttlUserList,
      readFresh: () => _cache.getUserAnimeList(status.value, limit, 0),
      networkFetch: () => _api.getUserAnimeList(status: status),
      writeCache: (list) =>
          _cache.saveUserAnimeList(status.value, limit, 0, list),
    );
  }

  static const _userInfoKey = 'userInfo';

  Future<MalUser?> getUserInfo() {
    return _swrNullable<MalUser>(
      key: _userInfoKey,
      ttl: _ttlMedium,
      readFresh: _cache.getUserInfo,
      networkFetch: _api.getUserInfo,
      writeCache: (u) async {
        if (u != null) await _cache.saveUserInfo(u);
      },
    );
  }

  /// Force-fetches the user's profile and stores it; see [_refresh].
  Future<MalUser?> refreshUserInfo() {
    return _refresh<MalUser?>(
      key: _userInfoKey,
      networkFetch: _api.getUserInfo,
      writeCache: (u) async {
        if (u != null) await _cache.saveUserInfo(u);
      },
    );
  }

  // ---------- Mutations ----------

  Future<void> deleteAnimeFromList(int animeId) async {
    try {
      await _api.deleteAnimeFromList(animeId);
      await _applyListRemoval(animeId);
      _bumpListVersion();
    } on DioException catch (e) {
      _logger?.e('deleteAnimeFromList failed', error: e);
      throw _mapDioException(e);
    }
  }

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
    try {
      final episodes =
          numWatchedEpisodes ??
          (status == WatchStatus.completed
              ? await _totalEpisodes(animeId)
              : null);
      final updated = await _api.updateAnimeListStatus(
        animeId,
        status: status,
        numWatchedEpisodes: episodes,
        score: score,
        isRewatching: isRewatching,
        priority: priority,
        rewatchValue: rewatchValue,
        comments: comments,
      );
      await _applyListMutation(animeId, updated);
      _bumpListVersion();
      return updated;
    } on DioException catch (e) {
      _logger?.e('updateAnimeListStatus failed', error: e);
      throw _mapDioException(e);
    }
  }

  /// The episode count of an anime, from what is stored or, failing that,
  /// from its detail. Null when MAL does not know it.
  Future<int?> _totalEpisodes(int animeId) async {
    try {
      final stored = (await _cache.getCachedAnime(animeId))?.numEpisodes;
      if (stored != null && stored > 0) return stored;
      final detail = await getAnimeDetail(animeId);
      final total = detail?.numEpisodes;
      return total != null && total > 0 ? total : null;
    } on Object catch (e) {
      _logger?.w('Could not read the episode count of $animeId', error: e);
      return null;
    }
  }

  /// Apply a list mutation to SQLite caches. The status MAL returned is the
  /// whole truth, so the cached detail is patched, never refetched.
  Future<void> _applyListMutation(int animeId, MyListStatus updated) async {
    try {
      await _cache.applyUserListMutation(
        animeId,
        updated,
        ApiConstants.malUserListPageSize,
        0,
      );
      await _ref.read(airingCacheProvider).updateMyListStatus(animeId, updated);
    } on Object catch (e, st) {
      _logger?.e(
        'Failed to apply list mutation to cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Apply a list removal to SQLite caches: the cached lists lose the anime
  /// and stay valid, so no list is refetched.
  Future<void> _applyListRemoval(int animeId) async {
    try {
      await _cache.applyUserListRemoval(animeId);
      await _ref.read(airingCacheProvider).updateMyListStatus(animeId, null);
    } on Object catch (e, st) {
      _logger?.e(
        'Failed to apply list removal to cache',
        error: e,
        stackTrace: st,
      );
    }
  }

  void _bumpListVersion() {
    _ref.read(animeListVersionProvider.notifier).bump();
  }

  // ---------- Stored data only ----------

  /// The MAL data already stored for an anime, if any, without any request.
  Future<Anime?> getCachedAnime(int malId) => _cache.getCachedAnime(malId);

  // ---------- Generic helpers ----------

  /// Cache-first read. SQLite is the source of truth: any cached rows are
  /// returned immediately with zero network. The network is hit only on a
  /// genuine miss (no rows / no `fetchedAt`, e.g. after an explicit
  /// refresh invalidated the key) or via an explicit `refresh*` method
  /// wired to a refresh button. There is intentionally no background
  /// revalidate on stale data.
  Future<List<T>> _swrList<T>({
    required String key,
    required Duration ttl,
    required Future<List<T>?> Function() readFresh,
    required Future<List<T>> Function() networkFetch,
    required Future<void> Function(List<T>) writeCache,
    bool Function(List<T>)? isMissingNetworkValue,
  }) {
    return _deduped<List<T>>(key, () async {
      final cached = await readFresh();
      final fetchedAt = await _cache.getFetchedAt(key);
      if (cached != null && fetchedAt != null) {
        return cached;
      }
      try {
        final fresh = await networkFetch();
        final isMissing = isMissingNetworkValue?.call(fresh) ?? false;
        if (!isMissing) {
          try {
            await writeCache(fresh);
          } on Object catch (e) {
            _logger?.w('Could not cache $key', error: e);
          }
        }
        return fresh;
      } on Object catch (e) {
        if (cached != null) return cached;
        if (e is DioException) throw _mapDioException(e);
        rethrow;
      }
    });
  }

  /// Cache-first read for T? (see [_swrList]): cached values are served
  /// from SQLite without network; only a miss triggers a fetch.
  Future<T?> _swrNullable<T>({
    required String key,
    required Duration ttl,
    required Future<T?> Function() readFresh,
    required Future<T?> Function() networkFetch,
    required Future<void> Function(T?) writeCache,
    bool Function(T?)? isMissingNetworkValue,
  }) {
    return _deduped<T?>(key, () async {
      final cached = await readFresh();
      final fetchedAt = await _cache.getFetchedAt(key);
      if (cached != null && fetchedAt != null) {
        return cached;
      }
      try {
        final fresh = await networkFetch();
        final isMissing = isMissingNetworkValue?.call(fresh) ?? false;
        if (!isMissing) {
          try {
            await writeCache(fresh);
          } on Object catch (e) {
            _logger?.w('Could not cache $key', error: e);
          }
        }
        return fresh;
      } on Object catch (e) {
        if (cached != null) return cached;
        if (e is DioException) throw _mapDioException(e);
        rethrow;
      }
    });
  }

  /// Explicit refresh, wired to a refresh gesture: fetches from the network
  /// whatever the cache holds and stores the result. A MAL failure is thrown
  /// mapped and the stored data is left as it was, so the caller keeps
  /// showing it.
  Future<T> _refresh<T>({
    required String key,
    required Future<T> Function() networkFetch,
    required Future<void> Function(T) writeCache,
  }) {
    return _deduped<T>(key, () async {
      final T fresh;
      try {
        fresh = await networkFetch();
      } on DioException catch (e) {
        throw _mapDioException(e);
      }
      try {
        await writeCache(fresh);
      } on Object catch (e) {
        _logger?.w('Could not cache $key', error: e);
      }
      return fresh;
    });
  }

  Future<T> _deduped<T>(String key, Future<T> Function() run) {
    final existing = _inFlight[key];
    if (existing != null) {
      return existing as Future<T>;
    }
    final fut = run();
    // whenComplete fires the callback whether `fut` succeeds or rejects,
    // which is what we want for cleanup. The resulting future propagates
    // any rejection from `fut`; we suppress it here since the original
    // caller already sees it through `fut`.
    fut.whenComplete(() => _inFlight.remove(key)).ignore();
    _inFlight[key] = fut;
    return fut;
  }

  ApiException _mapDioException(DioException e) {
    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError => ApiException.network(
        message: e.message ?? 'Network error',
      ),
      _ when e.response?.statusCode == 401 => const ApiException.unauthorized(),
      _ when e.response != null => ApiException.server(
        statusCode: e.response!.statusCode!,
        message: e.response?.statusMessage ?? 'Server error',
      ),
      _ => ApiException.unknown(message: e.message),
    };
  }
}

/// Provider for [AnimeRepository].
final animeRepositoryProvider = Provider<AnimeRepository>((ref) {
  return AnimeRepository(
    ref,
    ref.watch(malAnimeApiProvider),
    ref.watch(animeCacheProvider),
    ref.watch(loggerProvider),
    ref.watch(anilistApiProvider),
  );
});

/// FutureProvider family for anime detail by ID. Listens to
/// [animeListVersionProvider] so list mutations (edit score/episodes,
/// add/remove) propagate to open pages. Background cache refreshes do NOT
/// bump the version, so they never fan out to the airing schedule.
final FutureProviderFamily<AnimeDetail?, int> animeDetailProvider =
    FutureProvider.autoDispose.family<AnimeDetail?, int>((ref, animeId) {
      ref.watch(animeListVersionProvider);
      final repo = ref.watch(animeRepositoryProvider);
      return repo.getAnimeDetail(animeId);
    });

/// The MAL data already stored for an anime, if any, read with no request.
/// Listens to [animeListVersionProvider] so a list edit reaches the card.
final FutureProviderFamily<Anime?, int> cachedAnimeProvider = FutureProvider
    .autoDispose
    .family<Anime?, int>((ref, malId) {
      ref.watch(animeListVersionProvider);
      return ref.watch(animeRepositoryProvider).getCachedAnime(malId);
    });
