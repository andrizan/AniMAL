import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The queries that were searched last, newest first.
final searchHistoryProvider =
    NotifierProvider<SearchHistoryNotifier, List<String>>(
      SearchHistoryNotifier.new,
    );

class SearchHistoryNotifier extends Notifier<List<String>> {
  static const storageKey = 'search_history';
  static const maxEntries = 10;

  Future<void> _loaded = Future<void>.value();

  @override
  List<String> build() {
    _loaded = _load();
    return const [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(storageKey);
    if (saved == null || !ref.mounted) return;
    state = _tidy(saved);
  }

  List<String> _tidy(Iterable<String> queries) {
    final seen = <String>{};
    return [
      for (final query in queries.map((q) => q.trim()))
        if (query.length >= ApiConstants.searchMinLength &&
            seen.add(query.toLowerCase()))
          query,
    ].take(maxEntries).toList(growable: false);
  }

  Future<void> add(String query) async {
    final typed = query.trim();
    if (typed.length < ApiConstants.searchMinLength) return;
    await _loaded;
    if (!ref.mounted) return;
    await _save(_tidy([typed, ...state]));
  }

  Future<void> remove(String query) async {
    await _loaded;
    if (!ref.mounted) return;
    await _save([
      for (final entry in state)
        if (entry != query) entry,
    ]);
  }

  Future<void> clear() async {
    await _loaded;
    if (!ref.mounted) return;
    await _save(const []);
  }

  Future<void> _save(List<String> next) async {
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, next);
  }
}
