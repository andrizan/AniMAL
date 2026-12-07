import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:animal/data/models/season.dart';
import 'package:animal/features/seasonal/providers/seasonal_providers.dart';
import 'package:animal/shared/widgets/anime_card.dart';
import 'package:animal/shared/widgets/empty_view.dart';
import 'package:animal/shared/widgets/error_view.dart';
import 'package:animal/shared/widgets/pill_tab_bar.dart';
import 'package:animal/shared/widgets/tonal_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Calendar page showing 4 seasons + "Later" tab for a selected year.
///
/// Default year is the current year. Max year is current year + 1.
class AnimeSchedulePage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AnimeSchedulePage> createState() => _AnimeSchedulePageState();
}

class _AnimeSchedulePageState extends ConsumerState<AnimeSchedulePage>
    with SingleTickerProviderStateMixin {
  late int _selectedYear;
  late final TabController _seasonTabController;

  static final int _currentYear = DateTime.now().year;
  static const List<Season> _seasons = [
    Season.winter,
    Season.spring,
    Season.summer,
    Season.fall,
  ];

  static const _seasonLabels = ['Winter', 'Spring', 'Summer', 'Fall', 'Later'];

  static const List<IconData> _seasonIcons = [
    Icons.ac_unit,
    Icons.local_florist,
    Icons.wb_sunny,
    Icons.park,
    Icons.schedule,
  ];

  @override
  void initState() {
    super.initState();
    _selectedYear = _currentYear;
    _seasonTabController = TabController(
      length: _seasonLabels.length,
      vsync: this,
      initialIndex: _currentSeasonIndex,
    );
  }

  int get _currentSeasonIndex {
    final now = DateTime.now();
    return _seasons.indexOf(Season.fromDate(now));
  }

  @override
  void dispose() {
    _seasonTabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        // Year selector
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Previous year',
                onPressed: _selectedYear > _currentYear - 50
                    ? () => setState(() => _selectedYear--)
                    : null,
              ),
              const SizedBox(width: AppSpacing.sm),
              TonalButton(
                onPressed: () => _showYearPicker(context),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(64, 48),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    0,
                    AppSpacing.md,
                    0,
                  ),
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$_selectedYear',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(Icons.expand_more_rounded, size: 20),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.filledTonal(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Next year',
                onPressed: _selectedYear < _currentYear + 1
                    ? () => setState(() => _selectedYear++)
                    : null,
              ),
            ],
          ),
        ),

        // Season + Later tabs
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xs,
          ),
          child: PillTabBar(
            controller: _seasonTabController,
            scrollable: false,
            segmented: true,
            labels: _seasonLabels,
            icons: _seasonIcons,
          ),
        ),

        // Tab content
        Expanded(
          child: TabBarView(
            controller: _seasonTabController,
            children: [
              ..._seasons.map((season) {
                return _SeasonAnimeList(year: _selectedYear, season: season);
              }),
              const _LaterAnimeList(),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showYearPicker(BuildContext context) async {
    const totalYears = 52; // 50 years back + current + next
    final selectedIndex = _selectedYear - (_currentYear - 50);

    final scrollController = ScrollController(
      initialScrollOffset: (selectedIndex * 48.0) - 150,
    );

    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Select Year'),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 300,
            child: ListView.builder(
              controller: scrollController,
              itemCount: totalYears,
              itemBuilder: (context, i) {
                final theme = Theme.of(context);
                final year = _currentYear - 50 + i;
                final isSelected = year == _selectedYear;
                return ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  title: Text(
                    '$year',
                    style:
                        (isSelected
                                ? theme.textTheme.titleMedium
                                : theme.textTheme.bodyLarge)
                            ?.copyWith(
                              fontWeight: isSelected ? FontWeight.w800 : null,
                            ),
                  ),
                  trailing: isSelected ? const Icon(Icons.check) : null,
                  selected: isSelected,
                  selectedColor: theme.colorScheme.onPrimaryContainer,
                  selectedTileColor: theme.colorScheme.primaryContainer,
                  onTap: () => Navigator.pop(ctx, year),
                );
              },
            ),
          ),
        );
      },
    );

    scrollController.dispose();

    if (picked != null) {
      setState(() => _selectedYear = picked);
    }
  }
}

/// Displays anime for a specific year/season grouped by broadcast day.
class _SeasonAnimeList extends ConsumerWidget {
  const new({required this.year, required this.season});

  final int year;
  final Season season;

  static const _days = <String>[
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  static const _dayLabels = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(refreshSeasonalAnimeProvider)((
        year: year,
        season: season,
      ));
    } on Exception catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Refresh failed, showing cached data'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final params = (year: year, season: season);
    final asyncAnime = ref.watch(groupedSeasonalAnimeProvider(params));

    return asyncAnime.when(
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ErrorView(
        message: 'Failed to load ${season.label} $year',
        onRetry: () => ref.invalidate(animeScheduleProvider(params)),
      ),
      data: (result) {
        final grouped = result.grouped;
        final noBroadcast = result.noBroadcast;
        final hasAny =
            grouped.values.any((l) => l.isNotEmpty) || noBroadcast.isNotEmpty;
        if (!hasAny) {
          return RefreshIndicator(
            onRefresh: () => _refresh(context, ref),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.6,
                child: EmptyView(
                  icon: Icons.calendar_month_outlined,
                  message: 'No anime for ${season.label} $year',
                ),
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => _refresh(context, ref),
          child: CustomScrollView(
            slivers: [
              // Anime grouped by day
              for (int i = 0; i < _days.length; i++) ...[
                if (grouped[_days[i]]!.isNotEmpty) ...[
                  SliverToBoxAdapter(child: _DayHeader(day: _dayLabels[i])),
                  SliverList.builder(
                    itemCount: grouped[_days[i]]!.length,
                    itemBuilder: (context, index) {
                      final anime = grouped[_days[i]]![index];
                      return AnimeCard(anime: anime);
                    },
                  ),
                ],
              ],

              // Anime without broadcast info
              if (noBroadcast.isNotEmpty) ...[
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.sm),
                ),
                SliverList.builder(
                  itemCount: noBroadcast.length,
                  itemBuilder: (context, index) {
                    return AnimeCard(anime: noBroadcast[index]);
                  },
                ),
              ],

              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
            ],
          ),
        );
      },
    );
  }
}

/// "Later" tab — upcoming anime that have no start date yet.
class _LaterAnimeList extends ConsumerWidget {
  const new();

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(refreshUndatedAnimeProvider)();
    } on Exception catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Refresh failed, showing cached data'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncAnime = ref.watch(undatedAnimeProvider);

    return asyncAnime.when(
      skipLoadingOnReload: true,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ErrorView(
        message: 'Failed to load upcoming anime',
        onRetry: () => ref.invalidate(undatedAnimeProvider),
      ),
      data: (animeList) {
        if (animeList.isEmpty) {
          return RefreshIndicator(
            onRefresh: () => _refresh(context, ref),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.6,
                child: const EmptyView(
                  icon: Icons.schedule,
                  message: 'No anime without a start date',
                ),
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => _refresh(context, ref),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            itemCount: animeList.length,
            itemBuilder: (context, index) {
              return AnimeCard(anime: animeList[index]);
            },
          ),
        );
      },
    );
  }
}

class _DayHeader extends StatelessWidget {
  const new({required this.day});

  final String day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page + AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.page,
        AppSpacing.sm,
      ),
      child: Semantics(
        header: true,
        child: Text(
          day.toUpperCase(),
          semanticsLabel: day,
          style:
              AppTextStyles.withWeight(
                theme.textTheme.labelMedium!,
                FontWeight.w800,
              ).copyWith(
                letterSpacing: 1.3,
                color: theme.colorScheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}
