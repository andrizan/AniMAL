import 'dart:async';

import 'package:animal/core/network/api_exception.dart';
import 'package:animal/core/network/api_health_tracker.dart';
import 'package:animal/core/network/load_error_message.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/features/profile/presentation/widgets/profile_icon_tile.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
import 'package:animal/shared/widgets/section_card.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ApiStatusSection extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final healthMap = ref.watch(apiHealthTrackerProvider);

    return SectionCard(
      title: 'API Status',
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: Column(
        children: [
          for (var i = 0; i < ApiSource.values.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 52),
            _ApiStatusRow(health: healthMap[ApiSource.values[i]]!),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.network_check, size: 18),
              label: const Text('Test All'),
              style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () async {
                await _pingAll(ref);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pingAll(WidgetRef ref) async {
    final dio = ref.read(dioProvider);
    final anilist = ref.read(anilistApiProvider);

    Future<void> pingMal() async {
      try {
        await dio.get<dynamic>('/anime/1', queryParameters: {'fields': 'id'});
      } on DioException {
        // Health tracker already records the error.
      }
    }

    Future<void> pingAniList() async {
      try {
        await anilist.dio.post<dynamic>(
          '',
          data: {'query': '{ Media(id: 1) { id } }'},
        );
      } on DioException {
        // Health tracker already records the error.
      }
    }

    await Future.wait([pingMal(), pingAniList()]);
  }
}

class _ApiStatusRow extends ConsumerWidget {
  const new({required this.health});

  final ApiHealth health;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status = _resolveStatus(health);
    final hasDetails =
        status == ApiStatus.error || status == ApiStatus.rateLimited;
    final tile = _tileColorsFor(status, context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      horizontalTitleGap: 12,
      minTileHeight: 64,
      leading: ProfileIconTile(
        icon: _iconFor(status),
        background: tile.$1,
        foreground: tile.$2,
      ),
      title: Text(
        apiSourceLabel(health.source),
        style: theme.textTheme.titleSmall,
      ),
      subtitle: Text(
        _subtitleFor(health),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      onTap: hasDetails ? () => _showDetails(context, health, status) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status == ApiStatus.rateLimited && health.retryAfter != null) ...[
            Text(
              _formatRetryAfter(health.retryAfter!),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(width: 8),
          ],
          IconButton(
            icon: const Icon(Icons.network_check, size: 20),
            tooltip: 'Test connection',
            onPressed: () => _testOne(ref),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (value) {
              if (value == 'reset') {
                ref
                    .read(apiHealthTrackerProvider.notifier)
                    .reset(health.source);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    Icon(Icons.restart_alt, size: 18),
                    SizedBox(width: 8),
                    Text('Reset stats'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _testOne(WidgetRef ref) async {
    switch (health.source) {
      case ApiSource.mal:
        final dio = ref.read(dioProvider);
        try {
          await dio.get<dynamic>('/anime/1', queryParameters: {'fields': 'id'});
        } on DioException {
          // Already recorded.
        }
      case ApiSource.anilist:
        final anilist = ref.read(anilistApiProvider);
        try {
          await anilist.dio.post<dynamic>(
            '',
            data: {'query': '{ Media(id: 1) { id } }'},
          );
        } on DioException {
          // Already recorded.
        }
    }
  }

  ApiStatus _resolveStatus(ApiHealth health) {
    final retryAfter = health.retryAfter;
    if (retryAfter != null && DateTime.now().isBefore(retryAfter)) {
      return ApiStatus.rateLimited;
    }
    return health.status;
  }

  IconData _iconFor(ApiStatus status) {
    return switch (status) {
      ApiStatus.healthy => Icons.check_circle,
      ApiStatus.error => Icons.error,
      ApiStatus.rateLimited => Icons.hourglass_top,
      ApiStatus.unknown => Icons.help_outline,
    };
  }

  (Color, Color) _tileColorsFor(ApiStatus status, BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = StatusColors.of(context);
    return switch (status) {
      ApiStatus.healthy => (colors.airingContainer, colors.onAiringContainer),
      ApiStatus.error => (colors.droppedContainer, colors.onDroppedContainer),
      ApiStatus.rateLimited => (
        colors.upcomingContainer,
        colors.onUpcomingContainer,
      ),
      ApiStatus.unknown => (scheme.surfaceContainer, scheme.onSurfaceVariant),
    };
  }

  String _subtitleFor(ApiHealth health) {
    final status = _resolveStatus(health);
    if (status == ApiStatus.healthy) {
      final last = health.lastHit;
      return 'OK · ${health.totalHits} hits'
          '${last != null ? ' · last ${_formatRelative(last)}' : ''}';
    }
    if (status == ApiStatus.rateLimited) {
      return 'Rate limited (HTTP 429) · ${health.totalRateLimited} time(s)';
    }
    if (status == ApiStatus.error) {
      final code = health.lastStatusCode;
      return 'Error ${code != null && code > 0 ? '($code) ' : ''}'
          '· tap for details';
    }
    return 'No requests yet';
  }

  String _formatRetryAfter(DateTime retryAfter) {
    final diff = retryAfter.difference(DateTime.now());
    if (diff.isNegative) return 'now';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    return '${diff.inHours}h ${diff.inMinutes % 60}m';
  }
}

String _formatRelative(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

void _showDetails(BuildContext context, ApiHealth health, ApiStatus status) {
  final messenger = ScaffoldMessenger.of(context);
  final report = _report(health, status);

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(
        status == ApiStatus.error ? Icons.error : Icons.hourglass_top,
        color: status == ApiStatus.error
            ? Theme.of(ctx).colorScheme.error
            : StatusColors.of(ctx).listOnHold,
      ),
      title: Text(
        '${apiSourceLabel(health.source)} '
        '${status == ApiStatus.error ? 'error' : 'rate limit'}',
      ),
      content: SingleChildScrollView(child: SelectableText(report)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: report));
            if (ctx.mounted) Navigator.pop(ctx);
            showAppSnackBarOn(
              messenger,
              'Details copied',
              kind: AppSnackKind.copy,
            );
          },
          child: const Text('Copy'),
        ),
      ],
    ),
  );
}

String _report(ApiHealth health, ApiStatus status) {
  final code = health.lastStatusCode;
  final meaning = code != null && code > 0
      ? loadErrorMessage(
          ApiException.server(statusCode: code, message: ''),
          fallback: '',
        )
      : '';
  final lines = <String>[
    if (meaning.isNotEmpty) meaning,
    if (status == ApiStatus.rateLimited)
      'Rate limited (HTTP 429) ${health.totalRateLimited} time(s)'
    else ...[
      if (code != null && code > 0) 'Status code: $code',
      'Message: ${health.lastErrorMessage ?? 'Unknown error'}',
    ],
    if (health.lastError case final at?) 'Last error: ${_formatRelative(at)}',
    if (health.lastHit case final at?) 'Last success: ${_formatRelative(at)}',
    'Requests: ${health.totalHits}, errors: ${health.totalErrors}',
  ];
  return lines.join('\n');
}
