import 'dart:async';
import 'dart:math' show min;

import 'package:animal/core/config/env.dart';
import 'package:animal/core/constants/anilist_queries.dart';
import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/logger/app_logger.dart';
import 'package:animal/core/network/api_exception.dart';
import 'package:animal/core/network/api_health_interceptor.dart';
import 'package:animal/data/local/anilist_cache.dart';
import 'package:animal/data/models/anilist/anilist_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';

export 'package:animal/data/models/anilist/anilist_models.dart';

class AniListClient {
  AniListClient({required this.cache, Ref? ref, Logger? logger})
    : _logger = logger ?? appLogger,
      _dio = Dio(
        BaseOptions(
          baseUrl: Env.anilistBaseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          contentType: 'application/json',
          headers: {'Accept': 'application/json'},
        ),
      ) {
    if (ref != null) {
      _dio.interceptors.add(ApiHealthInterceptor(ref));
    }
  }

  final Dio _dio;

  /// The underlying [Dio] instance.
  Dio get dio => _dio;

  final AniListCache cache;
  final Logger _logger;

  static const _ttlSchedule = Duration(minutes: 15);
  static const _ttlAnimeExtra = Duration(minutes: 15);
  static const _ttlDetail = Duration(minutes: 30);
  static const _batchSize = 50;

  final Map<String, Future<dynamic>> _inFlight = <String, Future<dynamic>>{};
  final Map<int, int?> _malIds = <int, int?>{};

  // ---------- Internal: GraphQL with 429 handling ----------

  Future<dynamic> _query(
    String query, [
    Map<String, dynamic>? variables,
  ]) async {
    _logger.d('AniList: sending GraphQL query');
    try {
      final response = await _dio.post<dynamic>(
        '',
        // ignore: use_null_aware_elements
        data: <String, dynamic>{
          'query': query,
          if (variables != null) 'variables': variables,
        },
      );
      final body = response.data as Map<String, dynamic>;
      if (body['errors'] != null) {
        _logger.e('AniList errors: ${body['errors']}');
        throw const ApiException.server(
          statusCode: 0,
          message: 'AniList API error',
        );
      }
      _logger.d('AniList: query OK');
      return body['data'];
    } on DioException catch (e) {
      _logger.e('AniList DioException: ${e.message}');
      final status = e.response?.statusCode;
      if (status == 429) {
        final retryAfter = _parseRetryAfter(e.response?.headers.map);
        throw ApiException.rateLimited(
          retryAfter: retryAfter,
          message: e.message,
        );
      }
      throw ApiException.network(
        message: 'AniList connection failed: ${e.message}',
      );
    }
  }

  Duration _parseRetryAfter(Map<String, List<String>>? headers) {
    if (headers == null) return const Duration(seconds: 60);
    final values = headers['retry-after'] ?? headers['Retry-After'];
    if (values == null || values.isEmpty) return const Duration(seconds: 60);
    final seconds = int.tryParse(values.first);
    return Duration(seconds: seconds ?? 60);
  }

  // ---------- Weekly schedule ----------

  Future<Map<String, List<AniListScheduleEntry>>>
  getWeeklyAiringSchedule() async {
    final now = DateTime.now().toUtc();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final weekStart = DateTime.utc(monday.year, monday.month, monday.day);
    final weekStartSec = weekStart.millisecondsSinceEpoch ~/ 1000;
    final key = SqliteAniListCache.weeklyKey(weekStartSec);

    return _swr<Map<String, List<AniListScheduleEntry>>>(
      key: key,
      ttl: _ttlSchedule,
      readFresh: () => cache.getWeeklySchedule(weekStartSec),
      networkFetch: () => _fetchWeeklySchedule(weekStartSec),
      writeCache: (data) => cache.saveWeeklySchedule(weekStartSec, data),
    );
  }

  Future<Map<String, List<AniListScheduleEntry>>> _fetchWeeklySchedule(
    int weekStartSec,
  ) async {
    final weekEnd = weekStartSec + 7 * 24 * 60 * 60;
    final allEntries = <AniListScheduleEntry>[];
    var page = 1;
    var hasNextPage = true;
    while (hasNextPage && page <= ApiConstants.anilistWeekPageLimit) {
      final waveSize = page == 1
          ? 1
          : ApiConstants.anilistSchedulePageConcurrency;
      final lastPage = min(
        page + waveSize - 1,
        ApiConstants.anilistWeekPageLimit,
      );
      final pages = await Future.wait([
        for (var p = page; p <= lastPage; p++)
          _fetchSchedulePage(weekStartSec, weekEnd, p),
      ]);
      for (final result in pages) {
        allEntries.addAll(result.entries);
      }
      hasNextPage = pages.last.hasNextPage;
      page = lastPage + 1;
    }
    // Whole-week rule: keep EVERY entry in [weekStart, weekStart + 7d) as-is,
    // including episodes that already aired earlier this week. The week is
    // anchored on today (Monday..Sunday containing today), so days before
    // and after today are all filled. Countdown liveness is computed at
    // read time; nothing is dropped or shifted to synthetic +7d entries.
    final seen = <String>{};
    final grouped = <String, List<AniListScheduleEntry>>{
      'monday': [],
      'tuesday': [],
      'wednesday': [],
      'thursday': [],
      'friday': [],
      'saturday': [],
      'sunday': [],
    };
    for (final entry in allEntries) {
      final dedupKey = '${entry.anilistId}_${entry.episode}';
      if (seen.contains(dedupKey)) continue;
      seen.add(dedupKey);
      final day = _dayName(entry.airingAt.toUtc().weekday);
      if (grouped.containsKey(day)) grouped[day]!.add(entry);
    }
    for (final entry in grouped.entries) {
      entry.value.sort((a, b) => a.airingAt.compareTo(b.airingAt));
    }
    return grouped;
  }

  Future<({List<AniListScheduleEntry> entries, bool hasNextPage})>
  _fetchSchedulePage(int weekStartSec, int weekEnd, int page) async {
    final data = await _query(AniListQueries.airingSchedule, {
      'startAt': weekStartSec,
      'endAt': weekEnd,
      'page': page,
    }) as Map<String, dynamic>;
    final pageData = data['Page'] as Map<String, dynamic>;
    final pageInfo = pageData['pageInfo'] as Map<String, dynamic>;
    final entries = <AniListScheduleEntry>[];
    for (final s in pageData['airingSchedules'] as List<dynamic>) {
      final parsed = _parseScheduleEntry(s as Map<String, dynamic>);
      if (parsed != null) entries.add(parsed);
    }
    return (
      entries: entries,
      hasNextPage: pageInfo['hasNextPage'] as bool? ?? false,
    );
  }

  String _dayName(int weekday) {
    return switch (weekday) {
      1 => 'monday',
      2 => 'tuesday',
      3 => 'wednesday',
      4 => 'thursday',
      5 => 'friday',
      6 => 'saturday',
      7 => 'sunday',
      _ => 'monday',
    };
  }

  AniListScheduleEntry? _parseScheduleEntry(Map<String, dynamic> schedule) {
    final media = schedule['media'] as Map<String, dynamic>;
    final title = media['title'] as Map<String, dynamic>;
    final cover = media['coverImage'] as Map<String, dynamic>?;
    final airingAt = schedule['airingAt'] as int;
    final airingDate = DateTime.fromMillisecondsSinceEpoch(
      airingAt * 1000,
      isUtc: true,
    );
    final genres =
        (media['genres'] as List<dynamic>?)?.map((g) => g as String).toList() ??
        [];
    // Keep the schedule entry exactly as aired: never rewrite airingAt with
    // nextAiringEpisode (that would move the entry to another day). The
    // next-episode fields are stored separately for the detail page.
    final airingEpisode = schedule['episode'] as int?;
    final airingTimeUntil = schedule['timeUntilAiring'] as int?;
    DateTime? parsedNextAt;
    int? parsedNextEp;
    int? parsedNextUntil;
    final nextRaw = media['nextAiringEpisode'] as Map<String, dynamic>?;
    if (nextRaw != null) {
      final nextAiringAt = nextRaw['airingAt'] as int?;
      final nextEpisode = nextRaw['episode'] as int?;
      final nextTimeUntil = nextRaw['timeUntilAiring'] as int?;
      if (nextAiringAt != null && nextEpisode != null) {
        parsedNextAt = DateTime.fromMillisecondsSinceEpoch(
          nextAiringAt * 1000,
          isUtc: true,
        );
        parsedNextEp = nextEpisode;
        parsedNextUntil = nextTimeUntil;
      }
    }
    return AniListScheduleEntry(
      anilistId: media['id'] as int,
      malId: media['idMal'] as int?,
      title: title['romaji'] as String,
      titleEnglish: title['english'] as String?,
      titleNative: title['native'] as String?,
      imageUrl: cover?['medium'] as String?,
      imageUrlLarge: cover?['large'] as String?,
      status: media['status'] as String?,
      episodes: media['episodes'] as int?,
      meanScore: (media['meanScore'] as num?)?.toDouble(),
      genres: genres,
      format: media['format'] as String?,
      description: media['description'] as String?,
      airingAt: airingDate,
      episode: airingEpisode,
      timeUntilAiring: airingTimeUntil,
      nextAiringAt: parsedNextAt,
      nextEpisode: parsedNextEp,
      nextTimeUntilAiring: parsedNextUntil,
    );
  }

  /// The status and next episode AniList reports right now for each of
  /// [malIds] it knows, in one request per 50 ids. A null `next` means no
  /// episode is scheduled.
  Future<Map<int, ({String? status, AniListNextAiring? next})>> getNextAirings(
    List<int> malIds,
  ) async {
    final result = <int, ({String? status, AniListNextAiring? next})>{};
    for (var i = 0; i < malIds.length; i += _batchSize) {
      final ids = malIds.sublist(i, min(i + _batchSize, malIds.length));
      final data = await _query(AniListQueries.nextAiringBatch, {
        'ids': ids,
      }) as Map<String, dynamic>;
      final media = (data['Page'] as Map<String, dynamic>)['media'];
      for (final raw in media as List<dynamic>) {
        final item = raw as Map<String, dynamic>;
        final malId = item['idMal'] as int?;
        if (malId == null) continue;
        final nextRaw = item['nextAiringEpisode'] as Map<String, dynamic>?;
        result[malId] = (
          status: item['status'] as String?,
          next: nextRaw == null
              ? null
              : AniListNextAiring(
                  airingAt: DateTime.fromMillisecondsSinceEpoch(
                    (nextRaw['airingAt'] as int) * 1000,
                    isUtc: true,
                  ),
                  episode: nextRaw['episode'] as int,
                  timeUntilAiring: nextRaw['timeUntilAiring'] as int,
                ),
        );
      }
    }
    return result;
  }

  /// The status and the next episodes AniList has scheduled for each of
  /// [malIds] it knows (up to four each), in one request per 50 ids.
  Future<Map<int, ({String? status, List<AniListNextAiring> episodes})>>
  getUpcomingEpisodes(List<int> malIds) async {
    final result =
        <int, ({String? status, List<AniListNextAiring> episodes})>{};
    for (var i = 0; i < malIds.length; i += _batchSize) {
      final ids = malIds.sublist(i, min(i + _batchSize, malIds.length));
      final data = await _query(AniListQueries.upcomingEpisodesBatch, {
        'ids': ids,
      }) as Map<String, dynamic>;
      final media = (data['Page'] as Map<String, dynamic>)['media'];
      for (final raw in media as List<dynamic>) {
        final item = raw as Map<String, dynamic>;
        final malId = item['idMal'] as int?;
        if (malId == null) continue;
        final schedule = item['airingSchedule'] as Map<String, dynamic>?;
        final nodes = schedule?['nodes'] as List<dynamic>? ?? const [];
        result[malId] = (
          status: item['status'] as String?,
          episodes: [
            for (final node in nodes)
              AniListNextAiring(
                airingAt: DateTime.fromMillisecondsSinceEpoch(
                  ((node as Map<String, dynamic>)['airingAt'] as int) * 1000,
                  isUtc: true,
                ),
                episode: node['episode'] as int,
                timeUntilAiring: node['timeUntilAiring'] as int,
              ),
          ],
        );
      }
    }
    return result;
  }

  /// The anime AniList finds for [query], best match first, that have a MAL
  /// id. AniList takes queries MAL refuses for being too short.
  Future<List<AniListSearchHit>> searchAnime(
    String query, {
    int limit = 20,
  }) async {
    final data = await _query(AniListQueries.searchAnime, {
      'search': query,
      'perPage': limit,
    }) as Map<String, dynamic>;
    final media = (data['Page'] as Map<String, dynamic>)['media'];
    return [
      for (final raw in media as List<dynamic>)
        if ((raw as Map<String, dynamic>)['idMal'] case final int malId)
          () {
            final title = raw['title'] as Map<String, dynamic>;
            final cover = raw['coverImage'] as Map<String, dynamic>?;
            return AniListSearchHit(
              malId: malId,
              title:
                  (title['romaji'] ?? title['english'] ?? title['native'])
                      as String,
              titleEnglish: title['english'] as String?,
              titleNative: title['native'] as String?,
              imageMedium: cover?['medium'] as String?,
              imageLarge: cover?['large'] as String?,
              status: raw['status'] as String?,
              episodes: raw['episodes'] as int?,
              averageScore: (raw['averageScore'] as num?)?.toDouble(),
              format: raw['format'] as String?,
            );
          }(),
    ];
  }

  /// The MAL id of the anime with the AniList id [anilistId], or null when
  /// it has none. Ids never change, so an answer is kept for the session.
  Future<int?> getMalId(int anilistId) {
    if (_malIds.containsKey(anilistId)) return Future.value(_malIds[anilistId]);
    return _runDeduped('malId_$anilistId', () async {
      final data = await _query(AniListQueries.animeMalId, {
        'id': anilistId,
      }) as Map<String, dynamic>;
      final media = data['Media'] as Map<String, dynamic>?;
      return _malIds[anilistId] = media?['idMal'] as int?;
    });
  }

  // ---------- Anime extra ----------

  Future<AniListAnimeExtra> getAnimeExtraInfo(int malId) async {
    // Empty extras are cached too (negative cache): otherwise every
    // provider rebuild for an anime without AniList data would hit
    // the network again because `fetchedAt` was never written.
    final extra = await _swr<AniListAnimeExtra>(
      key: 'animeExtra_$malId',
      ttl: _ttlAnimeExtra,
      readFresh: () => cache.getAnimeExtra(malId),
      networkFetch: () => _fetchAnimeExtra(malId),
      writeCache: (data) => cache.saveAnimeExtra(malId, data),
    );
    final next = extra.nextAiring;
    if (next == null || next.airingAt.isAfter(DateTime.now().toUtc())) {
      return extra;
    }
    // The stored next episode has aired, so its time is no longer the answer.
    // Ask AniList once what comes after it; the saved row then points at a
    // later episode or none, so this does not repeat on the next read.
    try {
      await refreshAnimeExtra(malId);
    } on Object catch (e) {
      _logger.w('Could not refresh the aired next episode of $malId: $e');
      return extra;
    }
    return await cache.getAnimeExtra(malId) ?? extra;
  }

  Future<AniListAnimeExtra> _fetchAnimeExtra(int malId) async {
    final data = await _query(AniListQueries.animeExtra, {
      'idMal': malId,
    }) as Map<String, dynamic>;
    final media = data['Media'] as Map<String, dynamic>?;
    if (media == null) return const AniListAnimeExtra();

    final people = _parsePeople(media);

    AniListNextAiring? nextAiring;
    final nextRaw = media['nextAiringEpisode'] as Map<String, dynamic>?;
    if (nextRaw != null) {
      nextAiring = AniListNextAiring(
        airingAt: DateTime.fromMillisecondsSinceEpoch(
          (nextRaw['airingAt'] as int) * 1000,
          isUtc: true,
        ),
        episode: nextRaw['episode'] as int,
        timeUntilAiring: nextRaw['timeUntilAiring'] as int,
      );
    }

    final linksRaw = media['externalLinks'] as List<dynamic>? ?? [];
    final externalLinks = linksRaw.map((l) {
      final link = l as Map<String, dynamic>;
      return AniListExternalLink(
        id: link['id'] as int,
        url: link['url'] as String,
        site: link['site'] as String?,
        type: link['type'] as String?,
        language: link['language'] as String?,
        icon: link['icon'] as String?,
      );
    }).toList();

    return AniListAnimeExtra(
      people: people,
      nextAiring: nextAiring,
      externalLinks: externalLinks,
      studios: _parseStudios(media),
    );
  }

  AniListAnimePeople _parsePeople(Map<String, dynamic> media) {
    final charEdges =
        (media['characters'] as Map<String, dynamic>)['edges'] as List<dynamic>;
    final characters = charEdges.map((e) {
      final edge = e as Map<String, dynamic>;
      final node = edge['node'] as Map<String, dynamic>;
      final name = node['name'] as Map<String, dynamic>;
      final image = node['image'] as Map<String, dynamic>;
      final vaRaw = (edge['voiceActors'] as List<dynamic>?) ?? [];
      final vas = vaRaw.map((v) {
        final vm = v as Map<String, dynamic>;
        final vn = vm['name'] as Map<String, dynamic>;
        final vi = vm['image'] as Map<String, dynamic>;
        return AniListVoiceActor(
          id: vm['id'] as int,
          name: vn['full'] as String,
          nativeName: vn['native'] as String?,
          imageUrl: vi['medium'] as String?,
          language: vm['language'] as String?,
        );
      }).toList();
      return AniListCharacter(
        id: node['id'] as int,
        name: name['full'] as String,
        nativeName: name['native'] as String?,
        imageUrl: image['medium'] as String?,
        role: edge['role'] as String?,
        voiceActors: vas,
      );
    }).toList();

    final staffEdges =
        (media['staff'] as Map<String, dynamic>)['edges'] as List<dynamic>;
    final staff = staffEdges.map((e) {
      final edge = e as Map<String, dynamic>;
      final node = edge['node'] as Map<String, dynamic>;
      final name = node['name'] as Map<String, dynamic>;
      final image = node['image'] as Map<String, dynamic>;
      return AniListStaff(
        id: node['id'] as int,
        name: name['full'] as String,
        nativeName: name['native'] as String?,
        imageUrl: image['medium'] as String?,
        role: edge['role'] as String?,
      );
    }).toList();

    return AniListAnimePeople(characters: characters, staff: staff);
  }

  List<AniListStudio> _parseStudios(Map<String, dynamic> media) {
    final studiosData = media['studios'] as Map<String, dynamic>?;
    if (studiosData == null) return [];
    final edges = studiosData['edges'] as List<dynamic>? ?? [];
    return edges.map((e) {
      final edge = e as Map<String, dynamic>;
      final node = edge['node'] as Map<String, dynamic>;
      return AniListStudio(
        id: node['id'] as int,
        name: node['name'] as String,
        isAnimationStudio: node['isAnimationStudio'] as bool? ?? false,
        siteUrl: node['siteUrl'] as String?,
        isMain: edge['isMain'] as bool? ?? false,
      );
    }).toList();
  }

  // ---------- Character ----------

  Future<AniListCharacterDetail> getCharacterDetail(int id) {
    return _swr<AniListCharacterDetail>(
      key: 'character_$id',
      ttl: _ttlDetail,
      readFresh: () => cache.getCharacter(id),
      networkFetch: () => _fetchCharacter(id),
      writeCache: (d) => cache.saveCharacter(d),
    );
  }

  Future<AniListCharacterDetail> _fetchCharacter(int id) async {
    final data = await _query(AniListQueries.characterDetail, {
      'id': id,
      'perPage': worksPageSize,
    }) as Map<String, dynamic>;
    final c = data['Character'] as Map<String, dynamic>;
    final name = c['name'] as Map<String, dynamic>;
    final image = c['image'] as Map<String, dynamic>;
    final dob = c['dateOfBirth'] as Map<String, dynamic>?;
    final connection = c['media'] as Map<String, dynamic>;
    final media = _parseWorks(
      connection['edges'] as List<dynamic>,
      roleKey: 'characterRole',
    );

    return AniListCharacterDetail(
      id: c['id'] as int,
      name: name['full'] as String,
      nativeName: name['native'] as String?,
      imageUrl: image['large'] as String?,
      description: c['description'] as String?,
      birthYear: dob?['year'] as int?,
      birthMonth: dob?['month'] as int?,
      birthDay: dob?['day'] as int?,
      age: c['age'] as String?,
      gender: c['gender'] as String?,
      mediaAppearances: media,
      worksCursor: _firstPageCursor(connection, media.length),
    );
  }

  // ---------- Staff ----------

  Future<AniListStaffDetail> getStaffDetail(int id) {
    return _swr<AniListStaffDetail>(
      key: 'staff_$id',
      ttl: _ttlDetail,
      readFresh: () => cache.getStaff(id),
      networkFetch: () => _fetchStaff(id),
      writeCache: (d) => cache.saveStaff(d),
    );
  }

  Future<AniListStaffDetail> _fetchStaff(int id) async {
    final data = await _query(AniListQueries.staffDetail, {
      'id': id,
      'perPage': worksPageSize,
    }) as Map<String, dynamic>;
    final s = data['Staff'] as Map<String, dynamic>;
    final name = s['name'] as Map<String, dynamic>;
    final image = s['image'] as Map<String, dynamic>;
    final dob = s['dateOfBirth'] as Map<String, dynamic>?;
    final dod = s['dateOfDeath'] as Map<String, dynamic>?;
    final connection = s['staffMedia'] as Map<String, dynamic>;
    final works = _parseWorks(
      connection['edges'] as List<dynamic>,
      roleKey: 'staffRole',
    );

    return AniListStaffDetail(
      id: s['id'] as int,
      name: name['full'] as String,
      nativeName: name['native'] as String?,
      imageUrl: image['large'] as String?,
      description: s['description'] as String?,
      gender: s['gender'] as String?,
      birthYear: dob?['year'] as int?,
      birthMonth: dob?['month'] as int?,
      birthDay: dob?['day'] as int?,
      deathYear: dod?['year'] as int?,
      deathMonth: dod?['month'] as int?,
      deathDay: dod?['day'] as int?,
      age: s['age'] as int?,
      yearsActive: (s['yearsActive'] as List<dynamic>?)?.cast<int>(),
      homeTown: s['homeTown'] as String?,
      occupations: (s['primaryOccupations'] as List<dynamic>?)?.cast<String>(),
      mediaWorks: works,
      worksCursor: _firstPageCursor(connection, works.length),
    );
  }

  // ---------- Studio ----------

  Future<AniListStudioDetail> getStudioDetail(int id) {
    return _swr<AniListStudioDetail>(
      key: 'studio_$id',
      ttl: _ttlDetail,
      readFresh: () => cache.getStudio(id),
      networkFetch: () => _fetchStudio(id),
      writeCache: (d) => cache.saveStudio(d),
    );
  }

  Future<AniListStudioDetail> _fetchStudio(int id) async {
    final data = await _query(AniListQueries.studioDetail, {
      'id': id,
      'perPage': worksPageSize,
    }) as Map<String, dynamic>;
    final s = data['Studio'] as Map<String, dynamic>;

    final connection = s['media'] as Map<String, dynamic>;
    final media = _parseWorks(connection['edges'] as List<dynamic>);

    return AniListStudioDetail(
      id: s['id'] as int,
      name: s['name'] as String,
      isAnimationStudio: s['isAnimationStudio'] as bool? ?? false,
      siteUrl: s['siteUrl'] as String?,
      favourites: s['favourites'] as int?,
      mediaWorks: media,
      worksCursor: _firstPageCursor(connection, media.length),
    );
  }

  // ---------- Works lists (infinite scroll) ----------

  /// How many works one page holds: the most AniList serves per request. The
  /// three detail queries ask for the same size, so page 2 starts where the
  /// detail stopped.
  static const worksPageSize = 50;

  /// Where a works list stands after the detail query's first page. A server
  /// that leaves out `pageInfo` is judged by whether the page came back full.
  static AniListWorksCursor _firstPageCursor(
    Map<String, dynamic> connection,
    int count,
  ) {
    final info = connection['pageInfo'] as Map<String, dynamic>?;
    return AniListWorksCursor(
      hasMore: info?['hasNextPage'] as bool? ?? count >= worksPageSize,
    );
  }

  final Map<String, ({DateTime at, AniListWorksPage page})> _worksPages = {};

  static List<AniListMediaAppearance> _parseWorks(
    List<dynamic> edges, {
    String? roleKey,
  }) {
    final seen = <int>{};
    return edges
        .map((e) {
          final edge = e as Map<String, dynamic>;
          final node = edge['node'] as Map<String, dynamic>;
          final title = node['title'] as Map<String, dynamic>;
          final cover = node['coverImage'] as Map<String, dynamic>;
          return AniListMediaAppearance(
            anilistId: node['id'] as int,
            malId: node['idMal'] as int?,
            title: title['romaji'] as String,
            titleEnglish: title['english'] as String?,
            titleNative: title['native'] as String?,
            imageUrl: cover['medium'] as String?,
            type: node['type'] as String?,
            format: node['format'] as String?,
            episodes: node['episodes'] as int?,
            status: node['status'] as String?,
            meanScore: (node['meanScore'] as num?)?.toDouble(),
            role: roleKey == null ? null : edge[roleKey] as String?,
          );
        })
        .where((m) => seen.add(m.anilistId))
        .toList();
  }

  /// One page (1-based) of the works of a character, staff member or studio.
  ///
  /// Pages are kept in memory for the detail TTL, so scrolling back and forth
  /// or reopening the page never repeats a request, and a page that is already
  /// being fetched is shared rather than requested twice. A failed request is
  /// not remembered.
  Future<AniListWorksPage> getWorksPage(
    AniListWorksSource source,
    int id,
    int page,
  ) {
    final key = '${source.name}_works_${id}_$page';
    final hit = _worksPages[key];
    if (hit != null && DateTime.now().difference(hit.at) < _ttlDetail) {
      return Future.value(hit.page);
    }
    return _runDeduped(key, () async {
      final (query, root, field, roleKey) = switch (source) {
        AniListWorksSource.character => (
          AniListQueries.characterWorksPage,
          'Character',
          'media',
          'characterRole',
        ),
        AniListWorksSource.staff => (
          AniListQueries.staffWorksPage,
          'Staff',
          'staffMedia',
          'staffRole',
        ),
        AniListWorksSource.studio => (
          AniListQueries.studioWorksPage,
          'Studio',
          'media',
          null,
        ),
      };
      final data = await _query(query, {
        'id': id,
        'page': page,
        'perPage': worksPageSize,
      }) as Map<String, dynamic>;
      final connection =
          (data[root] as Map<String, dynamic>)[field] as Map<String, dynamic>;
      final info = connection['pageInfo'] as Map<String, dynamic>?;
      final result = AniListWorksPage(
        items: _parseWorks(
          connection['edges'] as List<dynamic>,
          roleKey: roleKey,
        ),
        hasNextPage: info?['hasNextPage'] as bool? ?? false,
        total: info?['total'] as int?,
      );
      _worksPages[key] = (at: DateTime.now(), page: result);
      await _storeWorksPage(source, id, page, result);
      return result;
    });
  }

  /// Appends a fetched page to the stored list so the next visit starts from
  /// SQLite. Storage trouble must never fail a page that was fetched fine.
  Future<void> _storeWorksPage(
    AniListWorksSource source,
    int id,
    int pageNumber,
    AniListWorksPage page,
  ) async {
    try {
      await cache.appendWorks(source, id, pageNumber, page);
    } on Object catch (e) {
      _logger.w('Could not store works page $pageNumber of $source $id: $e');
    }
  }

  // ---------- Force refresh (bypass TTL, merge into cache) ----------

  Future<T> _runDeduped<T>(String key, Future<T> Function() run) {
    final existing = _inFlight[key];
    if (existing != null) return existing as Future<T>;
    final fut = run();
    fut.whenComplete(() => _inFlight.remove(key)).ignore();
    _inFlight[key] = fut;
    return fut;
  }

  /// Force-fetches the AniList extra for [malId] and merges it into the
  /// cache (partial responses never wipe existing sections). Throws on
  /// network failure; cached data remains intact.
  Future<AniListAnimeExtra> refreshAnimeExtra(int malId) {
    return _runDeduped('animeExtra_$malId', () async {
      final extra = await _fetchAnimeExtra(malId);
      // Always save (merge-on-save keeps existing sections): skipping the
      // save would leave `fetchedAt` empty and cause a network fetch on
      // every provider rebuild for anime without AniList data.
      await cache.saveAnimeExtra(malId, extra);
      return extra;
    });
  }

  /// Force-fetches the weekly schedule from the network and saves it.
  Future<Map<String, List<AniListScheduleEntry>>> refreshWeeklySchedule() {
    final now = DateTime.now().toUtc();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final weekStart = DateTime.utc(monday.year, monday.month, monday.day);
    final weekStartSec = weekStart.millisecondsSinceEpoch ~/ 1000;
    return _runDeduped(SqliteAniListCache.weeklyKey(weekStartSec), () async {
      final data = await _fetchWeeklySchedule(weekStartSec);
      final total = data.values.fold<int>(0, (s, l) => s + l.length);
      if (total > 0) {
        await cache.saveWeeklySchedule(weekStartSec, data);
      } else {
        _logger.w('AniList refresh returned empty — keeping cached schedule');
      }
      return data;
    });
  }

  // ---------- Cache-first helper ----------

  /// SQLite is the source of truth: any cached rows are returned with zero
  /// network. The network is hit only on a genuine miss or via an explicit
  /// `refresh*` method wired to a refresh button. No background revalidate.

  Future<T> _swr<T>({
    required String key,
    required Duration ttl,
    required Future<T?> Function() readFresh,
    required Future<T> Function() networkFetch,
    required Future<void> Function(T) writeCache,
    bool Function(T)? isMissingNetworkValue,
  }) {
    final existing = _inFlight[key];
    if (existing != null) return existing as Future<T>;
    final fut = _doSwr(
      key: key,
      ttl: ttl,
      readFresh: readFresh,
      networkFetch: networkFetch,
      writeCache: writeCache,
      isMissingNetworkValue: isMissingNetworkValue,
    );
    fut.whenComplete(() {
      _inFlight.remove(key);
    }).ignore();
    _inFlight[key] = fut;
    return fut;
  }

  Future<T> _doSwr<T>({
    required String key,
    required Duration ttl,
    required Future<T?> Function() readFresh,
    required Future<T> Function() networkFetch,
    required Future<void> Function(T) writeCache,
    bool Function(T)? isMissingNetworkValue,
  }) async {
    final cached = await readFresh();
    final fetchedAt = await cache.getFetchedAt(key);
    if (cached != null && fetchedAt != null) {
      return cached as T;
    }
    try {
      final fresh = await networkFetch();
      if (isMissingNetworkValue == null || !isMissingNetworkValue(fresh)) {
        try {
          await writeCache(fresh);
        } on Object catch (e) {
          _logger.w('Could not cache $key: $e');
        }
      }
      return fresh;
    } on Object {
      if (cached != null) return cached as T;
      rethrow;
    }
  }
}
