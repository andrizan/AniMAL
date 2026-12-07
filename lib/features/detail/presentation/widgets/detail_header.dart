import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/utils/anime_labels.dart';
import 'package:animal/core/utils/format_utils.dart';
import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/hero_panel.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:animal/shared/widgets/scrim_icon_button.dart';
import 'package:animal/shared/widgets/stat_highlight.dart';
import 'package:animal/shared/widgets/status_chip.dart';
import 'package:material_ui/material_ui.dart';

/// Height of the cover, from the top of the screen.
const _coverHeight = 300.0;

/// How far the title card reaches up over the bottom of the cover.
const _titleOverlap = 58.0;

/// Height of the pinned bar: the status bar and the toolbar.
double detailBarHeight(BuildContext context) =>
    MediaQuery.paddingOf(context).top + kToolbarHeight;

/// The pinned bar of the detail page. It is clear over the cover, with a back
/// and a share button on scrims, and turns into a surface carrying the title
/// once the cover has scrolled up under it.
class DetailBarDelegate extends SliverPersistentHeaderDelegate {
  new({
    required this.title,
    required this.height,
    required this.scroll,
    required this.onBack,
    required this.onShare,
  });

  final String title;
  final double height;
  final ScrollController scroll;
  final VoidCallback onBack;
  final VoidCallback onShare;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusInset = height - kToolbarHeight;

    return AnimatedBuilder(
      animation: scroll,
      builder: (context, _) {
        final offset = scroll.hasClients ? scroll.offset : 0.0;
        final collapsed = _coverHeight - height;
        final progress =
            ((offset - (collapsed - kToolbarHeight)) / kToolbarHeight).clamp(
              0.0,
              1.0,
            );

        return DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface.withValues(alpha: progress),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(AppRadius.card),
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: 0.08 * progress),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              statusInset,
              AppSpacing.lg,
              0,
            ),
            child: Row(
              children: [
                ScrimIconButton(
                  raised: true,
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: onBack,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: Opacity(
                      opacity: progress,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ),
                ),
                ScrimIconButton(
                  raised: true,
                  icon: Icons.share_rounded,
                  tooltip: 'Share',
                  onPressed: onShare,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  bool shouldRebuild(covariant DetailBarDelegate oldDelegate) => true;
}

/// The cover, fading into the page, with the title card floating over its
/// bottom edge. The cover reaches up under the pinned bar.
class DetailHeader extends StatelessWidget {
  const new({required this.detail, super.key, this.onCoverTap});

  final AnimeDetail detail;
  final VoidCallback? onCoverTap;

  @override
  Widget build(BuildContext context) {
    final barHeight = detailBarHeight(context);

    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        Positioned(
          top: -barHeight,
          left: 0,
          right: 0,
          height: _coverHeight,
          child: _Cover(
            imageUrl: detail.mainPicture?.large ?? '',
            onTap: onCoverTap,
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.page,
            _coverHeight - _titleOverlap - barHeight,
            AppSpacing.page,
            0,
          ),
          child: _TitleCard(detail: detail),
        ),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const new({required this.imageUrl, required this.onTap});

  final String imageUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AppCachedImage(imageUrl: imageUrl),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.overlayDarker.withValues(alpha: 0.22),
                  surface.withValues(alpha: 0),
                  surface,
                ],
                stops: const [0.0, 0.38, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TitleCard extends StatelessWidget {
  const new({required this.detail});

  final AnimeDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final native = detail.alternativeTitles?.ja;

    final chips = <Widget>[
      if (detail.mediaType != null)
        InfoChip(
          label: AnimeLabels.mediaTypeLabel(detail.mediaType),
          dense: true,
        ),
      if (detail.numEpisodes != null && detail.numEpisodes != 0)
        InfoChip(label: '${detail.numEpisodes} eps', dense: true),
      if (detail.status != null)
        AiringStatusChip(status: detail.status, dense: true),
      if (detail.rating != null)
        InfoChip(label: AnimeLabels.ratingLabel(detail.rating), dense: true),
    ];

    return HeroPanel(
      raised: true,
      padding: const EdgeInsets.all(AppSpacing.page),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: SelectableText(
                detail.title,
                style: theme.textTheme.headlineMedium,
              ),
            ),
            if (native != null && native.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SelectableText(
                  native,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: chips,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Score, rank and popularity as even tiles under the title card.
class DetailStats extends StatelessWidget {
  const new({required this.detail, super.key});

  final AnimeDetail detail;

  static bool hasContent(AnimeDetail detail) =>
      detail.mean != null || detail.rank != null || detail.popularity != null;

  @override
  Widget build(BuildContext context) {
    final colors = StatusColors.of(context);
    final highlights = <Widget>[
      if (detail.mean != null)
        StatHighlight(
          icon: Icons.star_rounded,
          value: detail.mean!.toStringAsFixed(2),
          label: detail.numScoringUsers != null
              ? '${formatCount(detail.numScoringUsers!)} ratings'
              : 'Score',
        ),
      if (detail.rank != null)
        StatHighlight(
          icon: Icons.trending_up_rounded,
          value: '#${detail.rank}',
          label: 'Rank',
        ),
      if (detail.popularity != null)
        StatHighlight(
          icon: Icons.favorite_rounded,
          iconBackground: colors.airingContainer,
          iconForeground: colors.onAiringContainer,
          value: '#${detail.popularity}',
          label: 'Popularity',
        ),
    ];

    return HeroPanel(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, highlight) in highlights.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpacing.md),
              Expanded(child: highlight),
            ],
          ],
        ),
      ),
    );
  }
}
