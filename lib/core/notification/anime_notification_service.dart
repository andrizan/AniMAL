import 'dart:async';
import 'dart:convert';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/logger/app_logger.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

enum ScheduleResult { scheduled, permissionDenied, tooLate, failed }

class AnimeNotificationService {
  new({Logger? logger}) : _logger = logger ?? appLogger;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Logger _logger;

  bool _permissionGranted = false;
  bool get permissionGranted => _permissionGranted;

  final _notificationIds = <int>{};
  final _followed = <int, String>{};
  final _automatic = <int>{};
  final _optedOut = <int>{};

  /// The anime with a reminder pending or that the user asked to be reminded
  /// of for every episode.
  Set<int> get notificationIds =>
      Set.unmodifiable({..._notificationIds, ..._followed.keys});

  /// The anime the user wants a reminder for on every episode, with the title
  /// to put in the notification.
  Map<int, String> get followedAnime => Map.unmodifiable(_followed);

  /// The anime reminded only because the user follows everything in Watching.
  /// An anime they followed themselves is never in it.
  Set<int> get automaticAnime => Set.unmodifiable(_automatic);

  /// The anime the user switched off while following everything in Watching,
  /// so that it is not reminded again.
  Set<int> get optedOutAnime => Set.unmodifiable(_optedOut);

  /// One notification per anime and episode, so several can be pending.
  static int reminderId(int animeId, int episode) =>
      animeId * 1000 + episode % 1000;

  /// The anime a notification is for: its payload, or its id for a reminder
  /// scheduled before episodes had ids of their own.
  static int animeIdOf(int id, String? payload) =>
      int.tryParse(payload ?? '') ?? id;

  final _notificationTapController = StreamController<int>.broadcast();
  Stream<int> get onNotificationTapped => _notificationTapController.stream;

  /// Captured during [initialize] when the user tapped a notification that
  /// launched the app. Read once via [consumeLaunchAnimeId] to navigate
  /// to the right detail page after the router is ready.
  int? _launchAnimeId;

  int? consumeLaunchAnimeId() {
    final id = _launchAnimeId;
    _launchAnimeId = null;
    return id;
  }

  static const _prefsKey = 'anime_notification_ids';
  static const _followKey = 'anime_reminder_follow';
  static const _automaticKey = 'anime_reminder_auto';
  static const _optOutKey = 'anime_reminder_opt_out';

  Future<void> initialize() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );
    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (details) {
        final id = details.id;
        if (id == null) return;
        final animeId = animeIdOf(id, details.payload);
        if (animeId > 0) _notificationTapController.add(animeId);
      },
    );
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final response = launchDetails?.notificationResponse;
      final id = response?.id;
      if (id != null) {
        final animeId = animeIdOf(id, response?.payload);
        if (animeId > 0) _launchAnimeId = animeId;
      }
    }
    await Future.wait([_initPermission(), _loadIds()]);
    await _adoptLegacyReminders();
    await cleanupStaleNotifications();
  }

  Future<void> _initPermission() async {
    _permissionGranted = await checkPermission();
  }

  Future<void> _loadIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = prefs.getStringList(_prefsKey) ?? [];
      _notificationIds.addAll(ids.map(int.parse));
    } on FormatException {
      _notificationIds.clear();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_followKey);
      if (raw != null) {
        final stored = jsonDecode(raw) as Map<String, dynamic>;
        _followed.addAll({
          for (final entry in stored.entries)
            int.parse(entry.key): entry.value as String,
        });
      }
    } on Object {
      _followed.clear();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      _automatic.addAll(
        (prefs.getStringList(_automaticKey) ?? const []).map(int.parse),
      );
      _optedOut.addAll(
        (prefs.getStringList(_optOutKey) ?? const []).map(int.parse),
      );
    } on Object {
      _automatic.clear();
      _optedOut.clear();
    }
  }

  /// A reminder scheduled before anime could be followed has no payload and
  /// carries its title in the text. Following it keeps the reminders going
  /// after that episode.
  Future<void> _adoptLegacyReminders() async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      var changed = false;
      for (final request in pending) {
        if ((request.payload ?? '').isNotEmpty) continue;
        final title = RegExp(r'^(.+) - Episode \d+ starts in')
            .firstMatch(request.body ?? '')
            ?.group(1);
        if (title == null || _followed.containsKey(request.id)) continue;
        _followed[request.id] = title;
        _notificationIds.add(request.id);
        changed = true;
      }
      if (changed) await _saveIds();
    } on Exception catch (e) {
      _logger.w('Adopting old reminders: $e');
    }
  }

  Future<void> _saveIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _prefsKey,
      _notificationIds.map((id) => id.toString()).toList(),
    );
    await prefs.setString(
      _followKey,
      jsonEncode({
        for (final entry in _followed.entries) '${entry.key}': entry.value,
      }),
    );
    await prefs.setStringList(
      _automaticKey,
      _automatic.map((id) => id.toString()).toList(),
    );
    await prefs.setStringList(
      _optOutKey,
      _optedOut.map((id) => id.toString()).toList(),
    );
  }

  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return _permissionGranted = granted ?? true;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final granted = await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return _permissionGranted = granted ?? false;
    }
    final macos = _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >();
    if (macos != null) {
      final granted = await macos.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return _permissionGranted = granted ?? false;
    }
    _logger.w('Notification: unknown platform, assuming permission granted');
    return _permissionGranted = true;
  }

  Future<bool> checkPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return _permissionGranted =
          (await android.areNotificationsEnabled()) ?? false;
    }
    return _permissionGranted;
  }

  Future<ScheduleResult> scheduleAnimeNotification({
    required int animeId,
    required String title,
    required int episode,
    required DateTime airingAt,
    bool follow = true,
    int leadMinutes = ApiConstants.notificationLeadMinutes,
  }) async {
    if (!_permissionGranted) {
      final g = await requestPermission();
      if (!g) return ScheduleResult.permissionDenied;
    }
    final scheduledDate = tz.TZDateTime.from(
      airingAt.subtract(Duration(minutes: leadMinutes)),
      tz.local,
    );
    if (scheduledDate.isBefore(tz.TZDateTime.now(tz.local))) {
      return ScheduleResult.tooLate;
    }
    try {
      final exact =
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.canScheduleExactNotifications() ??
          false;
      await _plugin.zonedSchedule(
        id: reminderId(animeId, episode),
        payload: '$animeId',
        title: 'Episode $episode Airing Soon',
        body: '$title - Episode $episode starts in $leadMinutes minutes!',
        scheduledDate: scheduledDate,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'anime_airing',
            'Anime Airing',
            channelDescription: 'Notifications for upcoming anime episodes',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
          macOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
      _notificationIds.add(animeId);
      if (follow) {
        _followed[animeId] = title;
        _automatic.remove(animeId);
        _optedOut.remove(animeId);
      } else if (!_followed.containsKey(animeId)) {
        _automatic.add(animeId);
      }
      await _saveIds();
      return ScheduleResult.scheduled;
    } on Exception catch (e) {
      _logger.e('Failed to schedule notification: $e');
      return ScheduleResult.failed;
    }
  }

  /// Cancels every pending reminder of the anime and stops following it.
  Future<void> cancelNotification(int animeId) async {
    await _cancelPending(animeId, keep: const {});
    _notificationIds.remove(animeId);
    _followed.remove(animeId);
    _automatic.remove(animeId);
    await _saveIds();
  }

  /// Keeps the anime out of the reminders made for everything in Watching,
  /// until the user turns a reminder on for it again.
  Future<void> optOutOfAutomatic(int animeId) async {
    _optedOut.add(animeId);
    await _saveIds();
  }

  /// Cancels the reminders that exist only because everything in Watching is
  /// followed, and forgets which anime were switched off. The anime the user
  /// followed themselves keep their reminders.
  Future<void> cancelAutomatic() async {
    for (final animeId in _automatic.toList()) {
      await cancelNotification(animeId);
    }
    _optedOut.clear();
    await _saveIds();
  }

  /// Cancels the pending reminders of the anime that are not for one of
  /// [episodes], and keeps following it.
  Future<void> cancelOtherEpisodes(
    int animeId, {
    required Set<int> episodes,
  }) async {
    await _cancelPending(
      animeId,
      keep: {for (final episode in episodes) reminderId(animeId, episode)},
    );
    if (episodes.isEmpty) {
      _notificationIds.remove(animeId);
      await _saveIds();
    }
  }

  Future<void> _cancelPending(int animeId, {required Set<int> keep}) async {
    final ids = {animeId};
    try {
      for (final request in await _plugin.pendingNotificationRequests()) {
        if (animeIdOf(request.id, request.payload) == animeId) {
          ids.add(request.id);
        }
      }
    } on Exception catch (e) {
      _logger.w('Pending lookup before cancel: $e');
    }
    for (final id in ids.difference(keep)) {
      try {
        await _plugin.cancel(id: id);
      } on Exception catch (e) {
        _logger.e('Failed to cancel: $id: $e');
      }
    }
  }

  Future<void> cleanupStaleNotifications() async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      final pendingIds = {for (final n in pending) animeIdOf(n.id, n.payload)};
      _notificationIds.removeWhere((id) => !pendingIds.contains(id));
      _automatic.removeWhere((id) => !pendingIds.contains(id));
      await _saveIds();
    } on Exception catch (e) {
      _logger.w('Stale cleanup: $e');
    }
  }

  /// Whether the anime has a reminder pending or is followed for every
  /// episode.
  Future<bool> isNotificationScheduled(int animeId) async {
    if (_followed.containsKey(animeId)) return true;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      return pending.any((n) => animeIdOf(n.id, n.payload) == animeId);
    } on Exception catch (e) {
      _logger.w('Pending check failed: $e');
      return _notificationIds.contains(animeId);
    }
  }

  void dispose() {
    unawaited(_notificationTapController.close());
  }
}
