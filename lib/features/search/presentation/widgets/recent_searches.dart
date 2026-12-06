import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

/// The queries searched last, shown while the search field is empty.
class RecentSearches extends StatelessWidget {
  const new({
    required this.queries,
    required this.onSelected,
    required this.onRemoved,
    required this.onClear,
    super.key,
  });

  final List<String> queries;
  final ValueChanged<String> onSelected;
  final ValueChanged<String> onRemoved;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page + AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.sm,
            0,
          ),
          child: Row(
            children: [
              const Expanded(
                child: SectionHeader('Recent searches', bottomPadding: 0),
              ),
              TextButton(onPressed: onClear, child: const Text('Clear')),
            ],
          ),
        ),
        for (final (index, query) in queries.indexed) ...[
          if (index > 0)
            const Divider(indent: AppSpacing.page, endIndent: AppSpacing.page),
          _RecentSearchRow(
            query: query,
            onTap: () => onSelected(query),
            onRemove: () => onRemoved(query),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _RecentSearchRow extends StatelessWidget {
  const new({required this.query, required this.onTap, required this.onRemove});

  final String query;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.page,
            right: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  Icons.history_rounded,
                  size: 22,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  query,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
