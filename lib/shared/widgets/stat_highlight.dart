import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// One of the three even stat tiles under a title: a card with a 36px icon
/// tile, the figure and a one line caption. Put them in a [Row] of
/// [Expanded] tiles, 12 apart.
///
/// The icon tile is the tinted star pair for a star and the soft accent
/// otherwise; pass [iconBackground] and [iconForeground] for another pair.
class StatHighlight extends StatelessWidget {
  const new({
    required this.value,
    required this.label,
    super.key,
    this.icon,
    this.iconBackground,
    this.iconForeground,
  });

  final String value;
  final String label;
  final IconData? icon;
  final Color? iconBackground;
  final Color? iconForeground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = StatusColors.of(context);
    final isStar = icon == Icons.star_rounded;
    final tileBackground =
        iconBackground ??
        (isStar ? colors.upcomingContainer : scheme.primaryContainer);
    final tileForeground =
        iconForeground ??
        (isStar ? colors.onUpcomingContainer : scheme.onPrimaryContainer);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.md + 2,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: tileBackground,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, size: 20, color: tileForeground),
                ),
                const SizedBox(height: 6),
              ],
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
