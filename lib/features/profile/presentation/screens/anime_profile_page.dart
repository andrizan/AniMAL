import 'dart:async';

import 'package:animal/core/config/env.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/utils/link_settings.dart';
import 'package:animal/core/utils/version_utils.dart';
import 'package:animal/features/profile/presentation/widgets/accent_swatches.dart';
import 'package:animal/features/profile/presentation/widgets/api_status_section.dart';
import 'package:animal/features/profile/presentation/widgets/profile_header.dart';
import 'package:animal/features/profile/presentation/widgets/profile_icon_tile.dart';
import 'package:animal/features/profile/presentation/widgets/profile_sections.dart';
import 'package:animal/features/profile/presentation/widgets/reminder_settings.dart';
import 'package:animal/features/profile/providers/profile_providers.dart';
import 'package:animal/shared/providers/theme_providers.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:animal/shared/widgets/markdown_body.dart';
import 'package:animal/shared/widgets/section_card.dart';
import 'package:animal/shared/widgets/tonal_button.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Profile page showing real user info from MyAnimeList.
class AnimeProfilePage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn =
        ref.watch(authControllerProvider) == AuthStatus.authenticated;
    final themeMode = ref.watch(themeModeProvider);
    final accent = ref.watch(accentProvider);
    final amoled = ref.watch(amoledProvider);
    final statusColors = StatusColors.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.md,
        AppSpacing.page,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (signedIn)
            ..._accountSections(context, ref)
          else
            const _SignInCard(),
          const ApiStatusSection(),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: 'Settings',
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.language,
                  title: 'MyAnimeList Account',
                  subtitle: signedIn ? 'Connected' : 'Tap to login',
                  trailing: signedIn
                      ? InfoChip(
                          label: 'Active',
                          icon: Icons.check_circle,
                          color: statusColors.onAiringContainer,
                          background: statusColors.airingContainer,
                          dense: true,
                        )
                      : const _Chevron(),
                  onTap: () {
                    if (!signedIn) unawaited(context.pushNamed('login'));
                  },
                ),
                const _SettingsDivider(),
                _SettingsRow(
                  icon: themeMode == ThemeMode.dark
                      ? Icons.dark_mode
                      : Icons.light_mode,
                  title: 'Theme',
                  subtitle: 'Light or dark',
                  trailing: SegmentedButton<ThemeMode>(
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.standard,
                    ),
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (selection) => ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(selection.first),
                  ),
                ),
                const _SettingsDivider(),
                _SettingsRow(
                  icon: Icons.palette_outlined,
                  title: 'Accent',
                  subtitle: accent.label,
                  footer: AccentSwatches(
                    selected: accent,
                    onSelected: ref.read(accentProvider.notifier).setAccent,
                  ),
                ),
                const _SettingsDivider(),
                _SettingsSwitchRow(
                  icon: Icons.contrast,
                  title: 'Pure black',
                  subtitle: 'Darker backgrounds for OLED screens',
                  value: amoled,
                  onChanged: (value) =>
                      ref.read(amoledProvider.notifier).setAmoled(value: value),
                ),
                const _SettingsDivider(),
                const ReminderSettingsRows(),
                if (defaultTargetPlatform == TargetPlatform.android) ...[
                  const _SettingsDivider(),
                  _SettingsRow(
                    icon: Icons.link,
                    title: 'MyAnimeList links',
                    subtitle: 'Open anime pages from the browser here',
                    trailing: const _Chevron(),
                    onTap: () => unawaited(_openLinkSettings(context)),
                  ),
                ],
                const _SettingsDivider(),
                _SettingsRow(
                  icon: Icons.info_outline,
                  title: 'About',
                  subtitle: 'AniMAL',
                  trailing: const _Chevron(),
                  onTap: () async {
                    final packageInfo = await PackageInfo.fromPlatform();
                    if (!context.mounted) return;
                    showAboutDialog(
                      context: context,
                      applicationName: 'AniMAL',
                      applicationVersion: 'v${packageInfo.version}',
                      applicationLegalese: 'Unofficial MyAnimeList client',
                    );
                  },
                ),
                const _SettingsDivider(),
                const _SettingsRow(
                  icon: Icons.code,
                  title: 'GitHub',
                  subtitle: 'View source code',
                  trailing: _Chevron(),
                  onTap: _launchGitHub,
                ),
                const _SettingsDivider(),
                _SettingsRow(
                  icon: Icons.system_update,
                  title: 'Check for Update',
                  subtitle: 'Check latest release',
                  trailing: const _Chevron(),
                  onTap: () =>
                      _checkForUpdate(context, ref.read(latestReleaseProvider)),
                ),
              ],
            ),
          ),
          if (signedIn) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: TonalButton(
                onPressed: () async {
                  await ref.read(authControllerProvider.notifier).logout();
                  if (context.mounted) {
                    showAppSnackBar(
                      context,
                      'Logged out',
                      kind: AppSnackKind.success,
                    );
                  }
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  elevation: 0,
                  backgroundColor: statusColors.droppedContainer,
                  foregroundColor: statusColors.onDroppedContainer,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.logout, size: 20),
                    SizedBox(width: AppSpacing.sm),
                    Text('Logout'),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _accountSections(BuildContext context, WidgetRef ref) {
    final asyncUser = ref.watch(userInfoProvider);
    final user = asyncUser.value;
    final stats = user?.animeStatistics;

    return [
      asyncUser.when(
        skipLoadingOnReload: true,
        loading: () => const ProfileHeaderPlaceholder(),
        error: (error, _) =>
            ProfileHeaderError(onRetry: () => ref.invalidate(userInfoProvider)),
        data: (user) =>
            user == null ? const SizedBox.shrink() : ProfileHeader(user: user),
      ),
      if (stats != null) ...[
        const SizedBox(height: AppSpacing.md),
        LibrarySection(stats: stats),
        const SizedBox(height: AppSpacing.md),
        TimeInvestedSection(stats: stats),
      ],
      if (user != null) ...[
        const SizedBox(height: AppSpacing.md),
        const InsightsSection(),
      ],
      const SizedBox(height: AppSpacing.md),
    ];
  }
}

class _SettingsRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.footer,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tile = ListTile(
      contentPadding: EdgeInsets.zero,
      horizontalTitleGap: 12,
      minTileHeight: 64,
      leading: ProfileIconTile(icon: icon),
      title: Text(title, style: theme.textTheme.titleSmall),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: trailing,
      onTap: onTap,
    );
    if (footer == null) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [tile, footer!],
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      horizontalTitleGap: 12,
      minTileHeight: 64,
      value: value,
      onChanged: onChanged,
      secondary: ProfileIconTile(icon: icon),
      title: Text(title, style: theme.textTheme.titleSmall),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => const Divider(height: 1, indent: 52);
}

class _Chevron extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Icon(
    Icons.chevron_right,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}

class _SignInCard extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: SectionCard(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              Icon(
                Icons.account_circle_outlined,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text('Connect MyAnimeList', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Log in to see your library stats and charts.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => unawaited(context.pushNamed('login')),
                child: const Text('Log in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _openLinkSettings(BuildContext context) async {
  if (await openLinkSettings() || !context.mounted) return;
  showAppSnackBar(context, 'Could not open the link settings');
}

Future<void> _launchGitHub() async {
  final url = Uri.parse(Env.githubRepoUrl);
  if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
    throw Exception('Could not launch $url');
  }
}

Future<void> _checkForUpdate(
  BuildContext context,
  Future<Map<String, dynamic>?> Function() fetchRelease,
) async {
  try {
    final packageInfo = await PackageInfo.fromPlatform();
    final currentVersion = packageInfo.version;

    final data = await fetchRelease();
    if (!context.mounted) return;
    if (data == null) {
      showAppSnackBar(context, 'Could not check for updates');
      return;
    }

    final tagName = (data['tag_name'] as String?) ?? '';
    final latestVersion = tagName.replaceFirst('v', '');
    final htmlUrl = (data['html_url'] as String?) ?? '';
    final body = (data['body'] as String?) ?? '';

    if (!context.mounted) return;

    if (!isNewerVersion(latestVersion, currentVersion)) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Up to Date'),
          content: Text(
            'You are running the latest version (v$currentVersion).',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Update Available'),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('v$currentVersion → v$latestVersion'),
              if (body.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(ctx).height * 0.6,
                    ),
                    child: SingleChildScrollView(child: MarkdownBody(body)),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                unawaited(
                  launchUrl(
                    Uri.parse(htmlUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                );
              },
              child: const Text('Download'),
            ),
          ],
        ),
      );
    }
  } on Exception catch (e) {
    if (!context.mounted) return;
    showAppSnackBar(context, 'Failed to check update: $e');
  }
}
