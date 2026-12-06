import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/shared/widgets/state_tile.dart';
import 'package:material_ui/material_ui.dart';

class EmptyView extends StatelessWidget {
  const new({
    required this.icon,
    required this.message,
    super.key,
    this.hint,
    this.onRetry,
    this.actionLabel = 'Retry',
    this.actionIcon = Icons.refresh,
  });

  final IconData icon;
  final String message;
  final String? hint;
  final VoidCallback? onRetry;
  final String actionLabel;
  final IconData actionIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StateTile(icon: icon),
            const SizedBox(height: AppSpacing.lg),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (hint != null) ...[
              const SizedBox(height: AppSpacing.xs + 2),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: onRetry,
                icon: Icon(actionIcon),
                label: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
