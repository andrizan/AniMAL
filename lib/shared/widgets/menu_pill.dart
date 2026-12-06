import 'package:animal/core/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

/// A pill that opens a menu of [values] and shows the current one. It is
/// drawn 40px tall inside a 48px hit area, with a check on the current choice
/// in the menu. An [active] pill, one whose choice narrows something down, is
/// filled with the primary container.
class MenuPill<T extends Object> extends StatelessWidget {
  const new({
    required this.tooltip,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.onSelected,
    super.key,
    this.active = false,
  });

  final String tooltip;
  final T value;
  final List<T> values;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = active
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    return PopupMenuButton<T>(
      tooltip: tooltip,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final v in values)
          PopupMenuItem<T>(
            value: v,
            child: Row(
              children: [
                Expanded(child: Text(labelOf(v))),
                if (v == value)
                  Icon(Icons.check_rounded, size: 18, color: scheme.primary),
              ],
            ),
          ),
      ],
      child: SizedBox(
        height: 48,
        child: Center(
          widthFactor: 1,
          child: Card(
            color: active ? scheme.primaryContainer : null,
            margin: EdgeInsets.zero,
            shape: const StadiumBorder(),
            child: Container(
              height: 40,
              padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    labelOf(value),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: active ? scheme.onPrimaryContainer : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(Icons.expand_more_rounded, size: 18, color: foreground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
