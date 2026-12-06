import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/profile/domain/entities/year_recap.dart';
import 'package:animal/features/profile/domain/usecases/get_year_recap.dart';
import 'package:flutter_test/flutter_test.dart';

String _at(int year, int month, [int day = 15]) =>
    DateTime(year, month, day, 12).toUtc().toIso8601String();

Anime _anime(
  int id, {
  String? updatedAt,
  WatchStatus status = WatchStatus.completed,
  int? score,
  int? episodes,
  double? mean,
  String? title,
  List<String> genres = const [],
  String? picture,
  bool withStatus = true,
}) => Anime(
  id: id,
  title: title ?? 'Anime $id',
  mean: mean,
  numEpisodes: episodes,
  mainPicture: picture == null ? null : MainPicture(medium: picture),
  genres: [
    for (var i = 0; i < genres.length; i++) Genre(id: i, name: genres[i]),
  ],
  myListStatus: withStatus
      ? MyListStatus(status: status, score: score, updatedAt: updatedAt)
      : null,
);

void main() {
  const useCase = GetYearRecap();

  YearRecap recap(List<Anime> list, {int year = 2026}) =>
      useCase(list, year: year);

  group('years', () {
    test('an empty list has no year with activity', () {
      expect(useCase.years(const []), isEmpty);
    });

    test('lists each year with a last update once, latest first', () {
      final years = useCase.years([
        _anime(1, updatedAt: _at(2024, 3)),
        _anime(2, updatedAt: _at(2026, 1)),
        _anime(3, updatedAt: _at(2026, 12)),
        _anime(4, updatedAt: _at(2025, 6)),
      ]);

      expect(years, [2026, 2025, 2024]);
    });

    test('titles without a readable update date add no year', () {
      final years = useCase.years([
        _anime(1),
        _anime(2, updatedAt: 'garbage'),
        _anime(3, withStatus: false),
        _anime(4, updatedAt: ''),
      ]);

      expect(years, isEmpty);
    });

    test('a year is read in local time', () {
      final lateNewYearsEve = DateTime(2026, 12, 31, 23, 30);
      final earlyNewYear = DateTime(2027, 1, 1, 0, 30);

      final years = useCase.years([
        _anime(1, updatedAt: lateNewYearsEve.toUtc().toIso8601String()),
        _anime(2, updatedAt: earlyNewYear.toUtc().toIso8601String()),
      ]);

      expect(years, [2027, 2026]);
    });
  });

  group('defaultYear', () {
    test('is null without any year', () {
      expect(useCase.defaultYear(const []), isNull);
    });

    test('is the current year when it has activity', () {
      expect(
        useCase.defaultYear([2027, 2026, 2024], now: DateTime(2026, 5)),
        2026,
      );
    });

    test('is the latest year when the current one has none', () {
      expect(useCase.defaultYear([2025, 2023], now: DateTime(2026, 5)), 2025);
    });

    test('is the current year at the first instant of it', () {
      expect(useCase.defaultYear([2026, 2025], now: DateTime(2026)), 2026);
    });
  });

  group('an empty year', () {
    test('has zeros and nothing to rank', () {
      final empty = recap(const []);

      expect(empty.year, 2026);
      expect(empty.isEmpty, isTrue);
      expect(empty.titlesUpdated, 0);
      expect(empty.titlesCompleted, 0);
      expect(empty.episodesFinished, 0);
      expect(empty.meanScore, isNull);
      expect(empty.topGenres, isEmpty);
      expect(empty.busiestMonth, isNull);
      expect(empty.topRated, isEmpty);
    });

    test('is what a year without matching updates gives', () {
      final empty = recap([_anime(1, updatedAt: _at(2025, 5), score: 9)]);

      expect(empty.isEmpty, isTrue);
      expect(empty.topRated, isEmpty);
    });
  });

  group('counts', () {
    test('titles updated counts every status, completed only the finished', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 2)),
        _anime(2, updatedAt: _at(2026, 3), status: WatchStatus.watching),
        _anime(3, updatedAt: _at(2026, 4), status: WatchStatus.dropped),
        _anime(4, updatedAt: _at(2026, 5), status: WatchStatus.planToWatch),
        _anime(5, updatedAt: _at(2025, 5)),
      ]);

      expect(result.titlesUpdated, 4);
      expect(result.titlesCompleted, 1);
      expect(result.isEmpty, isFalse);
    });

    test('episodes finished add up the completed titles only', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 2), episodes: 12),
        _anime(2, updatedAt: _at(2026, 3), episodes: 24),
        _anime(3, updatedAt: _at(2026, 3), status: WatchStatus.watching),
        _anime(
          4,
          updatedAt: _at(2026, 3),
          status: WatchStatus.watching,
          episodes: 100,
        ),
      ]);

      expect(result.episodesFinished, 36);
    });

    test('episodes finished ignore a missing or zero episode count', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 2)),
        _anime(2, updatedAt: _at(2026, 3), episodes: 0),
        _anime(3, updatedAt: _at(2026, 3), episodes: -5),
        _anime(4, updatedAt: _at(2026, 3), episodes: 13),
      ]);

      expect(result.titlesCompleted, 4);
      expect(result.episodesFinished, 13);
    });

    test('a title listed twice is counted once', () {
      final result = recap([
        _anime(
          1,
          updatedAt: _at(2026, 2),
          score: 8,
          episodes: 12,
          genres: ['Action'],
        ),
        _anime(
          1,
          updatedAt: _at(2026, 2),
          score: 8,
          episodes: 12,
          genres: ['Action'],
        ),
      ]);

      expect(result.titlesUpdated, 1);
      expect(result.titlesCompleted, 1);
      expect(result.episodesFinished, 12);
      expect(result.meanScore, 8);
      expect(result.topGenres.single.count, 1);
      expect(result.busiestMonth?.count, 1);
      expect(result.topRated, hasLength(1));
    });

    test('the first copy of a duplicated title decides its year', () {
      final list = [
        _anime(1, updatedAt: _at(2026, 2)),
        _anime(1, updatedAt: _at(2025, 2)),
      ];

      expect(recap(list).titlesUpdated, 1);
      expect(recap(list, year: 2025).titlesUpdated, 0);
    });

    test('titles without a status or a readable date are left out', () {
      final result = recap([
        _anime(1, withStatus: false),
        _anime(2),
        _anime(3, updatedAt: 'garbage'),
        _anime(4, updatedAt: _at(2026, 7)),
      ]);

      expect(result.titlesUpdated, 1);
    });
  });

  group('year boundaries', () {
    test('the first and last moments of a local year belong to it', () {
      final first = DateTime(2026).toUtc().toIso8601String();
      final last = DateTime(2026, 12, 31, 23, 59, 59).toUtc().toIso8601String();
      final before = DateTime(
        2025,
        12,
        31,
        23,
        59,
        59,
      ).toUtc().toIso8601String();
      final after = DateTime(2027).toUtc().toIso8601String();

      final list = [
        _anime(1, updatedAt: first),
        _anime(2, updatedAt: last),
        _anime(3, updatedAt: before),
        _anime(4, updatedAt: after),
      ];

      expect(recap(list).titlesUpdated, 2);
      expect(recap(list, year: 2025).titlesUpdated, 1);
      expect(recap(list, year: 2027).titlesUpdated, 1);
    });

    test('the month follows local time as well', () {
      final result = recap([
        _anime(
          1,
          updatedAt: DateTime(2026, 3, 31, 23, 30).toUtc().toIso8601String(),
        ),
        _anime(
          2,
          updatedAt: DateTime(2026, 4, 1, 0, 30).toUtc().toIso8601String(),
        ),
        _anime(
          3,
          updatedAt: DateTime(2026, 4, 1, 0, 45).toUtc().toIso8601String(),
        ),
      ]);

      expect(result.busiestMonth?.month, DateTime(2026, 4));
      expect(result.busiestMonth?.count, 2);
    });

    test('a date without an offset is read as local time', () {
      final result = recap([
        _anime(1, updatedAt: '2026-12-31T23:30:00'),
        _anime(2, updatedAt: '2027-01-01T00:30:00'),
      ]);

      expect(result.titlesUpdated, 1);
      expect(result.busiestMonth?.month, DateTime(2026, 12));
    });
  });

  group('mean score', () {
    test('averages the scores given from 1 to 10', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1), score: 10),
        _anime(2, updatedAt: _at(2026, 1), score: 7),
        _anime(3, updatedAt: _at(2026, 1), score: 7),
      ]);

      expect(result.meanScore, 8);
    });

    test('is null when nothing was scored', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1)),
        _anime(2, updatedAt: _at(2026, 1), score: 0),
      ]);

      expect(result.meanScore, isNull);
      expect(result.topRated, isEmpty);
    });

    test('leaves out scores of 0 and out of range', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1), score: 0),
        _anime(2, updatedAt: _at(2026, 1), score: 11),
        _anime(3, updatedAt: _at(2026, 1), score: -1),
        _anime(4, updatedAt: _at(2026, 1), score: 5),
        _anime(5, updatedAt: _at(2026, 1), score: 6),
      ]);

      expect(result.meanScore, 5.5);
      expect(result.topRated.map((t) => t.id), [5, 4]);
    });

    test('counts scores on every list, completed or not', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1), score: 9),
        _anime(
          2,
          updatedAt: _at(2026, 1),
          score: 5,
          status: WatchStatus.dropped,
        ),
      ]);

      expect(result.meanScore, 7);
    });
  });

  group('top genres', () {
    test('are the three most common of the year, ties alphabetical', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1), genres: ['Drama', 'Action']),
        _anime(2, updatedAt: _at(2026, 1), genres: ['Action', 'Comedy']),
        _anime(3, updatedAt: _at(2026, 1), genres: ['Comedy', 'Slice of Life']),
        _anime(4, updatedAt: _at(2026, 1), genres: ['Fantasy']),
        _anime(5, updatedAt: _at(2025, 1), genres: ['Mecha', 'Mecha']),
      ]);

      expect(result.topGenres.map((g) => (g.label, g.count)), [
        ('Action', 2),
        ('Comedy', 2),
        ('Drama', 1),
      ]);
    });

    test('fewer than three are all listed', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1), genres: ['Action']),
      ]);

      expect(result.topGenres.map((g) => g.label), ['Action']);
    });

    test('a genre repeated on one title counts once', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1), genres: ['Action', 'Action']),
      ]);

      expect(result.topGenres.single.count, 1);
    });

    test('count every title of the year, not only completed ones', () {
      final result = recap([
        _anime(
          1,
          updatedAt: _at(2026, 1),
          status: WatchStatus.watching,
          genres: ['Action'],
        ),
        _anime(2, updatedAt: _at(2026, 1), genres: ['Action']),
      ]);

      expect(result.topGenres.single.count, 2);
    });
  });

  group('busiest month', () {
    test('is the month with the most updates', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 3)),
        _anime(2, updatedAt: _at(2026, 10, 2)),
        _anime(3, updatedAt: _at(2026, 10, 20)),
        _anime(4, updatedAt: _at(2025, 10)),
        _anime(5, updatedAt: _at(2025, 10)),
        _anime(6, updatedAt: _at(2025, 10)),
      ]);

      expect(result.busiestMonth?.month, DateTime(2026, 10));
      expect(result.busiestMonth?.count, 2);
    });

    test('a tie goes to the earliest month', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 11)),
        _anime(2, updatedAt: _at(2026, 5)),
        _anime(3, updatedAt: _at(2026, 8)),
      ]);

      expect(result.busiestMonth?.month, DateTime(2026, 5));
      expect(result.busiestMonth?.count, 1);
    });

    test('is null when nothing was updated that year', () {
      expect(recap(const []).busiestMonth, isNull);
    });
  });

  group('top rated', () {
    test('lists up to three titles by score, then MAL mean, then title', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1), score: 8, mean: 7.5, title: 'B'),
        _anime(2, updatedAt: _at(2026, 1), score: 10, mean: 6, title: 'C'),
        _anime(3, updatedAt: _at(2026, 1), score: 8, mean: 8.4, title: 'D'),
        _anime(4, updatedAt: _at(2026, 1), score: 8, mean: 7.5, title: 'A'),
        _anime(5, updatedAt: _at(2026, 1), score: 3, mean: 9, title: 'E'),
      ]);

      expect(result.topRated.map((t) => t.id), [2, 3, 4]);
    });

    test('a missing mean ranks below any mean, then the title decides', () {
      final result = recap([
        _anime(1, updatedAt: _at(2026, 1), score: 9, title: 'beta'),
        _anime(2, updatedAt: _at(2026, 1), score: 9, title: 'Alpha'),
        _anime(3, updatedAt: _at(2026, 1), score: 9, mean: 1, title: 'zed'),
      ]);

      expect(result.topRated.map((t) => t.id), [3, 2, 1]);
    });

    test('equal in everything, the lower id goes first', () {
      final result = recap([
        _anime(7, updatedAt: _at(2026, 1), score: 9, title: 'Same'),
        _anime(3, updatedAt: _at(2026, 1), score: 9, title: 'Same'),
      ]);

      expect(result.topRated.map((t) => t.id), [3, 7]);
    });

    test('carries what a row needs', () {
      final result = recap([
        _anime(
          1,
          updatedAt: _at(2026, 1),
          score: 10,
          mean: 8.4,
          title: 'Frieren',
          picture: 'https://img.test/1.jpg',
        ),
        _anime(2, updatedAt: _at(2026, 1), score: 9),
      ]);

      final first = result.topRated.first;
      expect(first.id, 1);
      expect(first.title, 'Frieren');
      expect(first.score, 10);
      expect(first.mean, 8.4);
      expect(first.imageUrl, 'https://img.test/1.jpg');
      expect(result.topRated.last.mean, isNull);
      expect(result.topRated.last.imageUrl, isEmpty);
    });

    test('only titles of the year are considered', () {
      final result = recap([
        _anime(1, updatedAt: _at(2025, 12, 31), score: 10),
        _anime(2, updatedAt: _at(2026, 1, 2), score: 6),
      ]);

      expect(result.topRated.map((t) => t.id), [2]);
    });
  });
}
