import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/mal_user.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/profile/domain/entities/profile_insights.dart';
import 'package:animal/features/profile/domain/entities/year_recap.dart';
import 'package:animal/features/profile/domain/usecases/get_profile_insights.dart';
import 'package:animal/features/profile/domain/usecases/get_year_recap.dart';
import 'package:animal/shared/providers/anime_list_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fetches the current user's MAL profile info.
final userInfoProvider = FutureProvider<MalUser?>((ref) {
  final repo = ref.watch(animeRepositoryProvider);
  return repo.getUserInfo();
});

/// The five cached lists as one, read once for everything computed from them.
final profileListsProvider = FutureProvider<List<Anime>>((ref) async {
  final lists = await Future.wait([
    for (final status in WatchStatus.values)
      ref.watch(userAnimeListProvider(status).future),
  ]);
  return [for (final list in lists) ...list];
});

/// Aggregates the whole personal list into the numbers behind the charts.
final profileInsightsProvider = FutureProvider<ProfileInsights>((ref) async {
  final anime = await ref.watch(profileListsProvider.future);
  return const GetProfileInsights()(anime);
});

/// The years in which a title was last updated, latest first. Empty until the
/// lists are loaded.
final recapYearsProvider = Provider<List<int>>((ref) {
  final anime = ref.watch(profileListsProvider).value;
  return anime == null ? const [] : const GetYearRecap().years(anime);
});

/// The year the user picked, null until they pick one.
class RecapYearChoice extends Notifier<int?> {
  @override
  int? build() => null;

  int? get year => state;

  set year(int? value) => state = value;
}

final recapYearChoiceProvider = NotifierProvider<RecapYearChoice, int?>(
  RecapYearChoice.new,
);

/// The year being recapped: the pick while it still has activity, otherwise the
/// current year or the latest one that has some. Null when no year has any.
final selectedRecapYearProvider = Provider<int?>((ref) {
  final years = ref.watch(recapYearsProvider);
  final choice = ref.watch(recapYearChoiceProvider);
  if (choice != null && years.contains(choice)) return choice;
  return const GetYearRecap().defaultYear(years);
});

/// The recap of [selectedRecapYearProvider], null when no year has activity.
final yearRecapProvider = Provider<YearRecap?>((ref) {
  final year = ref.watch(selectedRecapYearProvider);
  final anime = ref.watch(profileListsProvider).value;
  if (year == null || anime == null) return null;
  return const GetYearRecap()(anime, year: year);
});
