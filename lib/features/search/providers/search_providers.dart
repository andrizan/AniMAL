import 'dart:async';

import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/shared/providers/anime_providers.dart'
    show animeListVersionProvider, animeRepositoryProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Debounced FutureProvider family for anime search.
final FutureProviderFamily<List<Anime>, String> animeSearchProvider =
    FutureProvider.family<List<Anime>, String>((ref, query) {
      ref.watch(animeListVersionProvider);
      if (query.trim().length < ApiConstants.searchMinLength) {
        return Future.syncValue(<Anime>[]);
      }

      final completer = Completer<List<Anime>>();
      final timer = Timer(const Duration(milliseconds: 300), () async {
        if (completer.isCompleted) return;
        try {
          final repo = ref.read(animeRepositoryProvider);
          final result = await repo.searchAnime(query);
          if (!completer.isCompleted) completer.complete(result);
        } catch (e, st) {
          if (!completer.isCompleted) completer.completeError(e, st);
        }
      });
      ref.onDispose(timer.cancel);
      return completer.future;
    });

/// FutureProvider for anime ranking.
final animeRankingProvider = FutureProvider<List<Anime>>((ref) {
  final repo = ref.watch(animeRepositoryProvider);
  return repo.getAnimeRanking();
});
