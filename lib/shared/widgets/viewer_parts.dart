import 'package:animal/core/logger/app_logger.dart';
import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/scrim_icon_button.dart';
import 'package:animal/shared/widgets/state_tile.dart';
import 'package:material_ui/material_ui.dart';

/// The height the top row of a full-screen viewer takes: the status bar, the
/// Close button and the space under it. Pictures start below it.
double viewerTopSpace(BuildContext context) =>
    MediaQuery.paddingOf(context).top +
    AppSpacing.sm +
    ScrimIconButton.size +
    AppSpacing.md;

/// The Close button of a full-screen viewer, at the top left under the status
/// bar. Place it directly in the viewer's [Stack].
class ViewerCloseButton extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + AppSpacing.sm,
      left: AppSpacing.lg,
      child: ScrimIconButton(
        icon: Icons.close_rounded,
        tooltip: 'Close',
        onPressed: () => Navigator.pop(context),
      ),
    );
  }
}

/// The line of gestures under the picture.
class ViewerHint extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: AppColors.iconMuted),
    );
  }
}

/// Tells [onChanged] after the frame that [child] was put on screen and after
/// the frame that took it away. A picture builds its failure while it is
/// being built, so the state that depends on it cannot change in that frame.
class ViewerFailureFlag extends StatefulWidget {
  const new({required this.onChanged, required this.child, super.key});

  final void Function({required bool failed}) onChanged;
  final Widget child;

  @override
  State<ViewerFailureFlag> createState() => _ViewerFailureFlagState();
}

class _ViewerFailureFlagState extends State<ViewerFailureFlag> {
  @override
  void initState() {
    super.initState();
    final onChanged = widget.onChanged;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => onChanged(failed: true),
    );
  }

  @override
  void dispose() {
    final onChanged = widget.onChanged;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => onChanged(failed: false),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// One picture of a full-screen viewer: pinch to zoom up to 4x, a ring while
/// it loads and, when it cannot be loaded, a message with a Retry button.
///
/// With [absorbTaps] a tap on the picture, on the ring or on the failed
/// message stops there instead of reaching a tap handler around the viewer.
/// [onFailedChanged] follows the failed state. A failed picture cannot be
/// zoomed or panned.
class ViewerPicture extends StatefulWidget {
  const new({
    required this.imageUrl,
    super.key,
    this.controller,
    this.minScale = 0.8,
    this.heroTag,
    this.absorbTaps = false,
    this.onFailedChanged,
  });

  final String imageUrl;
  final TransformationController? controller;
  final double minScale;
  final String? heroTag;
  final bool absorbTaps;
  final void Function({required bool failed})? onFailedChanged;

  @override
  State<ViewerPicture> createState() => _ViewerPictureState();
}

class _ViewerPictureState extends State<ViewerPicture> {
  var _attempt = 0;
  var _failed = false;

  void _onFailedChanged({required bool failed}) {
    if (mounted) setState(() => _failed = failed);
    widget.onFailedChanged?.call(failed: failed);
  }

  Future<void> _retry() async {
    try {
      await AppCachedImage.evict(widget.imageUrl);
    } on Exception catch (error) {
      appLogger.w('Could not clear the failed picture: $error');
    }
    if (mounted) setState(() => _attempt++);
  }

  @override
  Widget build(BuildContext context) {
    Widget image = AppCachedImage(
      key: ValueKey(_attempt),
      imageUrl: widget.imageUrl,
      fit: BoxFit.contain,
      loadingWidget: const _ViewerLoading(),
      errorBuilder: (context) => ViewerFailureFlag(
        onChanged: _onFailedChanged,
        child: _ViewerFailed(onRetry: _retry),
      ),
    );
    if (widget.heroTag != null) {
      image = Hero(tag: widget.heroTag!, child: image);
    }
    if (widget.absorbTaps) {
      image = GestureDetector(
        onTap: () {},
        excludeFromSemantics: true,
        child: image,
      );
    }

    return InteractiveViewer(
      transformationController: widget.controller,
      minScale: widget.minScale,
      maxScale: 4,
      panEnabled: !_failed,
      scaleEnabled: !_failed,
      child: Center(child: image),
    );
  }
}

class _ViewerLoading extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 44,
      child: CircularProgressIndicator(
        semanticsLabel: 'Loading picture',
        strokeWidth: 5,
        strokeCap: StrokeCap.round,
        color: AppColors.primaryOnBarrier(Theme.of(context).colorScheme),
        backgroundColor: AppColors.scrimTrack,
      ),
    );
  }
}

class _ViewerFailed extends StatelessWidget {
  const new({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl + AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const StateTile(
            icon: Icons.image_outlined,
            background: AppColors.scrimTile,
            foreground: AppColors.iconLight,
          ),
          const SizedBox(height: 18),
          Text(
            "Couldn't load this picture",
            textAlign: TextAlign.center,
            style: AppTextStyles.withWeight(
              textTheme.titleLarge!,
              FontWeight.w800,
            ).copyWith(color: AppColors.iconLight),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge?.copyWith(color: AppColors.iconMuted),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 22),
            ),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
