import 'package:animal/core/config/env.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/models/anilist/anilist_models.dart';
import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/features/detail/presentation/widgets/detail_header.dart';
import 'package:animal/features/detail/presentation/widgets/detail_media.dart';
import 'package:animal/features/detail/presentation/widgets/detail_people.dart';
import 'package:animal/features/detail/presentation/widgets/detail_sections.dart';
import 'package:animal/features/detail/presentation/widgets/my_list_card.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
import 'package:animal/shared/widgets/empty_view.dart';
import 'package:animal/shared/widgets/error_view.dart';
import 'package:animal/shared/widgets/full_screen_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Detail page for a single anime.
class AnimeDetailPage extends ConsumerStatefulWidget {
  const new({required this.animeId, super.key});

  final int animeId;

  @override
  ConsumerState<AnimeDetailPage> createState() => _AnimeDetailPageState();
}

class _AnimeDetailPageState extends ConsumerState<AnimeDetailPage> {
  final _scroll = ScrollController();
  AnimeDetail? _detail;

  int get animeId => widget.animeId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).clearSnackBars();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final repo = ref.read(animeRepositoryProvider);
      final detail = await repo.refreshAnimeDetail(animeId);
      if (!mounted) return;
      if (detail != null) {
        setState(() => _detail = detail);
      }
      ref.invalidate(anilistAnimeExtraProvider(animeId));
    } on Exception catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Refresh failed, showing cached data',
        duration: const Duration(seconds: 2),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncDetail = ref.watch(animeDetailProvider(animeId));
    final asyncExtra = ref.watch(anilistAnimeExtraProvider(animeId));
    if (_detail == null && asyncDetail.hasValue && asyncDetail.value != null) {
      _detail = asyncDetail.value;
    }

    final detail = _detail;

    if (detail == null) {
      return asyncDetail.when(
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (error, _) => Scaffold(
          appBar: AppBar(),
          body: ErrorView(
            message: 'Failed to load anime detail',
            onRetry: () => ref.invalidate(animeDetailProvider(animeId)),
          ),
        ),
        data: (detail) {
          if (detail == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyView(
                icon: Icons.search_off,
                message: 'Anime not found',
                hint: 'This anime may not be available on MyAnimeList.',
              ),
            );
          }

          return _buildDetailContent(detail, asyncExtra);
        },
      );
    }

    return _buildDetailContent(detail, asyncExtra);
  }

  Widget _buildDetailContent(
    AnimeDetail detail,
    AsyncValue<AniListAnimeExtra> asyncExtra,
  ) {
    final inList = detail.myListStatus != null;
    final extra = asyncExtra.value;
    final nextAiring = extra?.nextAiring;
    final studios = extra?.studios ?? const <AniListStudio>[];
    final characters = extra?.people.characters ?? const <AniListCharacter>[];
    final staff = extra?.people.staff ?? const <AniListStaff>[];
    final links = extra?.externalLinks ?? const <AniListExternalLink>[];

    final sections = <Widget>[
      if (DetailStats.hasContent(detail)) DetailStats(detail: detail),
      if (inList)
        MyListCard(
          detail: detail,
          onUpdated: _onListStatusUpdated,
          onRemoved: _onAnimeRemoved,
        )
      else
        AddToListButton(
          animeId: animeId,
          airingStatus: detail.status,
          onAdded: _onListStatusUpdated,
        ),
      if (nextAiring != null)
        NextEpisodeCard(
          next: nextAiring,
          animeId: animeId,
          title: detail.title,
        ),
      if (AboutCard.hasContent(detail)) AboutCard(detail: detail),
      if (InfoCard.hasContent(
        detail,
        studios,
        nextAiringAt: nextAiring?.airingAt,
      ))
        InfoCard(
          detail: detail,
          studios: studios,
          nextAiringAt: nextAiring?.airingAt,
        ),
      if (characters.isNotEmpty) CharactersCard(characters: characters),
      if (staff.isNotEmpty) StaffCard(staff: staff),
      if (MediaCard.hasContent(detail.videos, detail.pictures))
        MediaCard(videos: detail.videos, pictures: detail.pictures),
      if (detail.relatedAnime.isNotEmpty)
        RelatedCard(related: detail.relatedAnime),
      if (LinksCard.hasContent(links)) LinksCard(links: links),
    ];

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: DetailBarDelegate(
                title: detail.title,
                height: detailBarHeight(context),
                scroll: _scroll,
                onBack: () => Navigator.pop(context),
                onShare: () => _shareAnime(detail),
              ),
            ),
            SliverToBoxAdapter(
              child: DetailHeader(
                detail: detail,
                onCoverTap: () {
                  final cover = detail.mainPicture?.large;
                  if (cover != null) {
                    FullScreenImageViewer.show(
                      context,
                      imageUrl: cover,
                      heroTag: 'anime_cover',
                      caption: detail.title,
                    );
                  }
                },
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.md,
                AppSpacing.page,
                AppSpacing.xxl,
              ),
              sliver: SliverList.separated(
                itemCount: sections.length,
                itemBuilder: (context, index) => sections[index],
                separatorBuilder: (context, index) =>
                    const SizedBox(height: AppSpacing.md),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _onListStatusUpdated(MyListStatus updatedStatus) {
    setState(() {
      _detail = _detail?.copyWith(myListStatus: updatedStatus);
    });
  }

  void _onAnimeRemoved() {
    setState(() {
      _detail = _detail?.copyWith(myListStatus: null);
    });
  }

  Future<void> _shareAnime(AnimeDetail detail) async {
    final url = Env.malAnimeUrl(animeId);
    await SharePlus.instance.share(ShareParams(text: '${detail.title}\n$url'));
  }
}
