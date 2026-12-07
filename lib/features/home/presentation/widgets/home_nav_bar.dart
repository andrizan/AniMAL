import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:material_ui/material_ui.dart';

class HomeNavDestination {
  const new({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// The bottom navigation as a card that floats [AppSpacing.lg] from the screen
/// edges. Every destination is a cell: the selected one is filled with
/// `primaryContainer` and carries a filled icon, and every label is always
/// shown. The semantics are the ones Material's `NavigationBar` builds (a tab
/// bar of tabs, each a selected or unselected button read as "Home, Tab 1 of
/// 4"), so assistive technology sees the same bar as before.
class HomeNavBar extends StatelessWidget {
  const new({
    required this.selectedIndex,
    required this.onSelected,
    required this.destinations,
    super.key,
  });

  static const cardKey = ValueKey<String>('home-nav-bar-card');

  static Key cellKey(int index) => ValueKey<String>('home-nav-bar-cell-$index');

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<HomeNavDestination> destinations;

  static const _radius = 30.0;
  static const double _inset = AppSpacing.sm;
  static const double _gap = AppSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          0,
        ),
        child: DecoratedBox(
          key: cardKey,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: const BorderRadius.all(Radius.circular(_radius)),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: dark ? 0.50 : 0.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
              BoxShadow(
                color: scheme.shadow.withValues(alpha: dark ? 0.50 : 0.13),
                blurRadius: 44,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(_inset),
            child: Semantics(
              role: SemanticsRole.tabBar,
              explicitChildNodes: true,
              container: true,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: _gap,
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      Expanded(
                        child: _NavCell(
                          key: cellKey(i),
                          destination: destinations[i],
                          index: i,
                          count: destinations.length,
                          selected: i == selectedIndex,
                          onTap: () => onSelected(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavCell extends StatefulWidget {
  const new({
    required this.destination,
    required this.index,
    required this.count,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final HomeNavDestination destination;
  final int index;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavCell> createState() => _NavCellState();
}

class _NavCellState extends State<_NavCell> {
  static const _minHeight = 56.0;
  static const _radius = 22.0;
  static const _iconSize = 24.0;
  static const _tint = Duration(milliseconds: 200);
  static const _shape = BorderRadius.all(Radius.circular(_radius));

  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = widget.selected;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _tint;
    final foreground = selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    final labelStyle = AppTextStyles.withWeight(
      theme.textTheme.labelSmall!,
      selected ? FontWeight.w700 : FontWeight.w600,
    );
    final localizations = MaterialLocalizations.of(context);

    return MergeSemantics(
      child: Semantics(
        role: SemanticsRole.tab,
        selected: selected,
        child: Semantics(
          enabled: true,
          button: true,
          child: Stack(
            alignment: Alignment.center,
            fit: StackFit.passthrough,
            children: [
              Tooltip(
                message: widget.destination.label,
                verticalOffset: 42,
                preferBelow: false,
                excludeFromSemantics: true,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: _shape,
                    border: _focused
                        ? Border.all(color: scheme.primary, width: 3)
                        : null,
                  ),
                  child: AnimatedContainer(
                    duration: duration,
                    constraints: const BoxConstraints(minHeight: _minHeight),
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primaryContainer
                          : AppColors.transparent,
                      borderRadius: _shape,
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        borderRadius: _shape,
                        onTap: widget.onTap,
                        onFocusChange: (focused) =>
                            setState(() => _focused = focused),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 6,
                          ),
                          child: TweenAnimationBuilder<Color?>(
                            tween: ColorTween(end: foreground),
                            duration: duration,
                            builder: (context, color, _) => Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              spacing: 2,
                              children: [
                                Icon(
                                  selected
                                      ? widget.destination.selectedIcon
                                      : widget.destination.icon,
                                  size: _iconSize,
                                  color: color,
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    widget.destination.label,
                                    maxLines: 1,
                                    style: labelStyle.copyWith(color: color),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!kIsWeb)
                Semantics(
                  label: localizations.tabLabel(
                    tabIndex: widget.index + 1,
                    tabCount: widget.count,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
