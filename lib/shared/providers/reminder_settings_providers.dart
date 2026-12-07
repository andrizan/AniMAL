import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the user chose for reminders: how long before an episode they ring,
/// and whether every airing anime in Watching is followed.
@immutable
class ReminderSettings {
  const new({
    this.leadMinutes = ApiConstants.notificationLeadMinutes,
    this.followWatching = false,
  });

  static const List<int> leadOptions = [
    5,
    ApiConstants.notificationLeadMinutes,
    30,
    60,
  ];

  final int leadMinutes;
  final bool followWatching;

  ReminderSettings copyWith({int? leadMinutes, bool? followWatching}) =>
      ReminderSettings(
        leadMinutes: leadMinutes ?? this.leadMinutes,
        followWatching: followWatching ?? this.followWatching,
      );
}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
      ReminderSettingsNotifier.new,
    );

/// Holds the reminder settings and keeps them in SharedPreferences. It starts
/// on the defaults and takes the stored values as soon as they are read:
/// [ready] completes then.
class ReminderSettingsNotifier extends Notifier<ReminderSettings> {
  static const leadKey = 'reminder_lead_minutes';
  static const followWatchingKey = 'reminders_follow_watching';

  late Future<void> ready;

  @override
  ReminderSettings build() {
    ready = _load();
    return const ReminderSettings();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted) return;
      final lead = prefs.get(leadKey);
      final follow = prefs.get(followWatchingKey);
      state = ReminderSettings(
        leadMinutes: lead is int && ReminderSettings.leadOptions.contains(lead)
            ? lead
            : ApiConstants.notificationLeadMinutes,
        followWatching: follow is bool && follow,
      );
    } on Object catch (_) {}
  }

  Future<void> setLeadMinutes(int minutes) async {
    if (!ReminderSettings.leadOptions.contains(minutes)) return;
    await ready;
    state = state.copyWith(leadMinutes: minutes);
    await _save((prefs) => prefs.setInt(leadKey, minutes));
  }

  Future<void> setFollowWatching({required bool value}) async {
    await ready;
    state = state.copyWith(followWatching: value);
    await _save((prefs) => prefs.setBool(followWatchingKey, value));
  }

  Future<void> _save(Future<bool> Function(SharedPreferences) write) async {
    try {
      await write(await SharedPreferences.getInstance());
    } on Object catch (_) {}
  }
}
