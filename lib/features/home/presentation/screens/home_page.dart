import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/features/home/presentation/widgets/home_nav_bar.dart';
import 'package:animal/shared/providers/airing_refresh_providers.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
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

  static const _destinations = <HomeNavDestination>[
    HomeNavDestination(
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
      label: 'Home',
    ),
    HomeNavDestination(
      icon: Icons.tv_outlined,
      selectedIcon: Icons.tv,
      label: 'Airing',
    ),
    HomeNavDestination(
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month,
      label: 'Calendar',
    ),
    HomeNavDestination(
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
      label: 'Profile',
    ),
  ];

  Future<void> _refreshAiring(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(airingRefreshProvider.notifier).refresh();
    final message = airingRefreshMessage(result);
    if (message == null || !context.mounted) return;
    showAppSnackBar(context, message, duration: const Duration(seconds: 2));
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
      bottomNavigationBar: HomeNavBar(
        selectedIndex: index,
        onSelected: navigationShell.goBranch,
        destinations: _destinations,
      ),
    );
  }
}
