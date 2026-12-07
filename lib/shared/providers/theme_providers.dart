import 'dart:async';

import 'package:animal/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Theme mode provider.
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _storageKey = 'theme_mode';

  @override
  ThemeMode build() {
    unawaited(_loadTheme());
    return ThemeMode.dark;
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey);
    if (saved != null) {
      state = switch (saved) {
        'light' => ThemeMode.light,
        _ => ThemeMode.dark,
      };
    }
  }

  void setThemeMode(ThemeMode mode) {
    state = mode;
    unawaited(_saveTheme(mode));
  }

  Future<void> _saveTheme(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, mode.name);
  }

  void toggle() {
    final newMode = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    setThemeMode(newMode);
  }
}

/// Accent colour provider.
final accentProvider = NotifierProvider<AccentNotifier, AccentPreset>(
  AccentNotifier.new,
);

class AccentNotifier extends Notifier<AccentPreset> {
  static const _storageKey = 'accent';

  @override
  AccentPreset build() {
    unawaited(_loadAccent());
    return AccentPreset.sky;
  }

  Future<void> _loadAccent() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = AccentPreset.values.asNameMap()[prefs.get(_storageKey)];
    if (saved != null) state = saved;
  }

  void setAccent(AccentPreset accent) {
    state = accent;
    unawaited(_saveAccent(accent));
  }

  Future<void> _saveAccent(AccentPreset accent) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, accent.name);
  }
}

/// Pure black dark theme switch.
final amoledProvider = NotifierProvider<AmoledNotifier, bool>(
  AmoledNotifier.new,
);

class AmoledNotifier extends Notifier<bool> {
  static const _storageKey = 'amoled';

  @override
  bool build() {
    unawaited(_loadAmoled());
    return false;
  }

  Future<void> _loadAmoled() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.get(_storageKey);
    if (saved is bool) state = saved;
  }

  void setAmoled({required bool value}) {
    state = value;
    unawaited(_saveAmoled(value));
  }

  Future<void> _saveAmoled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_storageKey, value);
  }
}
