import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:animal/core/utils/anime_labels.dart';
import 'package:animal/core/utils/date_utils.dart';
import 'package:animal/core/utils/format_utils.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/data/models/broadcast.dart';
import 'package:animal/features/detail/presentation/widgets/detail_card.dart';
import 'package:animal/features/detail/presentation/widgets/detail_sub_heading.dart';
import 'package:animal/shared/providers/anime_notification_providers.dart';
import 'package:animal/shared/providers/clock_provider.dart';
import 'package:animal/shared/providers/reminder_settings_providers.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:animal/shared/widgets/linked_text.dart';
import 'package:animal/shared/widgets/section_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const _longSynopsis = 280;

String _capitalize(String s) => s[0].toUpperCase() + s.substring(1);

/// "Fridays, 23:30 your time", or the JST text when it cannot be converted.
///
/// The slot comes from [resolveAirSlot], the function the cards use too, so
/// the page agrees with every card: [nextAiringAt] (AniList) wins over the
/// MAL [broadcast].
String broadcastLabel(Broadcast? broadcast, {DateTime? nextAiringAt}) {
  final slot = resolveAirSlot(
    nextAiringAt: nextAiringAt,
    jstDay: broadcast?.dayOfWeek,
    jstTime: broadcast?.startTime,
  );
  if (slot != null) return weeklyAirSlotLabel(slot);

  final day = broadcast?.dayOfWeek;
  if (day == null) return '';
  final time = broadcast?.startTime;
  if (time == null) return '${_capitalize(day)}s';
  return '${_capitalize(day)}s, $time JST';
}

String _durationLabel(int seconds) {
  final minutes = seconds ~/ 60;
  if (minutes < 60) return '$minutes min per episode';
  return '${AnimeLabels.durationLabel(seconds)} per episode';
}

class AboutCard extends StatefulWidget {
  const new({required this.detail, super.key});

  final AnimeDetail detail;

  static bool hasContent(AnimeDetail detail) =>
      (detail.synopsis?.isNotEmpty ?? false) || detail.genres.isNotEmpty;

  @override
  State<AboutCard> createState() => _AboutCardState();
}

class _AboutCardState extends State<AboutCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = widget.detail;
    final synopsis = detail.synopsis ?? '';
    final collapsible = synopsis.length > _longSynopsis;

    return DetailCard(
      title: synopsis.isNotEmpty ? 'Synopsis' : 'Genres',
      headerGap: AppSpacing.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (synopsis.isNotEmpty)
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: LinkedText(
                synopsis,
                maxLines: collapsible && !_expanded ? 5 : null,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
              ),
            ),
          if (synopsis.isNotEmpty && detail.genres.isNotEmpty)
            const SizedBox(height: AppSpacing.md),
          if (detail.genres.isNotEmpty)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final genre in detail.genres)
                  InfoChip(label: genre.name, dense: true),
              ],
            ),
          if (synopsis.isNotEmpty && collapsible) ...[
            const SizedBox(height: AppSpacing.md),
            TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                alignment: Alignment.centerLeft,
              ),
              child: Text(_expanded ? 'Show less' : 'Read more'),
            ),
          ],
        ],
      ),
    );
  }
}

class InfoCard extends StatelessWidget {
  const new({
    required this.detail,
    required this.studios,
    super.key,
    this.nextAiringAt,
  });

  final AnimeDetail detail;
  final List<AniListStudio> studios;

  /// The next AniList airing, when known; it decides the broadcast row.
  final DateTime? nextAiringAt;

  List<({String label, Widget value})> _facts(BuildContext context) {
    final theme = Theme.of(context);
    Widget text(String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Text(
        value,
        textAlign: TextAlign.end,
        style: AppTextStyles.withWeight(
          theme.textTheme.bodyLarge!,
          FontWeight.w600,
        ),
      ),
    );

    final start = detail.startDate;
    final end = detail.endDate;
    final season = detail.startSeason;
    final duration = detail.averageEpisodeDuration;
    final source = detail.source;

    return [
      if (start != null)
        (
          label: end != null ? 'Aired' : 'Airing',
          value: text(
            end != null
                ? '${formatDate(start)} to ${formatDate(end)}'
                : formatDate(start),
          ),
        )
      else if (end != null)
        (label: 'Ended', value: text(formatDate(end))),
      if (season != null)
        (
          label: 'Season',
          value: text(
            '${AnimeLabels.seasonLabel(season.season)} ${season.year}',
          ),
        ),
      if (detail.broadcast?.dayOfWeek != null || nextAiringAt != null)
        (
          label: 'Broadcast',
          value: text(
            broadcastLabel(detail.broadcast, nextAiringAt: nextAiringAt),
          ),
        ),
      if (duration != null && duration > 0)
        (label: 'Duration', value: text(_durationLabel(duration))),
      if (source != null && source.isNotEmpty)
        (label: 'Source', value: text(AnimeLabels.sourceLabel(source))),
      if (studios.isNotEmpty)
        (
          label: 'Studios',
          value: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.md,
            children: [for (final studio in studios) _StudioLink(studio)],
          ),
        ),
    ];
  }

  List<({String label, String title})> _altTitles() {
    final titles = detail.alternativeTitles;
    if (titles == null) return const [];
    return [
      if (titles.en != null && titles.en!.isNotEmpty)
        (label: 'English', title: titles.en!),
      for (final synonym in titles.synonyms)
        if (synonym.isNotEmpty) (label: 'Synonym', title: synonym),
    ];
  }

  static bool hasContent(
    AnimeDetail detail,
    List<AniListStudio> studios, {
    DateTime? nextAiringAt,
  }) =>
      detail.startDate != null ||
      detail.endDate != null ||
      detail.startSeason != null ||
      detail.broadcast?.dayOfWeek != null ||
      nextAiringAt != null ||
      (detail.averageEpisodeDuration ?? 0) > 0 ||
      (detail.source?.isNotEmpty ?? false) ||
      studios.isNotEmpty ||
      _hasAltTitles(detail.alternativeTitles);

  static bool _hasAltTitles(AlternativeTitles? titles) =>
      titles != null &&
      ((titles.en?.isNotEmpty ?? false) ||
          titles.synonyms.any((s) => s.isNotEmpty));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final facts = _facts(context);
    final alternatives = _altTitles();

    return DetailCard(
      title: 'Information',
      headerGap: 6,
      padding: const EdgeInsets.fromLTRB(
        detailCardPadding,
        detailCardPadding,
        detailCardPadding,
        AppSpacing.sm,
      ),
      child: Column(
        children: [
          for (final (i, fact) in facts.indexed) ...[
            if (i > 0) const Divider(height: 1),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Text(
                    fact.label,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: fact.value,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (alternatives.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(0, 20, 0, AppSpacing.sm),
              child: DetailSubHeading('Alternative Titles'),
            ),
            for (final (i, row) in alternatives.indexed) ...[
              if (i > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    SizedBox(
                      width: 76,
                      child: Text(
                        row.label,
                        style: AppTextStyles.withWeight(
                          theme.textTheme.labelMedium!,
                          FontWeight.w700,
                        ).copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                    Expanded(
                      child: SelectableText(
                        row.title,
                        style: AppTextStyles.withWeight(
                          theme.textTheme.bodyLarge!,
                          FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _StudioLink extends StatelessWidget {
  const new(this.studio);

  final AniListStudio studio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: () => context.pushNamed(
        'studioProfile',
        pathParameters: {'id': '${studio.id}'},
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              studio.name,
              style: AppTextStyles.withWeight(
                theme.textTheme.bodyLarge!,
                FontWeight.w700,
              ).copyWith(color: theme.colorScheme.primary),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: theme.colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class NextEpisodeCard extends ConsumerWidget {
  const new({
    required this.next,
    required this.animeId,
    required this.title,
    super.key,
  });

  final AniListNextAiring next;
  final int animeId;
  final String title;

  Future<void> _toggleReminder(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(animeNotificationProvider.notifier)
        .toggle(
          animeId: animeId,
          title: title,
          episode: next.episode,
          airingAt: next.airingAt,
        );
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      result.message(
        next.episode,
        leadMinutes: ref.read(reminderSettingsProvider).leadMinutes,
      ),
      kind: result.changedState ? AppSnackKind.success : AppSnackKind.info,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = StatusColors.of(context);
    final now = ref
        .watch(clockProvider)
        .maybeWhen(data: (t) => t.toUtc(), orElse: DateTime.now().toUtc);
    final aired = next.hasAired(now);
    final urgent = next.isUrgentAt(now);
    final date = nextAirSlotLabel(resolveAirSlot(nextAiringAt: next.airingAt)!);
    final reminderOn = ref.watch(
      animeNotificationProvider.select((s) => s.contains(animeId)),
    );
    final countdown = next.countdownAt(now);
    final countdownColor = aired
        ? colors.onPlanContainer
        : urgent
        ? colors.onDroppedContainer
        : scheme.onPrimaryContainer;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.hero),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [scheme.primaryContainer, scheme.surfaceContainerLow],
            stops: const [0, 0.85],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(detailCardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Next Episode', bottomPadding: 14),
              LayoutBuilder(
                builder: (context, constraints) => Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Episode ${next.episode}',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            date,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * 0.5,
                      ),
                      child: Semantics(
                        label: aired ? 'Aired' : 'in $countdown',
                        excludeSemantics: true,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (aired || urgent) ...[
                                Icon(
                                  aired
                                      ? Icons.check_rounded
                                      : Icons.warning_amber_rounded,
                                  size: 32,
                                  color: countdownColor,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                              ],
                              Text(
                                aired ? 'Aired' : countdown,
                                style: theme.textTheme.displayMedium?.copyWith(
                                  color: countdownColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Material(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                clipBehavior: Clip.antiAlias,
                child: MergeSemantics(
                  child: InkWell(
                    onTap: () => _toggleReminder(context, ref),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 50),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              reminderOn
                                  ? Icons.notifications_active
                                  : Icons.notifications_none,
                              size: 22,
                              color: reminderOn
                                  ? colors.star
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                reminderOn
                                    ? 'Reminder on for episode ${next.episode}'
                                    : 'Remind me before it airs',
                                style: AppTextStyles.withWeight(
                                  theme.textTheme.bodyLarge!,
                                  FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            SizedBox(
                              width: 50,
                              height: 30,
                              child: FittedBox(
                                child: Switch(
                                  value: reminderOn,
                                  onChanged: (_) =>
                                      _toggleReminder(context, ref),
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RelatedCard extends StatelessWidget {
  const new({required this.related, super.key});

  final List<RelatedAnime> related;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DetailCard(
      title: 'Related Anime',
      trailing: '${related.length}',
      headerGap: AppSpacing.sm,
      padding: const EdgeInsets.fromLTRB(
        detailCardPadding,
        detailCardPadding,
        detailCardPadding,
        AppSpacing.sm,
      ),
      child: Column(
        children: [
          for (final (i, item) in related.indexed) ...[
            if (i > 0) const Divider(height: 1),
            InkWell(
              onTap: () => context.pushNamed(
                'animeDetail',
                pathParameters: {'id': '${item.node.id}'},
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 76),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      AppCachedImage(
                        imageUrl: item.node.mainPicture?.medium ?? '',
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
                              item.node.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.withWeight(
                                theme.textTheme.bodyLarge!,
                                FontWeight.w600,
                              ),
                            ),
                            if ((item.relationTypeFormatted ?? '').isNotEmpty)
                              Text(
                                item.relationTypeFormatted!,
                                style: AppTextStyles.withWeight(
                                  theme.textTheme.labelMedium!,
                                  FontWeight.w700,
                                ).copyWith(color: theme.colorScheme.primary),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LinksCard extends StatelessWidget {
  const new({required this.links, super.key});

  final List<AniListExternalLink> links;

  static const _groups = ['INFO', 'STREAMING', 'SOCIAL'];

  static bool hasContent(List<AniListExternalLink> links) =>
      links.any((l) => _groups.contains(l.type));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = StatusColors.of(context);
    final style = {
      'INFO': (
        icon: Icons.language,
        color: scheme.primaryContainer,
        text: scheme.onPrimaryContainer,
      ),
      'STREAMING': (
        icon: Icons.play_circle_outline,
        color: colors.airingContainer,
        text: colors.onAiringContainer,
      ),
      'SOCIAL': (
        icon: Icons.link_rounded,
        color: scheme.surfaceContainer,
        text: scheme.onSurface,
      ),
    };

    return DetailCard(
      title: 'External Links',
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final group in _groups)
            for (final link in links.where((l) => l.type == group))
              _LinkChip(
                label: link.displaySite,
                url: link.url,
                icon: style[group]!.icon,
                color: style[group]!.color,
                textColor: style[group]!.text,
              ),
        ],
      ),
    );
  }
}

class _LinkChip extends StatelessWidget {
  const new({
    required this.label,
    required this.url,
    required this.icon,
    required this.color,
    required this.textColor,
  });

  final String label;
  final String url;
  final IconData icon;
  final Color color;
  final Color textColor;

  Future<void> _open() async {
    await launchUrl(Uri.parse(url));
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: TapTarget(
        onTap: _open,
        child: Material(
          color: color,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _open,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: textColor),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(color: textColor),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
