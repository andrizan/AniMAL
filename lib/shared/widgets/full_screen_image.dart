import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/shared/widgets/viewer_parts.dart';
import 'package:material_ui/material_ui.dart';

class FullScreenImageViewer extends StatelessWidget {
  const new({required this.imageUrl, super.key, this.heroTag, this.caption});

  final String imageUrl;
  final String? heroTag;
  final String? caption;

  static void show(
    BuildContext context, {
    required String imageUrl,
    String? heroTag,
    String? caption,
  }) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: AppColors.barrier,
        pageBuilder: (_, _, _) => FullScreenImageViewer(
          imageUrl: imageUrl,
          heroTag: heroTag,
          caption: caption,
        ),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caption = this.caption;
    final hasCaption = caption != null && caption.isNotEmpty;
    final textTheme = Theme.of(context).textTheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => Navigator.pop(context),
      child: Scaffold(
        backgroundColor: AppColors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                SizedBox(height: viewerTopSpace(context)),
                Expanded(
                  child: ViewerPicture(
                    imageUrl: imageUrl,
                    minScale: 0.5,
                    heroTag: heroTag,
                    absorbTaps: true,
                  ),
                ),
                if (hasCaption)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.lg,
                      AppSpacing.xl,
                      0,
                    ),
                    child: Text(
                      caption,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleLarge?.copyWith(
                        color: AppColors.iconLight,
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.only(
                    top: hasCaption ? 18 : AppSpacing.lg,
                    bottom: MediaQuery.paddingOf(context).bottom + 28,
                  ),
                  child: const ViewerHint(
                    'Pinch to zoom, tap outside to close',
                  ),
                ),
              ],
            ),
            const ViewerCloseButton(),
          ],
        ),
      ),
    );
  }
}
