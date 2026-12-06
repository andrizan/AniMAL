import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/shared/widgets/scrim_icon_button.dart';
import 'package:material_ui/material_ui.dart';

/// The pinned bar of a character, staff or studio page: a hero with the name
/// over its bottom edge and a back button on a scrim. The name moves into the
/// bar as the hero collapses.
class ProfileSliverAppBar extends StatelessWidget {
  const new({
    required this.name,
    required this.expandedHeight,
    required this.visual,
    super.key,
    this.onVisualTap,
    this.fade = true,
  });

  final String name;
  final double expandedHeight;

  /// What fills the hero: a portrait, or a tinted backdrop.
  final Widget visual;

  final VoidCallback? onVisualTap;

  /// Whether the hero fades into the page at the bottom, with a light scrim
  /// at the top for the back button. A backdrop that already fades says no.
  final bool fade;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface;

    return SliverAppBar(
      expandedHeight: expandedHeight,
      pinned: true,
      foregroundColor: AppColors.iconLight,
      backgroundColor: surface,
      leading: ScrimIconButton(
        icon: Icons.arrow_back_rounded,
        tooltip: 'Back',
        onPressed: () => Navigator.pop(context),
      ),
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: false,
        titlePadding: const EdgeInsetsDirectional.only(
          start: 64,
          end: AppSpacing.lg,
          bottom: 18,
        ),
        title: CollapsedTitle(name),
        background: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: onVisualTap,
              child: visual,
            ),
            if (fade)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.overlayDarker.withValues(alpha: 0.2),
                        surface.withValues(alpha: 0),
                        surface,
                      ],
                      stops: const [0.0, 0.4, 1.0],
                    ),
                  ),
                ),
              ),
            Positioned(
              left: AppSpacing.page,
              right: AppSpacing.page,
              bottom: 14,
              child: Semantics(
                header: true,
                child: SelectableText(
                  name,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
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

/// The app bar title: hidden while the hero is expanded, fading in as the bar
/// collapses so the name over the hero is not shown twice.
class CollapsedTitle extends StatelessWidget {
  const new(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    var opacity = 1.0;
    if (settings != null) {
      final range = settings.maxExtent - settings.minExtent;
      final expanded = range > 0
          ? ((settings.currentExtent - settings.minExtent) / range).clamp(
              0.0,
              1.0,
            )
          : 0.0;
      opacity = (1 - expanded * 4).clamp(0.0, 1.0);
    }
    return Opacity(
      opacity: opacity,
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
  }
}
