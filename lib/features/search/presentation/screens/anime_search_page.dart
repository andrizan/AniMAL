import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/network/load_error_message.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/features/search/providers/search_providers.dart';
import 'package:animal/shared/widgets/anime_card.dart';
import 'package:animal/shared/widgets/empty_view.dart';
import 'package:animal/shared/widgets/error_view.dart';
import 'package:animal/shared/widgets/section_header.dart';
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final typed = _query.trim();
    final tooShort =
        typed.isNotEmpty && typed.length < ApiConstants.searchMinLength;
    final asyncAnime = tooShort
        ? null
        : _query.isEmpty
        ? ref.watch(animeRankingProvider)
        : ref.watch(animeSearchProvider(_query));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.page,
                AppSpacing.md,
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
                  const SizedBox(width: AppSpacing.md),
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
                        onSubmitted: (value) => setState(() => _query = value),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: asyncAnime == null
                  ? const EmptyView(
                      icon: Icons.search,
                      message:
                          'Type at least ${ApiConstants.searchMinLength} '
                          'characters',
                      hint: 'One letter matches too many titles.',
                    )
                  : asyncAnime.when(
                      skipLoadingOnReload: true,
                      data: (list) => _AnimeListView(
                        anime: list,
                        showRanking: _query.isEmpty,
                      ),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (err, _) => ErrorView(
                        message: loadErrorMessage(err),
                        onRetry: () => ref.invalidate(
                          _query.isEmpty
                              ? animeRankingProvider
                              : animeSearchProvider(_query),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimeListView extends StatelessWidget {
  const new({required this.anime, required this.showRanking});

  final List<Anime> anime;
  final bool showRanking;

  @override
  Widget build(BuildContext context) {
    if (anime.isEmpty) {
      return const EmptyView(icon: Icons.search_off, message: 'No results');
    }

    final header = showRanking ? 1 : 0;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      itemCount: anime.length + header,
      itemBuilder: (context, index) {
        if (showRanking && index == 0) {
          return const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.page + AppSpacing.xs,
              AppSpacing.xs,
              AppSpacing.page + AppSpacing.xs,
              AppSpacing.xs,
            ),
            child: SectionHeader('Top ranking', trailing: 'MyAnimeList'),
          );
        }
        final position = index - header;
        final item = anime[position];
        return AnimeCard(
          anime: item,
          rank: showRanking ? (item.rank ?? position + 1) : null,
        );
      },
    );
  }
}
