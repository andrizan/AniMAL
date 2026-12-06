import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final notificationPermissionProvider =
    NotifierProvider<NotificationPermissionNotifier, bool>(
      NotificationPermissionNotifier.new,
    );

class NotificationPermissionNotifier extends Notifier<bool> {
  @override
  bool build() {
    return ref.read(notificationServiceProvider).permissionGranted;
  }

  Future<bool> request() async {
    final service = ref.read(notificationServiceProvider);
    state = await service.requestPermission();
    return state;
  }
}

enum NotificationToggleResult {
  enabled,
  disabled,
  permissionDenied,
  tooLate,
  failed;

  bool get changedState => this == enabled || this == disabled;

  String message(int episode) => switch (this) {
    enabled => 'Notification enabled for Episode $episode',
    disabled => 'Notification disabled',
    permissionDenied => 'Notification permission denied',
    tooLate =>
      'Too late to schedule: Episode $episode airs in under '
          '${ApiConstants.notificationLeadMinutes} minutes or has aired',
    failed => 'Could not schedule the notification',
  };
}

final animeNotificationProvider =
    NotifierProvider<AnimeNotificationNotifier, Set<int>>(
      AnimeNotificationNotifier.new,
    );

class AnimeNotificationNotifier extends Notifier<Set<int>> {
  DateTime? _lastSync;

  static const _syncEvery = Duration(minutes: 30);

  @override
  Set<int> build() {
    return Set.unmodifiable(
      ref.read(notificationServiceProvider).notificationIds,
    );
  }

  /// Keeps the reminders of the followed anime going: asks AniList which
  /// episodes come next and schedules a reminder for each, so they fire
  /// without the app being opened in between. Stops following an anime that
  /// has finished. Asks at most once per [_syncEvery] unless [force].
  Future<void> sync({bool force = false}) async {
    try {
      final service = ref.read(notificationServiceProvider);
      final followed = service.followedAnime;
      if (followed.isEmpty || !service.permissionGranted) return;
      final now = DateTime.now();
      final last = _lastSync;
      if (!force && last != null && now.difference(last) < _syncEvery) return;
      _lastSync = now;
      final found = await ref
          .read(anilistApiProvider)
          .getUpcomingEpisodes(followed.keys.toList());
      for (final entry in followed.entries) {
        final info = found[entry.key];
        if (info == null) continue;
        if (info.episodes.isEmpty &&
            (info.status == 'FINISHED' || info.status == 'CANCELLED')) {
          await service.cancelNotification(entry.key);
          continue;
        }
        for (final next in info.episodes) {
          await service.scheduleAnimeNotification(
            animeId: entry.key,
            title: entry.value,
            episode: next.episode,
            airingAt: next.airingAt,
            follow: false,
          );
        }
        await service.cancelOtherEpisodes(
          entry.key,
          episodes: {for (final next in info.episodes) next.episode},
        );
      }
      _refresh();
    } on Object catch (e) {
      ref.read(loggerProvider).w('Could not sync the reminders: $e');
    }
  }

  void _refresh() {
    state = Set.unmodifiable(
      ref.read(notificationServiceProvider).notificationIds,
    );
  }

  Future<void> removeAnime(int animeId) async {
    if (!state.contains(animeId)) return;
    await ref.read(notificationServiceProvider).cancelNotification(animeId);
    _refresh();
  }

  Future<NotificationToggleResult> toggle({
    required int animeId,
    required String title,
    required int episode,
    required DateTime airingAt,
  }) async {
    final service = ref.read(notificationServiceProvider);

    if (state.contains(animeId)) {
      final stillScheduled = await service.isNotificationScheduled(animeId);
      await service.cancelNotification(animeId);
      if (stillScheduled) {
        _refresh();
        return NotificationToggleResult.disabled;
      }
    }

    if (!service.permissionGranted) {
      final granted = await ref
          .read(notificationPermissionProvider.notifier)
          .request();
      if (!granted) {
        _refresh();
        return NotificationToggleResult.permissionDenied;
      }
    }

    final result = await service.scheduleAnimeNotification(
      animeId: animeId,
      title: title,
      episode: episode,
      airingAt: airingAt,
    );
    _refresh();
    if (result == ScheduleResult.scheduled) unawaited(sync(force: true));
    return switch (result) {
      ScheduleResult.scheduled => NotificationToggleResult.enabled,
      ScheduleResult.permissionDenied =>
        NotificationToggleResult.permissionDenied,
      ScheduleResult.tooLate => NotificationToggleResult.tooLate,
      ScheduleResult.failed => NotificationToggleResult.failed,
    };
  }
}
