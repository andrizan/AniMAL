import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/viewer_parts.dart';
import 'package:material_ui/material_ui.dart';

const _fade = Duration(milliseconds: 200);
const double _thumbWidth = 52;
const double _thumbHeight = 72;
const double _thumbCell = _thumbWidth + AppSpacing.sm;
const double _stripHeight = _thumbHeight + 8;
const double _zoomedAbove = 1.01;

/// Pictures shown one at a time on the barrier: swipe to move between them,
/// pinch to zoom, or pick one from the strip of thumbnails under the picture.
/// Swiping is off while a picture is zoomed so that dragging pans the picture
/// instead of turning the page, and the strip and hint step out of the way.
///
/// [thumbnailUrls] are the small sizes of [imageUrls], in the same order; the
/// strip uses [imageUrls] when there are none.
class FullScreenGalleryViewer extends StatefulWidget {
  const new({
    required this.imageUrls,
    super.key,
    this.initialIndex = 0,
    this.thumbnailUrls,
  });

  final List<String> imageUrls;
  final int initialIndex;
  final List<String>? thumbnailUrls;

  static void show(
    BuildContext context, {
    required List<String> imageUrls,
    int initialIndex = 0,
    List<String>? thumbnailUrls,
  }) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: AppColors.barrier,
        pageBuilder: (_, _, _) => FullScreenGalleryViewer(
          imageUrls: imageUrls,
          initialIndex: initialIndex,
          thumbnailUrls: thumbnailUrls,
        ),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  State<FullScreenGalleryViewer> createState() =>
      _FullScreenGalleryViewerState();
}

class _FullScreenGalleryViewerState extends State<FullScreenGalleryViewer> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late final ScrollController _strip = ScrollController(
    initialScrollOffset: _thumbCell * widget.initialIndex,
  );
  final ValueNotifier<double> _scale = ValueNotifier(1);
  final Set<int> _failed = {};
  late int _index = widget.initialIndex;
  bool _zoomed = false;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void dispose() {
    _pages.dispose();
    _strip.dispose();
    _scale.dispose();
    super.dispose();
  }

  void _onScaleChanged(double scale) {
    _scale.value = scale;
    final zoomed = scale > _zoomedAbove;
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  void _onFailedChanged(int index, {required bool failed}) {
    if (!mounted) return;
    final changed = failed ? _failed.add(index) : _failed.remove(index);
    if (changed) setState(() {});
  }

  void _onPageChanged(int index) {
    setState(() {
      _index = index;
      _zoomed = false;
    });
    _scale.value = 1;
    _centreThumbnail(index);
  }

  void _centreThumbnail(int index) {
    if (!_strip.hasClients) return;
    final offset = _thumbCell * index;
    if (_reduceMotion) {
      _strip.jumpTo(offset);
    } else {
      _strip.animateTo(offset, duration: _fade, curve: Curves.easeOutCubic);
    }
  }

  void _goTo(int index) {
    if (index == _index) return;
    if (_reduceMotion || (index - _index).abs() > 1) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(index, duration: _fade, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.imageUrls.length;
    final thumbnails = widget.thumbnailUrls ?? widget.imageUrls;
    final top = MediaQuery.paddingOf(context).top + AppSpacing.sm;
    final fade = _reduceMotion ? Duration.zero : _fade;

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              SizedBox(height: viewerTopSpace(context)),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  physics: _zoomed
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  itemCount: total,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) => _GalleryPage(
                    imageUrl: widget.imageUrls[index],
                    onScaleChanged: _onScaleChanged,
                    onFailedChanged: ({required failed}) =>
                        _onFailedChanged(index, failed: failed),
                  ),
                ),
              ),
              AnimatedOpacity(
                opacity: _zoomed ? 0 : 1,
                duration: fade,
                child: IgnorePointer(
                  ignoring: _zoomed,
                  child: Column(
                    children: [
                      SizedBox(
                        height: _stripHeight,
                        child: _ThumbnailStrip(
                          controller: _strip,
                          urls: thumbnails,
                          current: _index,
                          onSelected: _goTo,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ViewerHint(
                        _failed.contains(_index)
                            ? 'Swipe to browse other pictures'
                            : 'Swipe to browse, pinch to zoom',
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: MediaQuery.paddingOf(context).bottom + 28),
            ],
          ),
          Positioned(
            top: top,
            left: 0,
            right: 0,
            height: 48,
            child: Center(
              child: _zoomed
                  ? _ZoomChip(scale: _scale)
                  : _CounterPill(index: _index, total: total),
            ),
          ),
          const ViewerCloseButton(),
        ],
      ),
    );
  }
}

class _ScrimPill extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.overlayDarker,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: child,
    );
  }
}

TextStyle? _pillStyle(BuildContext context) => Theme.of(context)
    .textTheme
    .titleSmall
    ?.copyWith(
      color: AppColors.iconLight,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

class _CounterPill extends StatelessWidget {
  const new({required this.index, required this.total});

  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    return _ScrimPill(
      child: Text(
        '${index + 1} / $total',
        semanticsLabel: 'Picture ${index + 1} of $total',
        style: _pillStyle(context),
      ),
    );
  }
}

class _ZoomChip extends StatelessWidget {
  const new({required this.scale});

  final ValueNotifier<double> scale;

  @override
  Widget build(BuildContext context) {
    return _ScrimPill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(
            child: Icon(
              Icons.zoom_in_rounded,
              size: 16,
              color: AppColors.iconLight,
            ),
          ),
          const SizedBox(width: 6),
          ValueListenableBuilder<double>(
            valueListenable: scale,
            builder: (context, value, _) {
              final text = value.toStringAsFixed(1);
              return Text(
                '$text×',
                semanticsLabel: 'Zoom $text times',
                style: _pillStyle(context),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _GalleryPage extends StatefulWidget {
  const new({
    required this.imageUrl,
    required this.onScaleChanged,
    required this.onFailedChanged,
  });

  final String imageUrl;
  final ValueChanged<double> onScaleChanged;
  final void Function({required bool failed}) onFailedChanged;

  @override
  State<_GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<_GalleryPage> {
  final TransformationController _transform = TransformationController();

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransform);
  }

  @override
  void dispose() {
    _transform
      ..removeListener(_onTransform)
      ..dispose();
    super.dispose();
  }

  void _onTransform() {
    widget.onScaleChanged(_transform.value.getMaxScaleOnAxis());
  }

  @override
  Widget build(BuildContext context) {
    return ViewerPicture(
      imageUrl: widget.imageUrl,
      controller: _transform,
      onFailedChanged: widget.onFailedChanged,
    );
  }
}

class _ThumbnailStrip extends StatelessWidget {
  const new({
    required this.controller,
    required this.urls,
    required this.current,
    required this.onSelected,
  });

  final ScrollController controller;
  final List<String> urls;
  final int current;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => ListView.builder(
        controller: controller,
        scrollDirection: Axis.horizontal,
        itemExtent: _thumbCell,
        padding: EdgeInsets.symmetric(
          horizontal: (constraints.maxWidth - _thumbCell) / 2,
        ),
        itemCount: urls.length,
        itemBuilder: (context, index) => _Thumbnail(
          url: urls[index],
          index: index,
          total: urls.length,
          selected: index == current,
          onTap: () => onSelected(index),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatefulWidget {
  const new({
    required this.url,
    required this.index,
    required this.total,
    required this.selected,
    required this.onTap,
  });

  final String url;
  final int index;
  final int total;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  bool _failed = false;

  void _onFailedChanged({required bool failed}) {
    if (mounted) setState(() => _failed = failed);
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final ring = AppColors.primaryOnBarrier(Theme.of(context).colorScheme);
    final radius = BorderRadius.circular(AppRadius.md);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Open picture ${widget.index + 1} of ${widget.total}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: selected
                  ? [
                      BoxShadow(color: ring, spreadRadius: 4),
                      BoxShadow(
                        color: AppColors.barrier.withValues(alpha: 1),
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: Opacity(
              opacity: selected ? 1 : (_failed ? 0.9 : 0.55),
              child: SizedBox(
                width: _thumbWidth,
                height: _thumbHeight,
                child: AppCachedImage(
                  imageUrl: widget.url,
                  borderRadius: radius,
                  memCacheWidth: decodeWidthFor(context, _thumbWidth),
                  loadingWidget: const ColoredBox(color: AppColors.scrimTile),
                  errorBuilder: (context) => ViewerFailureFlag(
                    onChanged: _onFailedChanged,
                    child: const _FailedThumbnail(),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(borderRadius: radius, onTap: widget.onTap),
            ),
          ),
        ],
      ),
    );
  }
}

class _FailedThumbnail extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      painter: _DashedBorderPainter(),
      child: ColoredBox(
        color: AppColors.scrimTile,
        child: Center(
          child: Icon(
            Icons.image_outlined,
            size: 20,
            color: AppColors.iconMuted,
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const new();

  static const _stroke = 2.0;
  static const _dash = 6.0;
  static const _gap = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(AppRadius.md),
    ).deflate(_stroke / 2);
    final paint = Paint()
      ..color = AppColors.scrimDash
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    for (final metric in (Path()..addRRect(outline)).computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _dash + _gap) {
        canvas.drawPath(metric.extractPath(at, at + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}
