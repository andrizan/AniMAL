import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/features/detail/presentation/widgets/detail_sub_heading.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
import 'package:animal/shared/widgets/full_screen_gallery.dart';
import 'package:animal/shared/widgets/section_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const _videoWidth = 208.0;
const _videoHeight = 117.0;
const _pictureWidth = 112.0;
const _pictureHeight = 160.0;

/// Only web links are opened: the address comes from a third party.
bool _isPlayable(AnimeVideo video) {
  final scheme = Uri.tryParse(video.url)?.scheme;
  return scheme == 'https' || scheme == 'http';
}

bool _hasImage(MainPicture picture) =>
    (picture.medium ?? picture.large) != null;

/// One card for what MAL lists as media: the promotional videos (trailers,
/// PVs) and the extra pictures, each as a labelled row of its own. A row
/// without anything to show is left out, and so is the card when both are.
class MediaCard extends StatelessWidget {
  const new({super.key, this.videos = const [], this.pictures = const []});

  final List<AnimeVideo> videos;
  final List<MainPicture> pictures;

  static bool hasVideos(List<AnimeVideo> videos) => videos.any(_isPlayable);

  static bool hasPictures(List<MainPicture> pictures) =>
      pictures.any(_hasImage);

  static bool hasContent(List<AnimeVideo> videos, List<MainPicture> pictures) =>
      hasVideos(videos) || hasPictures(pictures);

  @override
  Widget build(BuildContext context) {
    final playable = videos.where(_isPlayable).toList(growable: false);
    final images = pictures.where(_hasImage).toList(growable: false);

    return SectionCard(
      title: 'Media',
      padding: const EdgeInsets.fromLTRB(
        detailCardPadding,
        detailCardPadding,
        0,
        detailCardPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (playable.isNotEmpty) _VideosRow(videos: playable),
          if (playable.isNotEmpty && images.isNotEmpty)
            const SizedBox(height: 20),
          if (images.isNotEmpty) _GalleryRow(pictures: images),
        ],
      ),
    );
  }
}

class _MediaRow extends StatelessWidget {
  const new({
    required this.title,
    required this.count,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
  });

  final String title;
  final int count;
  final double height;
  final int itemCount;
  final NullableIndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: detailCardPadding),
          child: DetailSubHeading(title, count: '$count'),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: detailCardPadding),
            itemCount: itemCount,
            separatorBuilder: (context, index) =>
                const SizedBox(width: AppSpacing.md),
            itemBuilder: itemBuilder,
          ),
        ),
      ],
    );
  }
}

class _VideosRow extends StatelessWidget {
  const new({required this.videos});

  final List<AnimeVideo> videos;

  @override
  Widget build(BuildContext context) {
    return _MediaRow(
      title: 'Videos',
      count: videos.length,
      height: _videoHeight,
      itemCount: videos.length,
      itemBuilder: (context, index) => _VideoTile(video: videos[index]),
    );
  }
}

class _VideoTile extends StatelessWidget {
  const new({required this.video});

  final AnimeVideo video;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(video.url);
    var opened = false;
    try {
      opened =
          uri != null &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception catch (_) {
      opened = false;
    }
    if (opened) return;
    showAppSnackBarOn(
      messenger,
      'Could not open the video',
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = video.title;
    final thumbnail = video.thumbnail;

    return Semantics(
      button: true,
      label: 'Play ${title ?? 'video'}',
      excludeSemantics: true,
      onTap: () => _open(context),
      child: SizedBox(
        width: _videoWidth,
        height: _videoHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.cover),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppCachedImage(
                imageUrl: thumbnail ?? '',
                fallbackSize: 28,
                memCacheWidth: decodeWidthFor(context, _videoWidth),
              ),
              const Center(
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.overlayDarker,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: AppColors.iconLight,
                    ),
                  ),
                ),
              ),
              if (title != null && title.isNotEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ColoredBox(
                    color: AppColors.overlayDarker,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: AppColors.iconLight),
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: () => _open(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GalleryRow extends StatelessWidget {
  const new({required this.pictures});

  final List<MainPicture> pictures;

  @override
  Widget build(BuildContext context) {
    final full = [for (final p in pictures) (p.large ?? p.medium)!];
    final small = [for (final p in pictures) (p.medium ?? p.large)!];

    return _MediaRow(
      title: 'Gallery',
      count: pictures.length,
      height: _pictureHeight,
      itemCount: pictures.length,
      itemBuilder: (context, index) => Semantics(
        button: true,
        label: 'Open picture ${index + 1} of ${pictures.length}',
        excludeSemantics: true,
        onTap: () => FullScreenGalleryViewer.show(
          context,
          imageUrls: full,
          initialIndex: index,
          thumbnailUrls: small,
        ),
        child: SizedBox(
          width: _pictureWidth,
          height: _pictureHeight,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppCachedImage(
                  imageUrl: (pictures[index].medium ?? pictures[index].large)!,
                  fallbackSize: 24,
                  memCacheWidth: decodeWidthFor(context, _pictureWidth),
                ),
                Positioned.fill(
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: () => FullScreenGalleryViewer.show(
                        context,
                        imageUrls: full,
                        initialIndex: index,
                        thumbnailUrls: small,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
