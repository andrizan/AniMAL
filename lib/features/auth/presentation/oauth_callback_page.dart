import 'dart:async';

import 'package:animal/core/providers.dart';
import 'package:animal/core/storage/secure_token_storage.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Handles the OAuth callback from MyAnimeList.
///
/// Receives the authorization [code] and [state] from the redirect URL,
/// validates the state, exchanges the code for tokens, then navigates to home.
class OAuthCallbackPage extends ConsumerStatefulWidget {
  const new({super.key, this.code, this.state});

  final String? code;
  final String? state;

  @override
  ConsumerState<OAuthCallbackPage> createState() => _OAuthCallbackPageState();
}

class _OAuthCallbackPageState extends ConsumerState<OAuthCallbackPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_handleCallback());
    });
  }

  Future<void> _handleCallback() async {
    final code = widget.code;

    if (code == null || code.isEmpty) {
      if (mounted) _showErrorAndReturn('No authorization code received');
      return;
    }

    final tokenStorage = ref.read(tokenStorageProvider);
    final validState = await _validateState(tokenStorage);
    if (!validState) {
      if (mounted) _showErrorAndReturn('Invalid OAuth state');
      return;
    }

    try {
      await ref.read(authControllerProvider.notifier).exchangeCode(code);
      await tokenStorage.clearOAuthState();

      if (mounted) {
        showAppSnackBar(
          context,
          'Login successful!',
          kind: AppSnackKind.success,
        );
        context.go('/home');
      }
    } on Exception catch (e) {
      if (mounted) _showErrorAndReturn('Login failed: $e');
    }
  }

  Future<bool> _validateState(SecureTokenStorage tokenStorage) async {
    final returnedState = widget.state;
    if (returnedState == null || returnedState.isEmpty) return false;
    final storedState = await tokenStorage.getOAuthState();
    if (storedState == null || storedState.isEmpty) return false;
    return returnedState == storedState;
  }

  void _showErrorAndReturn(String message) {
    showAppSnackBar(context, message);
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.lg + AppSpacing.xs),
            Text(
              'Logging in to MyAnimeList…',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
