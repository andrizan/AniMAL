import 'dart:async';
import 'dart:math' show max;

import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/utils/anime_labels.dart';
import 'package:animal/core/utils/date_utils.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/shared/providers/airing_entry.dart';
import 'package:animal/shared/providers/anime_notification_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:animal/shared/providers/reminder_settings_providers.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/countdown_badge.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:animal/shared/widgets/score_picker.dart';
import 'package:animal/shared/widgets/status_chip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _cardInset = 14.0;
const _titleTopInset = 10.0;
const double _infoRightInset = _cardInset - AppSpacing.xs;
const _menuButtonSize = 48.0;
const double _menuButtonReach = _menuButtonSize + AppSpacing.xs;
const _menuIconReach = 38.0;
const _chipGap = 10.0;
const _numerals = [FontFeature.tabularFigures()];

/// Unified anime card used across all pages.
///
/// Layout: inset cover (left) + info (right). The card sizes to its content
/// so large text never clips. Supports the edit modal via the ⋮ button or a
/// long press.
class AnimeCard extends ConsumerWidget {
  const new({
    required this.anime,
    super.key,
    this.header,
    this.tag,
    this.trailing,
    this.nextAiring,
    this.rank,
    this.note,
    this.showListStatus = true,
    this.coverSize = defaultCoverSize,
    this.onTap,
  });

  /// The cover of every list card; [compactCoverSize] is the smaller one.
  static const defaultCoverSize = Size(84, 120);

  /// The smaller cover of the airing list.
  static const compactCoverSize = Size(72, 104);

  final Anime anime;

  /// Optional line above the title, e.g. the airing time on the Airing page.
  final Widget? header;

  /// Optional tag in the top row, at the end, before the ⋮ button, e.g. `Next
  /// up` on the Airing page. It drops to a line of its own when the header (or
  /// the title) and the tag do not fit side by side, so a narrow card never
  /// squeezes the header or overflows.
  final Widget? tag;

  /// Optional trailing widget in the footer row (e.g. countdown).
  final Widget? trailing;

  /// Optional next airing info from AniList schedule.
  final AiringEntry? nextAiring;

  /// Optional ranking position shown on the cover.
  final int? rank;

  /// Optional muted note under the footer, e.g. why the card cannot open.
  final String? note;

  /// Whether to show the list status chip; off where the list is implied.
  final bool showListStatus;

  /// Size of the cover; the corners follow it (18, or 16 for the compact one).
  final Size coverSize;

  /// Optional tap callback. When provided, replaces the default navigation.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w500,
    );
    final jaTitle = anime.alternativeTitles?.ja;
    final list = anime.myListStatus;
    final total = (anime.numEpisodes ?? 0) > 0 ? anime.numEpisodes : null;
    final watched = list?.numEpisodesWatched;
    final personalScore = list?.score ?? 0;
    final time = _broadcastTime();
    final notifEnabled = ref.watch(
      animeNotificationProvider.select((s) => s.contains(anime.id)),
    );
    final title = Text(
      anime.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    );

    final stats = <Widget>[
      if (anime.mean case final mean?)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.star_rounded,
              size: 16,
              color: StatusColors.of(context).star,
            ),
            const SizedBox(width: 2),
            Text(
              mean.toStringAsFixed(1),
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: _numerals,
              ),
            ),
          ],
        ),
      if (personalScore > 0)
        InfoChip(
          label: 'You $personalScore',
          dense: true,
          color: scheme.onPrimaryContainer,
          background: scheme.primaryContainer,
        ),
      if (list != null && showListStatus)
        ListStatusChip(status: list.status, dense: true),
    ];

    final footer = <Widget>[
      if (nextAiring case final next?)
        CountdownBadge(airingAt: next.airingAt, episode: next.episode),
      ?trailing,
      if (notifEnabled && anime.status != 'finished_airing')
        Semantics(
          label: 'Reminder on',
          child: Icon(
            Icons.notifications_active,
            size: 16,
            color: StatusColors.of(context).star,
          ),
        ),
      if (time != null)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.access_time, size: 14, color: scheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.xs),
            Text(
              time,
              style: muted?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: _numerals,
              ),
            ),
          ],
        ),
    ];

    return Card(
      margin: const EdgeInsets.symmetric(
        vertical: AppSpacing.sm,
        horizontal: AppSpacing.page,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap:
            onTap ??
            () => context.pushNamed(
              'animeDetail',
              pathParameters: {'id': '${anime.id}'},
            ),
        onLongPress: onTap != null ? null : () => _showUpdateModal(context),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                _cardInset,
                AppSpacing.xs,
                AppSpacing.xs,
                _cardInset,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: _titleTopInset),
                    child: _Cover(anime: anime, rank: rank, size: coverSize),
                  ),
                  const SizedBox(width: _cardInset),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(
                            top: _titleTopInset,
                            right: onTap != null
                                ? _infoRightInset
                                : header != null
                                ? _menuIconReach
                                : _menuButtonReach,
                          ),
                          child: tag == null
                              ? header ?? title
                              : SizedBox(
                                  width: double.infinity,
                                  child: Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: AppSpacing.sm,
                                    runSpacing: 6,
                                    children: [header ?? title, tag!],
                                  ),
                                ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(
                            right: _infoRightInset,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (header != null) title,
                              if (jaTitle != null && jaTitle.isNotEmpty)
                                Text(
                                  jaTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              if (stats.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Wrap(
                                  spacing: _chipGap,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: stats,
                                ),
                              ],
                              if (list != null && total != null) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  children: [
                                    Expanded(
                                      child: LinearProgressIndicator(
                                        value: ((watched ?? 0) / total).clamp(
                                          0.0,
                                          1.0,
                                        ),
                                        minHeight: 10,
                                        color: listStatusMark(
                                          context,
                                          list.status,
                                        ),
                                        backgroundColor:
                                            scheme.surfaceContainer,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                        semanticsLabel:
                                            '${watched ?? 0} of $total '
                                            'episodes watched',
                                      ),
                                    ),
                                    const SizedBox(width: _chipGap),
                                    Text(
                                      '${watched ?? 0} / $total',
                                      style: muted?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: _numerals,
                                      ),
                                    ),
                                  ],
                                ),
                              ] else if (list != null && watched != null) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Text('$watched eps watched', style: muted),
                              ] else if (list == null) ...[
                                if (_meta(total) case final meta?) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(meta, style: muted),
                                ],
                              ],
                              if (footer.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Wrap(
                                  spacing: AppSpacing.md,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: footer,
                                ),
                              ],
                              if (note case final note?) ...[
                                const SizedBox(height: 6),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 14,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(child: Text(note, style: muted)),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (onTap == null)
              Positioned(
                top: AppSpacing.xs,
                right: AppSpacing.xs,
                width: _menuButtonSize,
                height: _menuButtonSize,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  iconSize: 20,
                  tooltip: 'Edit list entry',
                  icon: Icon(Icons.more_vert, color: scheme.onSurfaceVariant),
                  onPressed: () => _showUpdateModal(context),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String? _meta(int? total) {
    final parts = [
      AnimeLabels.mediaTypeLabel(anime.mediaType),
      if (total != null) '$total eps',
      AnimeLabels.statusLabel(anime.status),
    ].where((p) => p.isNotEmpty);
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// The air time shown in the footer. It comes from [resolveAirSlot], the
  /// same function the detail page uses, so a card and its detail page never
  /// show different times: the next AniList airing wins over the MAL slot.
  String? _broadcastTime() {
    final broadcast = anime.broadcast;
    final start = broadcast?.startTime;
    final slot = resolveAirSlot(
      nextAiringAt: nextAiring?.airingAt,
      jstDay: broadcast?.dayOfWeek,
      jstTime: start,
    );
    if (slot != null) return shortAirSlotLabel(slot);
    if (start == null || start.isEmpty) return null;
    return convertJstToLocal(start);
  }

  void _showUpdateModal(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return _UpdateListStatusModal(anime: anime, nextAiring: nextAiring);
      },
    );
  }
}

/// Modal content for updating an anime's list status.
class _UpdateListStatusModal extends ConsumerStatefulWidget {
  const new({required this.anime, required this.nextAiring});

  final Anime anime;
  final AiringEntry? nextAiring;

  @override
  ConsumerState<_UpdateListStatusModal> createState() =>
      _UpdateListStatusModalState();
}

class _UpdateListStatusModalState
    extends ConsumerState<_UpdateListStatusModal> {
  late final TextEditingController _epsController;
  late WatchStatus _selectedStatus;
  late int _selectedScore;
  late int _selectedEps;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.anime.myListStatus?.status ?? WatchStatus.watching;
    _selectedScore = widget.anime.myListStatus?.score ?? 0;
    _selectedEps = widget.anime.myListStatus?.numEpisodesWatched ?? 0;
    _epsController = TextEditingController(text: '$_selectedEps');

    if (widget.anime.status == 'finished_airing') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final enabled = ref
            .read(animeNotificationProvider)
            .contains(widget.anime.id);
        if (enabled) {
          unawaited(
            ref
                .read(animeNotificationProvider.notifier)
                .removeAnime(widget.anime.id),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _epsController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(animeRepositoryProvider);
      await repo.updateAnimeListStatus(
        widget.anime.id,
        status: _selectedStatus,
        numWatchedEpisodes: _selectedEps,
        score: _selectedScore,
      );
      if (_selectedStatus != WatchStatus.watching) {
        await ref
            .read(animeNotificationProvider.notifier)
            .removeAnime(widget.anime.id);
      }
      if (mounted) Navigator.pop(context);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${widget.anime.title} updated')),
        );
      }
    } on Exception catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to update: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final jaTitle = widget.anime.alternativeTitles?.ja;
    final totalEps = widget.anime.numEpisodes != 0
        ? widget.anime.numEpisodes
        : null;
    final notifEnabled = ref.watch(
      animeNotificationProvider.select((s) => s.contains(widget.anime.id)),
    );
    final leadMinutes = ref.watch(
      reminderSettingsProvider.select((s) => s.leadMinutes),
    );

    final bottomInset = max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final step = IconButton.styleFrom(
      fixedSize: const Size.square(48),
      backgroundColor: scheme.surfaceContainer,
      foregroundColor: scheme.onSurface,
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide.none,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.anime.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (jaTitle != null && jaTitle.isNotEmpty)
                  Text(
                    jaTitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: WatchStatus.values.map((s) {
                    final isCompleted = s == WatchStatus.completed;
                    final canMarkCompleted =
                        !isCompleted ||
                        widget.anime.status == 'finished_airing';
                    return Tooltip(
                      message:
                          isCompleted &&
                              widget.anime.status != 'finished_airing'
                          ? 'Only available for finished anime'
                          : '',
                      child: _StatusChoice(
                        status: s,
                        selected: _selectedStatus == s,
                        refused: !canMarkCompleted,
                        onSelected: _saving || !canMarkCompleted
                            ? null
                            : (_) {
                                setState(() {
                                  _selectedStatus = s;
                                  if (isCompleted && totalEps != null) {
                                    _selectedEps = totalEps;
                                    _epsController.text = '$totalEps';
                                  }
                                });
                              },
                      ),
                    );
                  }).toList(),
                ),
                if (widget.anime.status != 'finished_airing')
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      'Completed can only be set for finished anime',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),

                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    const Expanded(child: _SheetLabel('Episodes')),
                    IconButton.filledTonal(
                      tooltip: 'One episode less',
                      style: step,
                      icon: const Icon(Icons.remove),
                      onPressed: (_saving || _selectedEps <= 0)
                          ? null
                          : () {
                              setState(() => _selectedEps--);
                              _epsController.text = '$_selectedEps';
                            },
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    SizedBox(
                      width: 128,
                      child: TextField(
                        controller: _epsController,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        enabled: !_saving,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: _numerals,
                        ),
                        decoration: InputDecoration(
                          suffixText: totalEps != null ? '/ $totalEps' : null,
                          suffixStyle: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                          filled: true,
                          fillColor: scheme.surfaceContainer,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm + 2,
                          ),
                          border: fieldBorder,
                          enabledBorder: fieldBorder,
                          disabledBorder: fieldBorder,
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                            borderSide: BorderSide(
                              color: scheme.primary,
                              width: 2,
                            ),
                          ),
                        ),
                        onChanged: (v) {
                          final parsed = int.tryParse(v);
                          if (parsed != null && parsed >= 0) {
                            setState(() => _selectedEps = parsed);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    IconButton.filledTonal(
                      tooltip: 'One episode more',
                      style: step,
                      icon: const Icon(Icons.add),
                      onPressed:
                          (_saving ||
                              (totalEps != null && _selectedEps >= totalEps))
                          ? null
                          : () {
                              setState(() => _selectedEps++);
                              _epsController.text = '$_selectedEps';
                            },
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.md),
                ScorePicker(
                  label: 'Score',
                  value: _selectedScore,
                  enabled: !_saving,
                  onChanged: (v) => setState(() => _selectedScore = v),
                ),

                if (widget.nextAiring != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md + 2,
                      vertical: AppSpacing.sm + 2,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: scheme.primaryContainer,
                          child: Icon(
                            notifEnabled
                                ? Icons.notifications_active
                                : Icons.notifications_none,
                            size: 20,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Notify me before Ep '
                                '${widget.nextAiring!.episode}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '$leadMinutes minutes ahead',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: notifEnabled,
                          onChanged: _saving
                              ? null
                              : (value) async {
                                  final episode = widget.nextAiring!.episode;
                                  final result = await ref
                                      .read(animeNotificationProvider.notifier)
                                      .toggle(
                                        animeId: widget.anime.id,
                                        title: widget.anime.title,
                                        episode: episode,
                                        airingAt: widget.nextAiring!.airingAt,
                                      );
                                  if (!result.changedState && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          result.message(
                                            episode,
                                            leadMinutes: leadMinutes,
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                },
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.md,
            AppSpacing.page,
            bottomInset + AppSpacing.lg,
          ),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetLabel extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// One status in the edit sheet: a dot in the status colour, and once chosen
/// the status tint with a check, so the choice never rests on colour alone.
class _StatusChoice extends StatelessWidget {
  const new({
    required this.status,
    required this.selected,
    required this.refused,
    required this.onSelected,
  });

  final WatchStatus status;
  final bool selected;
  final bool refused;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = listStatusColors(context, status);
    final ink = selected
        ? tint.foreground
        : refused
        ? scheme.onSurface.withValues(alpha: 0.38)
        : scheme.onSurface;
    final mark = listStatusMark(context, status);

    return ChoiceChip(
      avatar: Center(
        child: selected
            ? Icon(Icons.check_rounded, size: 18, color: tint.foreground)
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: refused ? mark.withValues(alpha: 0.38) : mark,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 8),
              ),
      ),
      avatarBoxConstraints: const BoxConstraints.tightFor(
        width: 18,
        height: 18,
      ),
      label: Text(status.label),
      selected: selected,
      showCheckmark: false,
      selectedColor: tint.background,
      backgroundColor: scheme.surfaceContainer,
      disabledColor: scheme.surfaceContainer,
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: ink,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      labelPadding: const EdgeInsets.only(left: AppSpacing.xs),
      onSelected: onSelected,
    );
  }
}

/// Inset cover with rounded corners, a soft shadow and an optional rank badge.
class _Cover extends StatelessWidget {
  const new({required this.anime, required this.size, this.rank});

  final Anime anime;
  final Size size;
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(
      size.width < AnimeCard.defaultCoverSize.width
          ? AppRadius.lg
          : AppRadius.cover,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppCachedImage(
                imageUrl: anime.mainPicture?.medium ?? '',
                fallbackSize: 20,
                memCacheWidth: decodeWidthFor(context, size.width),
              ),
              if (rank case final rank?)
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '#$rank',
                      semanticsLabel: 'Rank $rank',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                        fontFeatures: _numerals,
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
