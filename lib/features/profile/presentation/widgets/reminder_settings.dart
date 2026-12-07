import 'dart:async';

import 'package:animal/features/profile/presentation/widgets/profile_icon_tile.dart';
import 'package:animal/shared/providers/anime_notification_providers.dart';
import 'package:animal/shared/providers/reminder_settings_providers.dart';
import 'package:animal/shared/widgets/menu_pill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The two Settings rows for reminders: how long before an episode they ring,
/// and whether every airing anime in Watching is followed.
class ReminderSettingsRows extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(reminderSettingsProvider);
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          horizontalTitleGap: 12,
          minTileHeight: 64,
          leading: const ProfileIconTile(icon: Icons.alarm),
          title: Text('Reminder lead time', style: theme.textTheme.titleSmall),
          subtitle: Text(
            '${settings.leadMinutes} minutes',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: MenuPill<int>(
            tooltip: 'Choose lead time',
            value: settings.leadMinutes,
            values: ReminderSettings.leadOptions,
            labelOf: (minutes) => '$minutes min',
            onSelected: (minutes) => unawaited(
              ref
                  .read(animeNotificationProvider.notifier)
                  .setLeadMinutes(minutes),
            ),
          ),
        ),
        const Divider(height: 1, indent: 52),
        ListTileTheme.merge(
          horizontalTitleGap: 12,
          minTileHeight: 64,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: settings.followWatching,
            onChanged: (value) => unawaited(_follow(context, ref, value)),
            secondary: const ProfileIconTile(
              icon: Icons.notifications_active_outlined,
            ),
            title: Text(
              "Follow what I'm watching",
              style: theme.textTheme.titleSmall,
            ),
            subtitle: Text(
              'Reminders for every airing anime in Watching',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _follow(BuildContext context, WidgetRef ref, bool value) async {
    final result = await ref
        .read(animeNotificationProvider.notifier)
        .setFollowWatching(value: value);
    if (result != NotificationToggleResult.permissionDenied) return;
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(NotificationToggleResult.permissionDeniedMessage),
      ),
    );
  }
}
