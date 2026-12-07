import 'dart:async';

import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:animal/features/auth/providers/auth_providers.dart';
import 'package:animal/shared/widgets/app_mark.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
import 'package:animal/shared/widgets/tonal_button.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Login page with MyAnimeList OAuth.
///
/// Launches the MAL consent screen in the browser. After the user
/// authorizes, MAL redirects to the app's callback URL which
/// exchanges the code for tokens.
class LoginPage extends ConsumerWidget {
  const new({super.key});

  static const _markSize = 112.0;
  static const _markLift = 30.0;
  static const _sectionGap = 18.0;
  static const _buttonsGap = 38.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl + AppSpacing.xs,
              AppSpacing.xxl,
              AppSpacing.xl + AppSpacing.xs,
              AppSpacing.xxl + _markLift,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // App mark
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_markSize * 36 / 104),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.brandGradient.last.withValues(
                          alpha: 0.28,
                        ),
                        blurRadius: 18,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: const AppMark(size: _markSize),
                ),
                const SizedBox(height: _sectionGap),

                // Wordmark
                Text.rich(
                  TextSpan(
                    text: 'Ani',
                    children: [
                      TextSpan(
                        text: 'MAL',
                        style: TextStyle(color: scheme.primary),
                      ),
                    ],
                  ),
                  style: theme.textTheme.displayLarge?.copyWith(height: 1.02),
                ),
                const SizedBox(height: 6),
                Text(
                  'Unofficial MyAnimeList client',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.withWeight(
                    theme.textTheme.titleMedium!,
                    FontWeight.w500,
                  ).copyWith(color: scheme.onSurfaceVariant, height: 1.5),
                ),
                const SizedBox(height: _buttonsGap),

                // Login button
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final controller = ref.read(
                        authControllerProvider.notifier,
                      );
                      final url = await controller.getAuthorizationUrl();

                      try {
                        final launched = await launchUrl(url);
                        if (!launched && context.mounted) {
                          _showUrlDialog(context, url.toString());
                        }
                      } on Exception {
                        if (context.mounted) {
                          _showUrlDialog(context, url.toString());
                        }
                      }
                    },
                    icon: const Icon(Icons.link),
                    label: const Text('Login with MyAnimeList'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Manual code entry (fallback)
                SizedBox(
                  width: double.infinity,
                  child: TonalButton(
                    onPressed: () => _showCodeInputDialog(context, ref),
                    child: const Text('Enter code manually'),
                  ),
                ),
                const SizedBox(height: _sectionGap),

                // Info text
                Text(
                  'You will be redirected to MyAnimeList to authorize '
                  'this app, then sent back here.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showUrlDialog(BuildContext context, String url) {
    final messenger = ScaffoldMessenger.of(context);
    final theme = Theme.of(context);

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Open URL'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Copy and open this URL in your browser:'),
            const SizedBox(height: AppSpacing.md),
            DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 14,
                ),
                child: SelectableText(url, style: theme.textTheme.bodySmall),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (ctx.mounted) Navigator.pop(ctx);
              showAppSnackBarOn(
                messenger,
                'Link copied',
                kind: AppSnackKind.copy,
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCodeInputDialog(BuildContext context, WidgetRef ref) async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _CodeInputDialog(),
    );
    if (code == null) return;
    try {
      await ref.read(authControllerProvider.notifier).exchangeCode(code);
      if (context.mounted) {
        showAppSnackBar(
          context,
          'Login successful!',
          kind: AppSnackKind.success,
        );
      }
    } on Exception catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, 'Login failed: $e');
      }
    }
  }
}

class _CodeInputDialog extends StatefulWidget {
  const new();

  @override
  State<_CodeInputDialog> createState() => _CodeInputDialogState();
}

class _CodeInputDialogState extends State<_CodeInputDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Enter Authorization Code'),
      content: TextField(
        controller: _controller,
        decoration: const InputDecoration(hintText: 'Paste the code from MAL'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final code = _controller.text.trim();
            if (code.isNotEmpty) Navigator.pop(context, code);
          },
          child: const Text('Submit'),
        ),
      ],
    );
  }
}
