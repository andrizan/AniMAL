import 'package:animal/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

const _dot = 40.0;

/// Round swatches, one per [AccentPreset], drawn in the colour the preset
/// has in the current brightness. They sit under the title of a settings row
/// and wrap when the card is too narrow for all four.
class AccentSwatches extends StatelessWidget {
  const new({required this.selected, required this.onSelected, super.key});

  final AccentPreset selected;
  final ValueChanged<AccentPreset> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 48),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final preset in AccentPreset.values)
            _Swatch(
              preset: preset,
              selected: preset == selected,
              onTap: () => onSelected(preset),
            ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const new({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AccentPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = preset.colorsFor(theme.brightness);
    final ring = theme.colorScheme.onSurface;

    return Tooltip(
      message: preset.label,
      excludeFromSemantics: true,
      child: MergeSemantics(
        child: Semantics(
          label: preset.label,
          child: IconButton(
            isSelected: selected,
            onPressed: onTap,
            icon: const SizedBox.shrink(),
            selectedIcon: const Icon(Icons.check_rounded),
            style:
                IconButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  fixedSize: const Size.square(_dot),
                  minimumSize: const Size.square(_dot),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.padded,
                  iconSize: 22,
                ).copyWith(
                  side: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.focused)
                        ? BorderSide(color: ring, width: 3)
                        : selected
                        ? BorderSide(color: ring, width: 2)
                        : null,
                  ),
                ),
          ),
        ),
      ),
    );
  }
}
