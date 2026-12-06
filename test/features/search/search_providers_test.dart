import 'package:animal/core/providers.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/features/search/domain/search_filters.dart';
import 'package:animal/features/search/providers/search_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repo extends Fake implements AnimeRepository {
  final searches = <String>[];
  final limits = <int>[];

  @override
  Future<List<Anime>> searchAnime(String query, {int limit = 20}) async {
    searches.add(query);
    limits.add(limit);
    return [Anime(id: 1, title: query)];
  }
}

void main() {
  late _Repo repo;
  late ProviderContainer container;

  setUp(() {
    repo = _Repo();
    container = ProviderContainer(
      retry: noProviderRetry,
      overrides: [animeRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
  });

  test('a query under two letters is answered without asking anyone', () async {
    expect(await container.read(animeSearchProvider('f').future), isEmpty);
    expect(await container.read(animeSearchProvider('  f ').future), isEmpty);
    expect(await container.read(animeSearchProvider('').future), isEmpty);

    expect(repo.searches, isEmpty);
  });

  test('a query of two letters is searched', () async {
    final result = await container.read(animeSearchProvider('fx').future);

    expect(repo.searches, ['fx']);
    expect(result.single.title, 'fx');
  });

  test('a query of three letters is searched', () async {
    final result = await container.read(animeSearchProvider('fxx').future);

    expect(repo.searches, ['fxx']);
    expect(result.single.title, 'fxx');
  });

  group('the filtered search', () {
    test('asks for 100 results where the plain one asks for 20', () async {
      await container.read(animeSearchProvider('fxx').future);
      await container.read(animeFilteredSearchProvider('fxx').future);

      expect(repo.limits, [20, filteredSearchLimit]);
      expect(filteredSearchLimit, 100);
    });

    test('answers a query under two letters without asking anyone', () async {
      expect(
        await container.read(animeFilteredSearchProvider('f').future),
        isEmpty,
      );

      expect(repo.searches, isEmpty);
    });
  });

  group('the search filters', () {
    SearchFilters filters() => container.read(searchFiltersProvider);
    SearchFiltersNotifier notifier() =>
        container.read(searchFiltersProvider.notifier);

    test('start with nothing set', () {
      expect(filters().isActive, isFalse);
      expect(filters().format, SearchFormat.all);
      expect(filters().status, SearchStatus.any);
      expect(filters().year, isNull);
    });

    test('each one is set on its own', () {
      notifier().setFormat(SearchFormat.movie);
      expect(filters().format, SearchFormat.movie);
      expect(filters().status, SearchStatus.any);

      notifier().setStatus(SearchStatus.airing);
      notifier().setYear(2024);

      expect(filters().format, SearchFormat.movie);
      expect(filters().status, SearchStatus.airing);
      expect(filters().year, 2024);
      expect(filters().isActive, isTrue);
    });

    test('a year is taken off again with null', () {
      notifier().setYear(2024);
      notifier().setYear(null);

      expect(filters().year, isNull);
      expect(filters().isActive, isFalse);
    });

    test('clear drops them all', () {
      notifier()
        ..setFormat(SearchFormat.tv)
        ..setStatus(SearchStatus.finished)
        ..setYear(2019)
        ..clear();

      expect(filters().isActive, isFalse);
    });

    test(
      'are forgotten once nothing listens, as when the page closes',
      () async {
        final listener = container.listen(searchFiltersProvider, (_, _) {});
        container.read(searchFiltersProvider.notifier).setYear(2019);
        expect(container.read(searchFiltersProvider).year, 2019);

        listener.close();
        await Future<void>.delayed(Duration.zero);

        expect(container.read(searchFiltersProvider).year, isNull);
      },
    );

    test('are kept while something listens', () async {
      container.listen(searchFiltersProvider, (_, _) {});
      container.read(searchFiltersProvider.notifier).setYear(2019);

      await Future<void>.delayed(Duration.zero);

      expect(container.read(searchFiltersProvider).year, 2019);
    });
  });
}
