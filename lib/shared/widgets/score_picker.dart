import 'package:animal/core/theme/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

const double _keyRadius = 14;

/// Ten score keys in two rows of five. Tapping the selected score clears it
/// (0). The chosen key is the only filled block.
///
/// With a [label] the hint sits beside it above the keys instead of under
/// them, which saves a line.
class ScorePicker extends StatelessWidget {
  const new({
    required this.value,
    required this.onChanged,
    super.key,
    this.enabled = true,
    this.label,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final bool enabled;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hint = Text(
      value == 0 ? 'Not rated' : 'Tap the score again to clear it',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label case final label?) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Align(alignment: Alignment.centerRight, child: hint),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (final start in const [1, 6]) ...[
          if (start > 1) const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var n = start; n < start + 5; n++) ...[
                if (n > start) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _ScorePill(score: n, picker: this),
                ),
              ],
            ],
          ),
        ],
        if (label == null) ...[const SizedBox(height: AppSpacing.sm), hint],
      ],
    );
  }
}

class _ScorePill extends StatelessWidget {
  const new({required this.score, required this.picker});

  final int score;
  final ScorePicker picker;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = score == picker.value;
    final radius = BorderRadius.circular(_keyRadius);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Score $score',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.32),
                    blurRadius: 18,
                    spreadRadius: -8,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: selected ? scheme.primary : scheme.surfaceContainer,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: picker.enabled
                ? () => picker.onChanged(selected ? 0 : score)
                : null,
            child: SizedBox(
              height: 48,
              child: Center(
                child: Text(
                  '$score',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: selected ? scheme.onPrimary : scheme.onSurface,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
