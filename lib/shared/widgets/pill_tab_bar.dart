import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// A [TabBar] drawn as pills: the selected tab gets the primary pill from
/// `tabBarTheme`, every other tab its own tonal pill. [segmented] swaps that
/// for a tonal track with a raised card pill, each icon above its label, used
/// by the season picker. [dots] puts a status-coloured dot before the label
/// of every tab that is not selected. Tabs stay real [Tab] widgets.
class PillTabBar extends StatelessWidget {
  const new({
    required this.controller,
    required this.labels,
    super.key,
    this.icons,
    this.dots,
    this.scrollable = true,
    this.segmented = false,
  }) : assert(
         icons == null || icons.length == labels.length,
         'one icon per label',
       ),
       assert(
         dots == null || dots.length == labels.length,
         'one dot per label',
       );

  final TabController controller;
  final List<String> labels;
  final List<IconData>? icons;
  final List<Color>? dots;
  final bool scrollable;
  final bool segmented;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final animation =
        controller.animation ?? const AlwaysStoppedAnimation<double>(0);
    final sidePadding = segmented
        ? const EdgeInsets.symmetric(horizontal: 1)
        : const EdgeInsets.symmetric(horizontal: AppSpacing.xs);

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final current = animation.value.round();
        final bar = TabBar(
          controller: controller,
          isScrollable: scrollable,
          tabAlignment: scrollable ? TabAlignment.start : TabAlignment.fill,
          padding: EdgeInsets.zero,
          labelPadding: sidePadding,
          indicatorPadding: sidePadding,
          indicator: segmented
              ? BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(_segmentRadius),
                  boxShadow: _raised(scheme),
                )
              : null,
          labelColor: segmented ? scheme.onSurface : null,
          unselectedLabelColor: segmented ? scheme.onSurfaceVariant : null,
          labelStyle: segmented
              ? theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                )
              : null,
          unselectedLabelStyle: segmented
              ? AppTextStyles.withWeight(
                  theme.textTheme.labelSmall!,
                  FontWeight.w600,
                )
              : null,
          tabs: [
            for (final (i, label) in labels.indexed)
              Tab(
                height: segmented ? 56 : 40,
                child: _PillTab(
                  label: label,
                  icon: icons?[i],
                  dot: dots?[i],
                  filled: !segmented && i != current,
                ),
              ),
          ],
        );

        if (!segmented) return bar;
        return Container(
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(_trackRadius),
          ),
          child: bar,
        );
      },
    );
  }
}

const double _trackRadius = 22;
const double _segmentRadius = 18;

List<BoxShadow> _raised(ColorScheme scheme) =>
    scheme.brightness == Brightness.dark
    ? [
        BoxShadow(
          color: scheme.shadow.withValues(alpha: 0.35),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ]
    : [
        BoxShadow(
          color: scheme.shadow.withValues(alpha: 0.05),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
        BoxShadow(
          color: scheme.shadow.withValues(alpha: 0.07),
          blurRadius: 28,
          offset: const Offset(0, 10),
        ),
      ];

class _PillTab extends StatelessWidget {
  const new({required this.label, required this.filled, this.icon, this.dot});

  final String label;
  final IconData? icon;
  final Color? dot;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(
        horizontal: icon == null ? AppSpacing.lg : AppSpacing.xs,
      ),
      decoration: filled
          ? BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            )
          : null,
      child: icon == null
          ? dot != null && filled
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: dot,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 8),
                      ),
                      const SizedBox(width: 6),
                      Text(label),
                    ],
                  )
                : Text(label)
          : Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20),
                const SizedBox(height: 2),
                Text(label),
              ],
            ),
    );
  }
}
