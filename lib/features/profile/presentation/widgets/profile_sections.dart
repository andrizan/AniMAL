import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:animal/core/utils/format_utils.dart';
import 'package:animal/data/models/mal_user.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/profile/domain/entities/profile_insights.dart';
import 'package:animal/features/profile/presentation/widgets/profile_charts.dart';
import 'package:animal/features/profile/presentation/widgets/year_recap_card.dart';
import 'package:animal/features/profile/providers/profile_providers.dart';
import 'package:animal/shared/providers/anime_list_providers.dart';
import 'package:animal/shared/widgets/section_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _topGenreCount = 6;

/// The donut is drawn 146px across inside a 168px box, as on the canvas.
const _donutBox = 168.0;
const _donutSize = 146.0;

Color _statusColor(BuildContext context, WatchStatus status) {
  final colors = StatusColors.of(context);
  return switch (status) {
    WatchStatus.watching => colors.listWatching,
    WatchStatus.completed => colors.listCompleted,
    WatchStatus.onHold => colors.listOnHold,
    WatchStatus.dropped => colors.listDropped,
    WatchStatus.planToWatch => colors.listPlanToWatch,
  };
}

int _statusCount(AnimeStatistics stats, WatchStatus status) =>
    switch (status) {
      WatchStatus.watching => stats.numItemsWatching,
      WatchStatus.completed => stats.numItemsCompleted,
      WatchStatus.onHold => stats.numItemsOnHold,
      WatchStatus.dropped => stats.numItemsDropped,
      WatchStatus.planToWatch => stats.numItemsPlanToWatch,
    } ??
    0;

class LibrarySection extends StatelessWidget {
  const new({required this.stats, super.key});

  final AnimeStatistics stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = {
      for (final status in WatchStatus.values)
        status: _statusCount(stats, status),
    };
    final sum = counts.values.fold<int>(0, (a, b) => a + b);
    final total = stats.numItems ?? sum;

    return SectionCard(
      title: 'Library',
      trailing: '${formatCount(total)} anime',
      child: Column(
        children: [
          SizedBox.square(
            dimension: _donutBox,
            child: Center(
              child: DonutChart(
                size: _donutSize,
                strokeWidth: 24,
                semanticsLabel: [
                  for (final s in WatchStatus.values) '${s.label} ${counts[s]}',
                ].join(', '),
                segments: [
                  for (final status in WatchStatus.values)
                    ChartSegment(
                      label: status.label,
                      value: counts[status]!.toDouble(),
                      color: _statusColor(context, status),
                    ),
                ],
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatCount(total),
                      style: theme.textTheme.headlineMedium,
                    ),
                    Text(
                      'anime',
                      style: AppTextStyles.withWeight(
                        theme.textTheme.labelSmall!,
                        FontWeight.w600,
                      ).copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final status in WatchStatus.values)
            _LegendRow(
              color: _statusColor(context, status),
              label: status.label,
              count: counts[status]!,
              percent: sum > 0 ? counts[status]! * 100 / sum : 0,
            ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const new({
    required this.color,
    required this.label,
    required this.count,
    required this.percent,
  });

  final Color color;
  final String label;
  final int count;
  final double percent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = AppTextStyles.withWeight(
      theme.textTheme.bodyMedium!,
      FontWeight.w600,
    );
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          Text(formatCount(count), style: style),
          const SizedBox(width: AppSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 38),
            child: Text(
              '${percent.round()}%',
              textAlign: TextAlign.end,
              style: style.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class TimeInvestedSection extends StatelessWidget {
  const new({required this.stats, super.key});

  final AnimeStatistics stats;

  @override
  Widget build(BuildContext context) {
    final days = <WatchStatus, double>{
      WatchStatus.completed: stats.numDaysCompleted ?? 0,
      WatchStatus.watching: stats.numDaysWatching ?? 0,
      WatchStatus.onHold: stats.numDaysOnHold ?? 0,
      WatchStatus.dropped: stats.numDaysDropped ?? 0,
    };
    final sum = days.values.fold<double>(0, (a, b) => a + b);
    if (sum <= 0) return const SizedBox.shrink();
    final hours = ((stats.numDaysWatched ?? sum) * 24).round();
    final rows = days.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SectionCard(
      title: 'Time invested',
      trailing: '${formatCount(hours)} hours',
      child: HorizontalBars(
        color: StatusColors.of(context).mark,
        rowGap: 6,
        bars: [
          for (final row in rows)
            BarDatum(
              label: row.key.label,
              value: row.value,
              color: _statusColor(context, row.key),
              valueLabel: '${row.value.toStringAsFixed(1)} d',
              semanticsLabel:
                  '${row.key.label}, ${row.value.toStringAsFixed(1)} days',
            ),
        ],
      ),
    );
  }
}

class InsightsSection extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(profileInsightsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _InsightsHeading(),
        const SizedBox(height: AppSpacing.md),
        insights.when(
          skipLoadingOnReload: true,
          loading: () => const SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(),
                SizedBox(height: AppSpacing.md),
                Text('Analyzing your list...'),
              ],
            ),
          ),
          error: (error, _) => SectionCard(
            child: Row(
              children: [
                Icon(
                  Icons.error_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: AppSpacing.md),
                const Expanded(child: Text("Couldn't load your list insights")),
                TextButton(
                  onPressed: () => _reloadLists(ref),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          data: (data) {
            if (data.totalCount == 0) {
              return const SectionCard(
                child: Text(
                  'Add anime to your lists to see score, genre and activity '
                  'charts.',
                ),
              );
            }
            return Column(
              children: [
                _ScoreCard(insights: data),
                if (data.genres.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _GenresCard(insights: data),
                ],
                if (data.formats.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _FormatsCard(insights: data),
                ],
                if (data.activityTotal > 0) ...[
                  const SizedBox(height: AppSpacing.md),
                  _ActivityCard(insights: data),
                ],
                if (ref.watch(recapYearsProvider).isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  const YearRecapCard(),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  void _reloadLists(WidgetRef ref) {
    for (final status in WatchStatus.values) {
      ref.invalidate(userAnimeListProvider(status));
    }
  }
}

class _InsightsHeading extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, left: AppSpacing.xs),
      child: Semantics(
        header: true,
        child: Text(
          'Insights',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const new({required this.insights});

  final ProfileInsights insights;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rated = insights.ratedCount;
    final top = insights.mostGivenScore;

    return SectionCard(
      title: 'Score distribution',
      trailing: '${formatCount(rated)} rated',
      child: rated == 0
          ? Text(
              'Rate anime to see how you score them.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BarChart(
                  height: 126,
                  color: StatusColors.of(context).mark,
                  highlightColor: theme.colorScheme.primary,
                  showCounts: false,
                  bars: [
                    for (var i = 0; i < insights.scoreCounts.length; i++)
                      BarDatum(
                        label: '${i + 1}',
                        value: insights.scoreCounts[i],
                        highlight: top == i + 1,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Most given score: $top '
                  '(${insights.scoreCounts[top! - 1]} titles)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}

class _GenresCard extends StatelessWidget {
  const new({required this.insights});

  final ProfileInsights insights;

  @override
  Widget build(BuildContext context) {
    final top = insights.genres.take(_topGenreCount).toList();
    return SectionCard(
      title: 'Top genres',
      trailing: '${insights.genres.length} genres',
      child: HorizontalBars(
        color: StatusColors.of(context).mark,
        highlightColor: Theme.of(context).colorScheme.primary,
        bars: [
          for (final (i, g) in top.indexed)
            BarDatum(label: g.label, value: g.count, highlight: i == 0),
        ],
      ),
    );
  }
}

class _FormatsCard extends StatelessWidget {
  const new({required this.insights});

  final ProfileInsights insights;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = StatusColors.of(context);
    final palette = [
      colors.listWatching,
      colors.listCompleted,
      colors.listOnHold,
      colors.listDropped,
      colors.listPlanToWatch,
    ];
    Color colorAt(int i) =>
        i < palette.length ? palette[i] : theme.colorScheme.onSurfaceVariant;

    return SectionCard(
      title: 'Formats',
      trailing: '${insights.formats.length} types',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedBar(
            segments: [
              for (var i = 0; i < insights.formats.length; i++)
                ChartSegment(
                  label: insights.formats[i].label,
                  value: insights.formats[i].count.toDouble(),
                  color: colorAt(i),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              for (var i = 0; i < insights.formats.length; i++)
                ChartLegendItem(
                  color: colorAt(i),
                  label: insights.formats[i].label,
                  value: formatCount(insights.formats[i].count),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const new({required this.insights});

  final ProfileInsights insights;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final months = insights.activity;
    var busiest = 0;
    for (var i = 1; i < months.length; i++) {
      if (months[i].count > months[busiest].count) busiest = i;
    }

    return SectionCard(
      title: 'Activity',
      trailing: 'Last 12 months',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BarChart(
            height: 118,
            color: StatusColors.of(context).mark,
            highlightColor: theme.colorScheme.primary,
            showCounts: false,
            bars: [
              for (var i = 0; i < months.length; i++)
                BarDatum(
                  label: shortMonthName(months[i].month.month),
                  value: months[i].count,
                  highlight: i == busiest,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Titles by last update · busiest: '
            '${shortMonthName(months[busiest].month.month)} '
            '(${months[busiest].count})',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
