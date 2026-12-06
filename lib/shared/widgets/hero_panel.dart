import 'package:animal/core/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Holds the hero of a page. By default it only lays out its [child], which is
/// where the stat tiles under a title go: each `StatHighlight` is a card of its
/// own. With [raised] it is the card that floats over the cover and holds the
/// heading: the card fill, the hero corners and the deeper shadow level.
class HeroPanel extends StatelessWidget {
  const new({
    required this.child,
    super.key,
    this.padding,
    this.raised = false,
  });

  /// Defaults to the page gutter when [raised] and to none otherwise.
  final EdgeInsetsGeometry? padding;
  final bool raised;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!raised) {
      return Padding(padding: padding ?? EdgeInsets.zero, child: child);
    }

    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return Container(
      padding: padding ?? const EdgeInsets.all(AppSpacing.page),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.hero),
        boxShadow: dark
            ? [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: 0.5),
                  blurRadius: 40,
                  offset: const Offset(0, 16),
                ),
              ]
            : [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: 0.13),
                  blurRadius: 44,
                  offset: const Offset(0, 18),
                ),
              ],
      ),
      child: child,
    );
  }
}
