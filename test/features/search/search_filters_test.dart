import 'package:animal/data/models/anime.dart';
import 'package:animal/features/search/domain/search_filters.dart';
import 'package:flutter_test/flutter_test.dart';

Anime _anime(int id, {String? type, String? status, int? year}) => Anime(
  id: id,
  title: 'A$id',
  mediaType: type,
  status: status,
  startYear: year,
);

List<int> _ids(List<Anime> list) => [for (final a in list) a.id];

void main() {
  final catalogue = [
    _anime(1, type: 'tv', status: 'currently_airing', year: 2025),
    _anime(2, type: 'tv', status: 'finished_airing', year: 2019),
    _anime(3, type: 'movie', status: 'finished_airing', year: 2019),
    _anime(4, type: 'ova', status: 'finished_airing', year: 2010),
    _anime(5, type: 'ona', status: 'not_yet_aired', year: 2027),
    _anime(6, type: 'special', status: 'finished_airing', year: 2019),
    _anime(7, type: 'tv_special', status: 'finished_airing', year: 2015),
    _anime(8, type: 'music', status: 'finished_airing', year: 2019),
    _anime(9),
  ];

  List<int> apply(SearchFilters filters) => _ids(filters.apply(catalogue));

  test('no filter is active by default and nothing is dropped', () {
    const filters = SearchFilters();

    expect(filters.isActive, isFalse);
    expect(apply(filters), [1, 2, 3, 4, 5, 6, 7, 8, 9]);
    expect(identical(filters.apply(catalogue), catalogue), isTrue);
  });

  group('format', () {
    test('TV', () {
      expect(apply(const SearchFilters(format: SearchFormat.tv)), [1, 2]);
    });

    test('Movie', () {
      expect(apply(const SearchFilters(format: SearchFormat.movie)), [3]);
    });

    test('OVA', () {
      expect(apply(const SearchFilters(format: SearchFormat.ova)), [4]);
    });

    test('ONA', () {
      expect(apply(const SearchFilters(format: SearchFormat.ona)), [5]);
    });

    test('Special includes the TV specials', () {
      expect(apply(const SearchFilters(format: SearchFormat.special)), [6, 7]);
    });

    test('Music', () {
      expect(apply(const SearchFilters(format: SearchFormat.music)), [8]);
    });

    test('an anime without a format never matches one', () {
      expect(
        apply(const SearchFilters(format: SearchFormat.tv)),
        isNot(contains(9)),
      );
    });
  });

  group('status', () {
    test('Airing', () {
      expect(apply(const SearchFilters(status: SearchStatus.airing)), [1]);
    });

    test('Finished', () {
      expect(apply(const SearchFilters(status: SearchStatus.finished)), [
        2,
        3,
        4,
        6,
        7,
        8,
      ]);
    });

    test('Upcoming', () {
      expect(apply(const SearchFilters(status: SearchStatus.upcoming)), [5]);
    });

    test('an anime without a status never matches one', () {
      for (final status in [
        SearchStatus.airing,
        SearchStatus.finished,
        SearchStatus.upcoming,
      ]) {
        expect(apply(SearchFilters(status: status)), isNot(contains(9)));
      }
    });
  });

  group('year', () {
    test('keeps the anime that started that year', () {
      expect(apply(const SearchFilters(year: 2019)), [2, 3, 6, 8]);
    });

    test('an anime with no known year never matches one', () {
      expect(apply(const SearchFilters(year: 2019)), isNot(contains(9)));
    });

    test('no anime of that year leaves nothing', () {
      expect(apply(const SearchFilters(year: 1999)), isEmpty);
    });
  });

  group('combined', () {
    test('every filter has to match', () {
      expect(
        apply(
          const SearchFilters(
            format: SearchFormat.tv,
            status: SearchStatus.finished,
            year: 2019,
          ),
        ),
        [2],
      );
    });

    test('format and year', () {
      expect(
        apply(const SearchFilters(format: SearchFormat.movie, year: 2019)),
        [3],
      );
      expect(
        apply(const SearchFilters(format: SearchFormat.movie, year: 2025)),
        isEmpty,
      );
    });

    test('status and format', () {
      expect(
        apply(
          const SearchFilters(
            format: SearchFormat.tv,
            status: SearchStatus.airing,
          ),
        ),
        [1],
      );
    });

    test('an anime missing any one active value is dropped', () {
      final partial = [
        _anime(1, type: 'tv', status: 'finished_airing'),
        _anime(2, type: 'tv', year: 2019),
        _anime(3, status: 'finished_airing', year: 2019),
      ];

      const filters = SearchFilters(
        format: SearchFormat.tv,
        status: SearchStatus.finished,
        year: 2019,
      );

      expect(filters.apply(partial), isEmpty);
    });

    test('the order of the results is kept', () {
      final reversed = catalogue.reversed.toList();

      expect(_ids(const SearchFilters(year: 2019).apply(reversed)), [
        8,
        6,
        3,
        2,
      ]);
    });
  });

  test('a filter is active as soon as one value is set', () {
    expect(const SearchFilters(format: SearchFormat.tv).isActive, isTrue);
    expect(const SearchFilters(status: SearchStatus.airing).isActive, isTrue);
    expect(const SearchFilters(year: 2020).isActive, isTrue);
  });

  test('the filtered search asks for as many results as MAL gives', () {
    expect(filteredSearchLimit, 100);
  });
}
