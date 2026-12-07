import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/data/anilist/anilist_client.dart'
    show AniListWorksSource;
import 'package:animal/features/detail/presentation/widgets/profile_hero.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/widgets/error_view.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:animal/shared/widgets/works_sliver.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class StudioProfilePage extends ConsumerWidget {
  const new({required this.studioId, super.key});

  final int studioId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStudio = ref.watch(anilistStudioDetailProvider(studioId));
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return asyncStudio.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(
          message: 'Failed to load studio info',
          onRetry: () => ref.invalidate(anilistStudioDetailProvider(studioId)),
        ),
      ),
      data: (studio) {
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              ProfileSliverAppBar(
                name: studio.name,
                expandedHeight: profileHeroHeight,
                fade: false,
                visual: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [scheme.primaryContainer, scheme.surface],
                    ),
                  ),
                  child: Align(
                    alignment: const Alignment(0, -0.18),
                    child: Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(
                          AppRadius.sheet + AppSpacing.xs,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: scheme.shadow.withValues(alpha: 0.12),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.business_rounded,
                        size: 48,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.md,
                    AppSpacing.page,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          if (studio.isAnimationStudio)
                            InfoChip(
                              icon: Icons.movie_outlined,
                              label: 'Animation Studio',
                              color: scheme.onPrimaryContainer,
                              background: scheme.primaryContainer,
                            ),
                          if (studio.favourites != null)
                            InfoChip(
                              icon: Icons.favorite_border,
                              label: '${studio.favourites} favourites',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              WorksSliver(
                title: 'Works',
                source: AniListWorksSource.studio,
                id: studioId,
                onlyWithMalId: true,
              ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
            ],
          ),
        );
      },
    );
  }
}
