import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/data/models/anilist/anilist_models.dart'
    show AniListNextAiring;
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/providers/reminder_settings_providers.dart';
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

  static const permissionDeniedMessage = 'Notification permission denied';

  String message(
    int episode, {
    int leadMinutes = ApiConstants.notificationLeadMinutes,
  }) => switch (this) {
    enabled => 'Notification enabled for Episode $episode',
    disabled => 'Notification disabled',
    permissionDenied => permissionDeniedMessage,
    tooLate =>
      'Too late to schedule: Episode $episode airs in under '
          '$leadMinutes minutes or has aired',
    failed => 'Could not schedule the notification',
  };
}

typedef _Upcoming = ({String? status, List<AniListNextAiring> episodes});

final animeNotificationProvider =
    NotifierProvider<AnimeNotificationNotifier, Set<int>>(
      AnimeNotificationNotifier.new,
    );

class AnimeNotificationNotifier extends Notifier<Set<int>> {
  DateTime? _lastSync;
  Future<void> _queue = Future<void>.value();

  static const _syncEvery = Duration(minutes: 30);
  static const _airing = 'currently_airing';

  @override
  Set<int> build() {
    ref.read(reminderSettingsProvider.notifier);
    return Set.unmodifiable(
      ref.read(notificationServiceProvider).notificationIds,
    );
  }

  /// Keeps the reminders going: asks AniList which episodes come next for the
  /// anime the user follows, and for every airing anime in their Watching
  /// list when that setting is on, and schedules a reminder for each, so they
  /// fire without the app being opened in between. Stops following an anime
  /// that has finished, and stops reminding one that left Watching. Asks at
  /// most once per [_syncEvery] unless [force]. Runs one at a time, so a
  /// reminder is never scheduled with a setting that was just changed.
  Future<void> sync({bool force = false}) =>
      _enqueue(() => _sync(force: force));

  Future<void> _enqueue(Future<void> Function() task) {
    final run = _queue.then((_) => task());
    _queue = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  Future<void> _sync({required bool force}) async {
    try {
      final service = ref.read(notificationServiceProvider);
      await ref.read(reminderSettingsProvider.notifier).ready;
      if (!service.permissionGranted) return;
      final now = DateTime.now();
      final last = _lastSync;
      if (!force && last != null && now.difference(last) < _syncEvery) return;
      final settings = ref.read(reminderSettingsProvider);
      final manual = service.followedAnime;
      final automatic = settings.followWatching
          ? await _watchingAiring(service, manual.keys.toSet())
          : null;
      final stale = automatic == null
          ? const <int>{}
          : service.automaticAnime.difference(automatic.keys.toSet());
      if (manual.isEmpty && (automatic?.isEmpty ?? true) && stale.isEmpty) {
        return;
      }
      _lastSync = now;
      for (final animeId in stale) {
        await service.cancelNotification(animeId);
      }
      if (stale.isNotEmpty) _refresh();
      final ids = [...manual.keys, ...?automatic?.keys];
      if (ids.isEmpty) return;
      final found = await ref.read(anilistApiProvider).getUpcomingEpisodes(ids);
      for (final entry in {...manual, ...?automatic}.entries) {
        await _remind(
          service,
          entry.key,
          entry.value,
          found[entry.key],
          leadMinutes: settings.leadMinutes,
        );
      }
      _refresh();
    } on Object catch (e) {
      ref.read(loggerProvider).w('Could not sync the reminders: $e');
    }
  }

  /// The airing anime in the Watching list, with their titles, read from the
  /// stored list so MAL is not asked; null when that list was never stored.
  /// Anime the user follows themselves, or switched off, are left out.
  Future<Map<int, String>?> _watchingAiring(
    AnimeNotificationService service,
    Set<int> followed,
  ) async {
    final List<Anime>? list;
    try {
      list = await ref
          .read(animeCacheProvider)
          .getUserAnimeList(
            WatchStatus.watching.value,
            ApiConstants.malUserListPageSize,
            0,
          );
    } on Object catch (e) {
      ref.read(loggerProvider).w('Could not read the Watching list: $e');
      return null;
    }
    if (list == null) return null;
    final optedOut = service.optedOutAnime;
    return {
      for (final anime in list)
        if (anime.status == _airing &&
            !followed.contains(anime.id) &&
            !optedOut.contains(anime.id))
          anime.id: anime.title,
    };
  }

  Future<void> _remind(
    AnimeNotificationService service,
    int animeId,
    String title,
    _Upcoming? info, {
    required int leadMinutes,
  }) async {
    if (info == null) return;
    if (info.episodes.isEmpty &&
        (info.status == 'FINISHED' || info.status == 'CANCELLED')) {
      await service.cancelNotification(animeId);
      return;
    }
    for (final next in info.episodes) {
      await service.scheduleAnimeNotification(
        animeId: animeId,
        title: title,
        episode: next.episode,
        airingAt: next.airingAt,
        follow: false,
        leadMinutes: leadMinutes,
      );
    }
    await service.cancelOtherEpisodes(
      animeId,
      episodes: {for (final next in info.episodes) next.episode},
    );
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

  /// Picks how long before an episode the reminders ring and moves the ones
  /// already scheduled to the new time.
  Future<void> setLeadMinutes(int minutes) async {
    final settings = ref.read(reminderSettingsProvider.notifier);
    await settings.ready;
    final offered = ReminderSettings.leadOptions.contains(minutes);
    if (!offered || ref.read(reminderSettingsProvider).leadMinutes == minutes) {
      return;
    }
    await settings.setLeadMinutes(minutes);
    await sync(force: true);
  }

  /// Turns the reminders for everything airing in Watching on or off. Turning
  /// them on asks for the notification permission and stays off when it is
  /// refused; turning them off cancels only the reminders made this way.
  Future<NotificationToggleResult> setFollowWatching({
    required bool value,
  }) async {
    final settings = ref.read(reminderSettingsProvider.notifier);
    await settings.ready;
    final service = ref.read(notificationServiceProvider);
    if (!value) {
      await settings.setFollowWatching(value: false);
      await _enqueue(service.cancelAutomatic);
      _refresh();
      return NotificationToggleResult.disabled;
    }
    if (!service.permissionGranted) {
      final granted = await ref
          .read(notificationPermissionProvider.notifier)
          .request();
      if (!granted) return NotificationToggleResult.permissionDenied;
    }
    await settings.setFollowWatching(value: true);
    await sync(force: true);
    return NotificationToggleResult.enabled;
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
      if (ref.read(reminderSettingsProvider).followWatching) {
        await service.optOutOfAutomatic(animeId);
      }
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
      leadMinutes: ref.read(reminderSettingsProvider).leadMinutes,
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
