import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/shared/providers/airing_refresh_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shell that hosts the floating navigation bar with tab state preservation.
///
/// Uses [StatefulShellRoute.indexedStack] to keep all tabs alive. The header
/// carries the page title, the search button and, on the Airing tab, the
/// schedule refresh button. The bar floats on a rounded card; the page ends
/// above it, so no content is ever hidden behind it.
class HomePage extends ConsumerWidget {
  const new({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _airingIndex = 1;

  static const _titles = ['Library', 'Airing', 'Calendar', 'Profile'];

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Home',
    ),
    NavigationDestination(
      icon: Icon(Icons.tv_outlined),
      selectedIcon: Icon(Icons.tv),
      label: 'Airing',
    ),
    NavigationDestination(
      icon: Icon(Icons.calendar_month_outlined),
      selectedIcon: Icon(Icons.calendar_month),
      label: 'Calendar',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Profile',
    ),
  ];

  Future<void> _refreshAiring(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(airingRefreshProvider.notifier).refresh();
    final message = airingRefreshMessage(result);
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final index = navigationShell.currentIndex;
    final refreshing = ref.watch(airingRefreshProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[index]),
        titleTextStyle: theme.textTheme.headlineLarge,
        titleSpacing: AppSpacing.page,
        actions: [
          if (index == _airingIndex)
            IconButton(
              tooltip: 'Refresh',
              iconSize: 22,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              icon: refreshing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              onPressed: refreshing ? null : () => _refreshAiring(context, ref),
            ),
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.xs,
              right: AppSpacing.page,
            ),
            child: IconButton.filledTonal(
              tooltip: 'Search',
              iconSize: 22,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              icon: const Icon(Icons.search),
              onPressed: () => context.pushNamed('search'),
            ),
          ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: _FloatingNavBar(
        selectedIndex: index,
        onSelected: navigationShell.goBranch,
        destinations: _destinations,
      ),
    );
  }
}

/// The navigation bar as a card that floats [AppSpacing.lg] from the screen
/// edges: card fill, one soft shadow, the selected destination tinted by the
/// navigation bar theme and every label always visible.
class _FloatingNavBar extends StatelessWidget {
  const new({
    required this.selectedIndex,
    required this.onSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<NavigationDestination> destinations;

  static const _radius = 30.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    const shape = BorderRadius.all(Radius.circular(_radius));

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          0,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: shape,
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: dark ? 0.50 : 0.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
              BoxShadow(
                color: scheme.shadow.withValues(alpha: dark ? 0.50 : 0.13),
                blurRadius: 44,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: shape,
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: NavigationBar(
                backgroundColor: AppColors.transparent,
                elevation: 0,
                selectedIndex: selectedIndex,
                onDestinationSelected: onSelected,
                destinations: destinations,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
