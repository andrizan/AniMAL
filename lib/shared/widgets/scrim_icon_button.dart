import 'package:animal/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// A 48px circular icon button on a dark scrim, for controls that sit on
/// top of imagery. White on the scrim reads at 7:1 even over a white cover.
///
/// With [raised] the circle takes the card fill and its soft shadow instead,
/// with an ink icon, for the controls that float over a cover that fades into
/// the page.
class ScrimIconButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.onPressed,
    super.key,
    this.tooltip,
    this.color,
    this.raised = false,
  });

  static const double size = 48;

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: raised
              ? BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: scheme.shadow.withValues(
                        alpha: scheme.brightness == Brightness.dark
                            ? 0.35
                            : 0.12,
                      ),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                )
              : const BoxDecoration(
                  color: AppColors.overlayDarker,
                  shape: BoxShape.circle,
                ),
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: tooltip,
            icon: Icon(
              icon,
              color: color ?? (raised ? scheme.onSurface : AppColors.iconLight),
            ),
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}
