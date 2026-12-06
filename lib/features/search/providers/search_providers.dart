import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/features/search/domain/search_filters.dart';
import 'package:animal/shared/providers/anime_providers.dart'
    show animeListVersionProvider, animeRepositoryProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

const _defaultSearchLimit = 20;

FutureProviderFamily<List<Anime>, String> _debouncedSearch(int limit) =>
    FutureProvider.family<List<Anime>, String>((ref, query) {
      ref.watch(animeListVersionProvider);
      if (query.trim().length < ApiConstants.searchMinLength) {
        return Future.syncValue(<Anime>[]);
      }

      final completer = Completer<List<Anime>>();
      final timer = Timer(const Duration(milliseconds: 300), () async {
        if (completer.isCompleted) return;
        try {
          final repo = ref.read(animeRepositoryProvider);
          final result = await repo.searchAnime(query, limit: limit);
          if (!completer.isCompleted) completer.complete(result);
        } catch (e, st) {
          if (!completer.isCompleted) completer.completeError(e, st);
        }
      });
      ref.onDispose(timer.cancel);
      return completer.future;
    });

/// Debounced FutureProvider family for anime search.
final FutureProviderFamily<List<Anime>, String> animeSearchProvider =
    _debouncedSearch(_defaultSearchLimit);

/// The same search asking for [filteredSearchLimit] results, so that
/// something is left once the filters have narrowed them down.
final FutureProviderFamily<List<Anime>, String> animeFilteredSearchProvider =
    _debouncedSearch(filteredSearchLimit);

/// FutureProvider for anime ranking.
final animeRankingProvider = FutureProvider<List<Anime>>((ref) {
  final repo = ref.watch(animeRepositoryProvider);
  return repo.getAnimeRanking();
});

/// The filters of the search page. They live while the page is open and keep
/// their values across queries.
class SearchFiltersNotifier extends Notifier<SearchFilters> {
  @override
  SearchFilters build() => const SearchFilters();

  void setFormat(SearchFormat format) {
    state = SearchFilters(
      format: format,
      status: state.status,
      year: state.year,
    );
  }

  void setStatus(SearchStatus status) {
    state = SearchFilters(
      format: state.format,
      status: status,
      year: state.year,
    );
  }

  void setYear(int? year) {
    state = SearchFilters(
      format: state.format,
      status: state.status,
      year: year,
    );
  }

  void clear() => state = const SearchFilters();
}

final NotifierProvider<SearchFiltersNotifier, SearchFilters>
searchFiltersProvider =
    NotifierProvider.autoDispose<SearchFiltersNotifier, SearchFilters>(
      SearchFiltersNotifier.new,
    );
