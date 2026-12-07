import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/network/load_error_message.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/features/search/domain/search_filters.dart';
import 'package:animal/features/search/presentation/widgets/recent_searches.dart';
import 'package:animal/features/search/presentation/widgets/search_filter_bar.dart';
import 'package:animal/features/search/providers/search_history_providers.dart';
import 'package:animal/features/search/providers/search_providers.dart';
import 'package:animal/shared/widgets/anime_card.dart';
import 'package:animal/shared/widgets/empty_view.dart';
import 'package:animal/shared/widgets/error_view.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Search page for finding anime by keyword or browsing the ranking.
class AnimeSearchPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AnimeSearchPage> createState() => _AnimeSearchPageState();
}

class _AnimeSearchPageState extends ConsumerState<AnimeSearchPage> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  OutlineInputBorder _pillBorder(BorderSide side) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.pill),
    borderSide: side,
  );

  void _submit(String value) {
    setState(() => _query = value);
    unawaited(ref.read(searchHistoryProvider.notifier).add(value));
  }

  void _searchFor(String query) {
    _searchController.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    FocusScope.of(context).unfocus();
    _submit(query);
  }

  Widget _results(
    BuildContext context,
    AsyncValue<List<Anime>> results,
    SearchFilters filters,
  ) {
    return results.when(
      skipLoadingOnReload: true,
      data: (list) {
        final shown = filters.apply(list);
        if (shown.isNotEmpty) return _ResultList(anime: shown);
        if (list.isEmpty) {
          return const EmptyView(icon: Icons.search_off, message: 'No results');
        }
        return EmptyView(
          icon: Icons.search_off,
          message: 'No results',
          hint: 'Try removing a filter',
          onRetry: ref.read(searchFiltersProvider.notifier).clear,
          actionLabel: 'Clear filters',
          actionIcon: Icons.filter_alt_off_rounded,
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => ErrorView(
        message: loadErrorMessage(err),
        onRetry: () => ref.invalidate(
          filters.isActive
              ? animeFilteredSearchProvider(_query)
              : animeSearchProvider(_query),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filters = ref.watch(searchFiltersProvider);
    final history = ref.watch(searchHistoryProvider);
    final typed = _query.trim();
    final tooShort =
        typed.isNotEmpty && typed.length < ApiConstants.searchMinLength;
    final searching = _query.isNotEmpty && !tooShort;
    final asyncAnime = tooShort
        ? null
        : _query.isEmpty
        ? ref.watch(animeRankingProvider)
        : filters.isActive
        ? ref.watch(animeFilteredSearchProvider(_query))
        : ref.watch(animeSearchProvider(_query));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Back',
                    iconSize: 22,
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Card(
                      margin: EdgeInsets.zero,
                      shape: const StadiumBorder(),
                      child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search anime',
                          prefixIcon: const Icon(Icons.search),
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: 15,
                          ),
                          border: _pillBorder(BorderSide.none),
                          enabledBorder: _pillBorder(BorderSide.none),
                          focusedBorder: _pillBorder(
                            BorderSide(color: scheme.primary, width: 2),
                          ),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _query = '');
                                  },
                                )
                              : null,
                        ),
                        onSubmitted: _submit,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (searching) ...[
              const SearchFilterBar(),
              const SizedBox(height: AppSpacing.xs),
            ],
            Expanded(
              child: asyncAnime == null
                  ? const EmptyView(
                      icon: Icons.search,
                      message:
                          'Type at least ${ApiConstants.searchMinLength} '
                          'characters',
                      hint: 'One letter matches too many titles.',
                    )
                  : _query.isEmpty
                  ? _RankingView(
                      ranking: asyncAnime,
                      history: history,
                      onSelected: _searchFor,
                      onRemoved: (query) => unawaited(
                        ref.read(searchHistoryProvider.notifier).remove(query),
                      ),
                      onClear: () => unawaited(
                        ref.read(searchHistoryProvider.notifier).clear(),
                      ),
                      onRetry: () => ref.invalidate(animeRankingProvider),
                    )
                  : _results(context, asyncAnime, filters),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultList extends StatelessWidget {
  const new({required this.anime});

  final List<Anime> anime;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      itemCount: anime.length,
      itemBuilder: (context, index) => AnimeCard(anime: anime[index]),
    );
  }
}

class _RankingHeader extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.sm,
        AppSpacing.page,
        6,
      ),
      child: Row(
        children: [
          Flexible(
            child: Semantics(
              header: true,
              child: Text(
                'Top ranking',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const InfoChip(label: 'MyAnimeList', dense: true),
        ],
      ),
    );
  }
}

class _RankingView extends StatelessWidget {
  const new({
    required this.ranking,
    required this.history,
    required this.onSelected,
    required this.onRemoved,
    required this.onClear,
    required this.onRetry,
  });

  final AsyncValue<List<Anime>> ranking;
  final List<String> history;
  final ValueChanged<String> onSelected;
  final ValueChanged<String> onRemoved;
  final VoidCallback onClear;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        if (history.isNotEmpty)
          SliverToBoxAdapter(
            child: RecentSearches(
              queries: history,
              onSelected: onSelected,
              onRemoved: onRemoved,
              onClear: onClear,
            ),
          ),
        ...ranking.when(
          skipLoadingOnReload: true,
          data: (anime) => anime.isEmpty
              ? const [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyView(
                      icon: Icons.search_off,
                      message: 'No results',
                    ),
                  ),
                ]
              : [
                  const SliverToBoxAdapter(child: _RankingHeader()),
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    sliver: SliverList.builder(
                      itemCount: anime.length,
                      itemBuilder: (context, index) => AnimeCard(
                        anime: anime[index],
                        rank: anime[index].rank ?? index + 1,
                      ),
                    ),
                  ),
                ],
          loading: () => const [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (err, _) => [
            SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorView(
                message: loadErrorMessage(err),
                onRetry: onRetry,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
