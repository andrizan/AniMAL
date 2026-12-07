import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/shared/providers/airing_entry.dart';
import 'package:animal/shared/providers/anime_list_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Anime _anime(
  int id,
  String title, {
  double? mean,
  int? episodes,
  String? status,
  int? myScore,
  String? updatedAt,
}) => Anime(
  id: id,
  title: title,
  mean: mean,
  numEpisodes: episodes,
  status: status,
  myListStatus: myScore == null && updatedAt == null
      ? null
      : MyListStatus(
          status: WatchStatus.watching,
          score: myScore,
          updatedAt: updatedAt,
        ),
);

AiringEntry _airing(int malId, Duration fromNow) => AiringEntry(
  anilistId: malId,
  malId: malId,
  title: 'T$malId',
  airingAt: DateTime.now().toUtc().add(fromNow),
  episode: 1,
  timeUntilAiring: fromNow.inSeconds,
);

void main() {
  final library = [
    _anime(1, 'bleach', mean: 8.1, episodes: 366, status: 'finished_airing'),
    _anime(
      2,
      'Attack on Titan',
      mean: 9,
      episodes: 87,
      status: 'finished_airing',
    ),
    _anime(
      3,
      'Chainsaw Man',
      mean: 8.6,
      episodes: 12,
      status: 'currently_airing',
    ),
    _anime(4, 'Dandadan', episodes: 24, status: 'currently_airing'),
    _anime(5, 'Eden', status: 'not_yet_aired'),
  ];

  Future<SortedUserAnimeList> run({
    ListSort sortBy = ListSort.name,
    bool ascending = true,
    AiringFilter filter = AiringFilter.all,
    Map<int, AiringEntry> airing = const {},
    List<Anime>? items,
  }) async {
    final container = ProviderContainer(
      overrides: [
        userAnimeListProvider(WatchStatus.watching)
            .overrideWith((ref) async => items ?? library),
        airingByMalIdProvider.overrideWith((ref) async => airing),
      ],
    );
    addTearDown(container.dispose);
    return await container.read(
      sortedUserAnimeListProvider((
        status: WatchStatus.watching,
        sortBy: sortBy,
        ascending: ascending,
        airingFilter: filter,
      )).future,
    );
  }

  List<int> ids(SortedUserAnimeList r) => r.anime.map((a) => a.id).toList();

  group('sort by name', () {
    test('is case-insensitive and ascending by default', () async {
      expect(ids(await run()), [2, 1, 3, 4, 5]);
    });

    test('can be reversed', () async {
      expect(ids(await run(ascending: false)), [5, 4, 3, 1, 2]);
    });
  });

  group('sort by score', () {
    test('ranks higher scores last when ascending, unrated as zero', () async {
      expect(ids(await run(sortBy: ListSort.score)).take(2), [4, 5]);
      expect(ids(await run(sortBy: ListSort.score)).last, 2);
    });

    test('puts the best scores first when descending', () async {
      expect(ids(await run(sortBy: ListSort.score, ascending: false)).take(3), [
        2,
        3,
        1,
      ]);
    });
  });

  group('sort by episodes', () {
    test('orders by episode count with unknown counts as zero', () async {
      expect(ids(await run(sortBy: ListSort.episodes)), [5, 3, 4, 2, 1]);
    });

    test('can be reversed', () async {
      expect(ids(await run(sortBy: ListSort.episodes, ascending: false)), [
        1,
        2,
        4,
        3,
        5,
      ]);
    });
  });

  group('sort by airing', () {
    final airing = {
      3: _airing(3, const Duration(hours: 30)),
      4: _airing(4, const Duration(hours: 2)),
    };

    test(
      'shows the soonest episode first and unscheduled anime last',
      () async {
        final result = await run(sortBy: ListSort.airing, airing: airing);

        expect(ids(result).take(2), [4, 3]);
        expect(ids(result).skip(2).toSet(), {1, 2, 5});
      },
    );

    test('keeps unscheduled anime last even when descending', () async {
      final result = await run(
        sortBy: ListSort.airing,
        ascending: false,
        airing: airing,
      );

      expect(ids(result).take(2), [3, 4]);
      expect(ids(result).skip(2).toSet(), {1, 2, 5});
    });

    test('hands the airing map back for the cards', () async {
      final result = await run(sortBy: ListSort.airing, airing: airing);

      expect(result.airingMap.keys.toSet(), {3, 4});
    });
  });

  group('sort by my score', () {
    final rated = [
      _anime(1, 'Bleach', myScore: 7),
      _anime(2, 'Attack on Titan', myScore: 10),
      _anime(3, 'Chainsaw Man', myScore: 7),
      _anime(4, 'Dandadan', myScore: 0),
      _anime(5, 'Eden'),
      _anime(6, 'Frieren', myScore: 9),
    ];

    test('puts the lowest own score first when ascending', () async {
      final result = await run(sortBy: ListSort.myScore, items: rated);

      expect(ids(result).take(4), [1, 3, 6, 2]);
    });

    test('puts the highest own score first when descending', () async {
      final result = await run(
        sortBy: ListSort.myScore,
        ascending: false,
        items: rated,
      );

      expect(ids(result).take(4), [2, 6, 1, 3]);
    });

    test('keeps unscored titles last in both directions', () async {
      for (final ascending in [true, false]) {
        final result = await run(
          sortBy: ListSort.myScore,
          ascending: ascending,
          items: rated,
        );

        expect(ids(result).skip(4), [4, 5], reason: 'ascending: $ascending');
      }
    });

    test('reads the own score, never the MAL mean', () async {
      final result = await run(
        sortBy: ListSort.myScore,
        ascending: false,
        items: [
          _anime(1, 'A', mean: 9.5, myScore: 5),
          _anime(2, 'B', mean: 6, myScore: 8),
        ],
      );

      expect(ids(result), [2, 1]);
    });

    test('orders equal scores by title in both directions', () async {
      for (final ascending in [true, false]) {
        final result = await run(
          sortBy: ListSort.myScore,
          ascending: ascending,
          items: [
            _anime(1, 'Zeta', myScore: 8),
            _anime(2, 'alpha', myScore: 8),
            _anime(3, 'Mid', myScore: 8),
          ],
        );

        expect(ids(result), [2, 3, 1], reason: 'ascending: $ascending');
      }
    });
  });

  group('sort by updated', () {
    final touched = [
      _anime(1, 'Bleach', updatedAt: '2024-03-01T10:00:00+00:00'),
      _anime(2, 'Attack on Titan', updatedAt: '2025-06-15T08:30:00+00:00'),
      _anime(3, 'Chainsaw Man', myScore: 8),
      _anime(4, 'Dandadan', updatedAt: '2023-01-20T23:59:59+00:00'),
      _anime(5, 'Eden', updatedAt: 'not a date'),
      _anime(6, 'Frieren', updatedAt: '2025-06-15T10:30:00+01:00'),
    ];

    test('puts the oldest edit first when ascending', () async {
      final result = await run(sortBy: ListSort.updated, items: touched);

      expect(ids(result).take(4), [4, 1, 2, 6]);
    });

    test('puts the most recent edit first when descending', () async {
      final result = await run(
        sortBy: ListSort.updated,
        ascending: false,
        items: touched,
      );

      expect(ids(result).take(4), [6, 2, 1, 4]);
    });

    test(
      'keeps entries without a usable date last in both directions',
      () async {
        for (final ascending in [true, false]) {
          final result = await run(
            sortBy: ListSort.updated,
            ascending: ascending,
            items: touched,
          );

          expect(ids(result).skip(4), [3, 5], reason: 'ascending: $ascending');
        }
      },
    );

    test('compares moments in time, not the text of the date', () async {
      final result = await run(
        sortBy: ListSort.updated,
        items: [
          _anime(1, 'A', updatedAt: '2025-01-01T10:00:00+05:00'),
          _anime(2, 'B', updatedAt: '2025-01-01T08:00:00+00:00'),
        ],
      );

      expect(ids(result), [1, 2]);
    });
  });

  test('titles break the tie of any sort, whatever the direction', () async {
    final tied = [
      _anime(1, 'Zeta', episodes: 12),
      _anime(2, 'alpha', episodes: 12),
      _anime(3, 'Mid', episodes: 12),
    ];

    for (final ascending in [true, false]) {
      final result = await run(
        sortBy: ListSort.episodes,
        ascending: ascending,
        items: tied,
      );

      expect(ids(result), [2, 3, 1], reason: 'ascending: $ascending');
    }
  });

  group('airing filter', () {
    test('all keeps everything', () async {
      expect((await run()).anime, hasLength(5));
    });

    test('airing keeps only currently airing shows', () async {
      expect(ids(await run(filter: AiringFilter.airing)).toSet(), {3, 4});
    });

    test('finished keeps only finished shows', () async {
      expect(ids(await run(filter: AiringFilter.finished)).toSet(), {1, 2});
    });

    test('upcoming keeps only unreleased shows', () async {
      expect(ids(await run(filter: AiringFilter.upcoming)), [5]);
    });

    test('filters first, then sorts the remainder', () async {
      final result = await run(
        filter: AiringFilter.finished,
        sortBy: ListSort.score,
        ascending: false,
      );

      expect(ids(result), [2, 1]);
    });
  });

  test('sorting never reorders the source list', () async {
    final source = List<Anime>.of(library);

    await run(sortBy: ListSort.score, items: source);

    expect(source.map((a) => a.id), library.map((a) => a.id));
  });

  test('an empty list stays empty', () async {
    expect((await run(items: const [])).anime, isEmpty);
  });

  group('stored sort', () {
    test('keeps the meaning of every value saved before My score', () {
      expect(ListSort.fromStored(0), ListSort.name);
      expect(ListSort.fromStored(1), ListSort.score);
      expect(ListSort.fromStored(2), ListSort.episodes);
      expect(ListSort.fromStored(3), ListSort.airing);
    });

    test('reads the new options by their index', () {
      expect(ListSort.fromStored(4), ListSort.myScore);
      expect(ListSort.fromStored(5), ListSort.updated);
      for (final sort in ListSort.values) {
        expect(ListSort.fromStored(sort.index), sort);
      }
    });

    test('falls back to Title for anything unknown', () {
      for (final unknown in [null, -1, 6, 99, '2', 1.5, true]) {
        expect(ListSort.fromStored(unknown), ListSort.name, reason: '$unknown');
      }
    });
  });

  test('enum labels are shown to the user', () {
    expect(ListSort.values.map((s) => s.label), [
      'Title',
      'Score',
      'Episodes',
      'Airing',
      'My score',
      'Updated',
    ]);
    expect(AiringFilter.values.map((f) => f.label), [
      'All airing',
      'Airing',
      'Finished',
      'Upcoming',
    ]);
  });
}
