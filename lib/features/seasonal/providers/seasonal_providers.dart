import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/season.dart';
import 'package:animal/shared/providers/anime_providers.dart'
    show animeListVersionProvider, animeRepositoryProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Parameters for [animeScheduleProvider] and [groupedSeasonalAnimeProvider].
typedef ScheduleParams = ({int year, Season season});

/// Result of [groupedSeasonalAnimeProvider].
typedef GroupedSeasonalAnime = ({
  Map<String, List<Anime>> grouped,
  List<Anime> noBroadcast,
});

const _weekDays = <String>[
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

GroupedSeasonalAnime _groupAnimeByDay(List<Anime> animeList) {
  final grouped = <String, List<Anime>>{};
  for (final day in _weekDays) {
    grouped[day] = [];
  }
  final noBroadcast = <Anime>[];

  for (final anime in animeList) {
    final day = anime.broadcast?.dayOfWeek;
    if (day != null && grouped.containsKey(day)) {
      grouped[day]!.add(anime);
    } else {
      noBroadcast.add(anime);
    }
  }

  for (final entry in grouped.entries) {
    entry.value.sort((a, b) {
      final at = a.broadcast?.startTime ?? '';
      final bt = b.broadcast?.startTime ?? '';
      return at.compareTo(bt);
    });
  }

  return (grouped: grouped, noBroadcast: noBroadcast);
}

/// Fetches the seasonal anime schedule for a given year / season.
///
/// Each [Anime] in the result carries its broadcast info so the
/// UI can group entries by day of the week.
final FutureProviderFamily<List<Anime>, ScheduleParams> animeScheduleProvider =
    FutureProvider.family<List<Anime>, ScheduleParams>((ref, params) {
      ref.watch(animeListVersionProvider);
      final repo = ref.watch(animeRepositoryProvider);
      return repo.getSeasonalAnime(year: params.year, season: params.season);
    });

/// Fetches upcoming anime that have no start date yet.
final undatedAnimeProvider = FutureProvider<List<Anime>>((ref) {
  ref.watch(animeListVersionProvider);
  final repo = ref.watch(animeRepositoryProvider);
  return repo.getUndatedUpcomingAnime();
});

/// Fetches a season again from MAL, stores it and re-reads it. Throws when
/// MAL fails; the stored season stays as it was.
final refreshSeasonalAnimeProvider =
    Provider<Future<void> Function(ScheduleParams)>((ref) {
      return (params) async {
        await ref
            .read(animeRepositoryProvider)
            .refreshSeasonalAnime(year: params.year, season: params.season);
        ref.invalidate(animeScheduleProvider(params));
      };
    });

/// The same for the upcoming anime without a start date.
final refreshUndatedAnimeProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    await ref.read(animeRepositoryProvider).refreshUndatedUpcomingAnime();
    ref.invalidate(undatedAnimeProvider);
  };
});

/// Fetches and groups the seasonal anime schedule by broadcast day.
final FutureProviderFamily<GroupedSeasonalAnime, ScheduleParams>
groupedSeasonalAnimeProvider =
    FutureProvider.family<GroupedSeasonalAnime, ScheduleParams>((
      ref,
      params,
    ) async {
      final animeList = await ref.watch(animeScheduleProvider(params).future);
      if (animeList.isEmpty) {
        final now = DateTime.now();
        final curSeason = Season.fromDate(now);
        final curYear = now.year;
        if (params.season == curSeason && params.year == curYear) {
          final prevSeason = switch (curSeason) {
            Season.winter => Season.fall,
            Season.spring => Season.winter,
            Season.summer => Season.spring,
            Season.fall => Season.summer,
          };
          final prevYear = curSeason == Season.winter ? curYear - 1 : curYear;
          try {
            final fallback = await ref.watch(
              animeScheduleProvider((year: prevYear, season: prevSeason))
                  .future,
            );
            if (fallback.isNotEmpty) return _groupAnimeByDay(fallback);
          } on Object catch (_) {}
        }
      }
      return _groupAnimeByDay(animeList);
    });
