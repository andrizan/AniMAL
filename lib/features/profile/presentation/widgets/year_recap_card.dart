import 'dart:async';

import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/utils/format_utils.dart';
import 'package:animal/features/profile/domain/entities/year_recap.dart';
import 'package:animal/features/profile/presentation/widgets/profile_charts.dart';
import 'package:animal/features/profile/presentation/widgets/profile_header.dart';
import 'package:animal/features/profile/providers/profile_providers.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:animal/shared/widgets/section_card.dart';
import 'package:animal/shared/widgets/section_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// How far the 48px year pill reaches above and below the 22px title, so the
/// title sits where it does on the other insight cards.
const double _headerOverhang = (kMinInteractiveDimension - 22) / 2;

class YearRecapCard extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recap = ref.watch(yearRecapProvider);
    if (recap == null) return const SizedBox.shrink();
    final years = ref.watch(recapYearsProvider);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final busiest = recap.busiestMonth;

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(18, 18 - _headerOverhang, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: SectionHeader('Year in review', bottomPadding: 0),
              ),
              _YearPill(
                year: recap.year,
                years: years,
                onSelected: (year) =>
                    ref.read(recapYearChoiceProvider.notifier).year = year,
              ),
            ],
          ),
          const SizedBox(height: 14 - _headerOverhang),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ProfileStatTile(
                    value: formatCount(recap.titlesUpdated),
                    label: 'Titles',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ProfileStatTile(
                    value: formatCount(recap.titlesCompleted),
                    label: 'Completed',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ProfileStatTile(
                    value: recap.meanScore?.toStringAsFixed(2) ?? '-',
                    label: 'Mean score',
                  ),
                ),
              ],
            ),
          ),
          if (recap.topGenres.isNotEmpty) ...[
            const _SubHeading('Top genres'),
            HorizontalBars(
              color: StatusColors.of(context).mark,
              highlightColor: theme.colorScheme.primary,
              bars: [
                for (final (i, genre) in recap.topGenres.indexed)
                  BarDatum(
                    label: genre.label,
                    value: genre.count,
                    highlight: i == 0,
                    semanticsLabel: '${genre.label}, ${_titles(genre.count)}',
                  ),
              ],
            ),
          ],
          if (busiest != null || recap.episodesFinished > 0) ...[
            const SizedBox(height: AppSpacing.md),
            if (busiest != null)
              Text(
                'Busiest month: ${shortMonthName(busiest.month.month)} '
                '(${_titles(busiest.count)})',
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            if (recap.episodesFinished > 0)
              Text(
                'Episodes finished: ${formatCount(recap.episodesFinished)}',
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
          ],
          if (recap.topRated.isNotEmpty) ...[
            const _SubHeading('Top rated'),
            for (final (i, title) in recap.topRated.indexed) ...[
              if (i > 0) const Divider(height: 1),
              _TopRatedRow(title: title),
            ],
          ],
          const SizedBox(height: AppSpacing.md),
          Text(
            "Counted from each title's last list update in ${recap.year}.",
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  static String _titles(int count) =>
      '$count ${count == 1 ? 'title' : 'titles'}';
}

class _SubHeading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: Semantics(
        header: true,
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      ),
    );
  }
}

/// "2026 ▾": a tonal pill drawn 40px tall inside a 48px hit area.
class _YearPill extends StatelessWidget {
  const new({
    required this.year,
    required this.years,
    required this.onSelected,
  });

  final int year;
  final List<int> years;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return PopupMenuButton<int>(
      tooltip: 'Choose year',
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final value in years)
          PopupMenuItem<int>(
            value: value,
            child: Row(
              children: [
                Expanded(child: Text('$value')),
                if (value == year)
                  Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: scheme.primary,
                    semanticLabel: 'Selected',
                  ),
              ],
            ),
          ),
      ],
      child: SizedBox(
        height: 48,
        child: Center(
          widthFactor: 1,
          child: Container(
            height: 40,
            padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$year', style: theme.textTheme.labelLarge),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.expand_more_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopRatedRow extends StatelessWidget {
  const new({required this.title});

  final RecapTitle title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mean = title.mean;

    return InkWell(
      onTap: () => unawaited(
        context.pushNamed('animeDetail', pathParameters: {'id': '${title.id}'}),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 76),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: [
              AppCachedImage(
                imageUrl: title.imageUrl,
                width: 44,
                height: 60,
                borderRadius: BorderRadius.circular(AppRadius.md),
                fallbackSize: 16,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        InfoChip(
                          label: 'You ${title.score}',
                          dense: true,
                          color: scheme.onPrimaryContainer,
                          background: scheme.primaryContainer,
                        ),
                        if (mean != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.star_rounded,
                                size: 16,
                                color: StatusColors.of(context).star,
                                semanticLabel: 'MAL score',
                              ),
                              const SizedBox(width: 2),
                              Text(
                                mean.toStringAsFixed(1),
                                style: theme.textTheme.labelLarge,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
