import 'package:animal/features/profile/domain/entities/profile_insights.dart';

class RecapTitle {
  const new({
    required this.id,
    required this.title,
    required this.score,
    this.imageUrl = '',
    this.mean,
  });

  final int id;
  final String title;
  final String imageUrl;

  /// The score the user gave, 1 to 10.
  final int score;

  /// The MAL mean score.
  final double? mean;
}

/// What the cached lists say about the titles whose last list update fell in
/// [year]. MAL gives no start or finish dates in lists, so the update date is
/// the only trace of when something was watched.
class YearRecap {
  const new({
    required this.year,
    required this.titlesUpdated,
    required this.titlesCompleted,
    required this.episodesFinished,
    required this.meanScore,
    required this.topGenres,
    required this.busiestMonth,
    required this.topRated,
  });

  final int year;
  final int titlesUpdated;

  /// Titles of the year that are on the Completed list.
  final int titlesCompleted;

  /// Episodes of the completed titles.
  final int episodesFinished;

  /// Mean of the scores given (1 to 10), null when none was given.
  final double? meanScore;

  /// Genres by number of titles, most common first.
  final List<CountEntry> topGenres;

  /// The month with the most updates, null when the year has none.
  final MonthActivity? busiestMonth;

  /// The best scored titles, best first.
  final List<RecapTitle> topRated;

  bool get isEmpty => titlesUpdated == 0;
}
