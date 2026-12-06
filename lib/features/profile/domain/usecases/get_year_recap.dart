import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/profile/domain/entities/profile_insights.dart';
import 'package:animal/features/profile/domain/entities/year_recap.dart';

class GetYearRecap {
  const new();

  static const topCount = 3;

  /// The years in which any title was last updated, latest first.
  List<int> years(Iterable<Anime> anime) {
    final found = <int>{};
    for (final item in anime) {
      final updated = _updated(item);
      if (updated != null) found.add(updated.year);
    }
    return found.toList()..sort((a, b) => b.compareTo(a));
  }

  /// The current year when it has activity, otherwise the latest year that
  /// has. [years] must be latest first, as [GetYearRecap.years] returns it.
  int? defaultYear(List<int> years, {DateTime? now}) {
    if (years.isEmpty) return null;
    final current = (now ?? DateTime.now()).year;
    return years.contains(current) ? current : years.first;
  }

  YearRecap call(Iterable<Anime> anime, {required int year}) {
    final seen = <int>{};
    final genres = <String, int>{};
    final months = List<int>.filled(12, 0);
    final rated = <Anime>[];
    var updatedCount = 0;
    var completed = 0;
    var episodes = 0;
    var scoreSum = 0;

    for (final item in anime) {
      if (!seen.add(item.id)) continue;
      final updated = _updated(item);
      if (updated == null || updated.year != year) continue;

      updatedCount++;
      months[updated.month - 1]++;

      for (final name in {for (final genre in item.genres) genre.name}) {
        genres.update(name, (count) => count + 1, ifAbsent: () => 1);
      }

      final listStatus = item.myListStatus;
      if (listStatus?.status == WatchStatus.completed) {
        completed++;
        final count = item.numEpisodes;
        if (count != null && count > 0) episodes += count;
      }

      final score = listStatus?.score ?? 0;
      if (score >= 1 && score <= 10) {
        scoreSum += score;
        rated.add(item);
      }
    }

    rated.sort(_byRating);

    var busiest = -1;
    for (var i = 0; i < months.length; i++) {
      if (months[i] > 0 && (busiest < 0 || months[i] > months[busiest])) {
        busiest = i;
      }
    }

    return YearRecap(
      year: year,
      titlesUpdated: updatedCount,
      titlesCompleted: completed,
      episodesFinished: episodes,
      meanScore: rated.isEmpty ? null : scoreSum / rated.length,
      topGenres: _ranked(genres).take(topCount).toList(),
      busiestMonth: busiest < 0
          ? null
          : MonthActivity(
              month: DateTime(year, busiest + 1),
              count: months[busiest],
            ),
      topRated: [
        for (final item in rated.take(topCount))
          RecapTitle(
            id: item.id,
            title: item.title,
            imageUrl: item.mainPicture?.medium ?? item.mainPicture?.large ?? '',
            score: item.myListStatus!.score!,
            mean: item.mean,
          ),
      ],
    );
  }

  DateTime? _updated(Anime item) =>
      DateTime.tryParse(item.myListStatus?.updatedAt ?? '')?.toLocal();

  int _byRating(Anime a, Anime b) {
    final byScore = b.myListStatus!.score!.compareTo(a.myListStatus!.score!);
    if (byScore != 0) return byScore;
    final byMean = (b.mean ?? -1).compareTo(a.mean ?? -1);
    if (byMean != 0) return byMean;
    final byTitle = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    return byTitle != 0 ? byTitle : a.id.compareTo(b.id);
  }

  List<CountEntry> _ranked(Map<String, int> counts) {
    return [for (final e in counts.entries) CountEntry(e.key, e.value)]
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.label.compareTo(b.label);
      });
  }
}
