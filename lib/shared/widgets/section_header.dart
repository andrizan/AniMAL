import 'package:material_ui/material_ui.dart';

class SectionHeader extends StatelessWidget {
  const new(this.title, {super.key, this.trailing, this.bottomPadding = 8});

  final String title;
  final String? trailing;
  final double bottomPadding;

  /// The caption on the right of a heading, such as a count of titles.
  static TextStyle countStyle(ThemeData theme) =>
      theme.textTheme.labelMedium!.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (trailing != null) Text(trailing!, style: countStyle(theme)),
        ],
      ),
    );
  }
}
