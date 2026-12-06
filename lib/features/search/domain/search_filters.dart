import 'package:animal/data/models/anime.dart';

/// The most results MAL's search returns in one request.
const filteredSearchLimit = 100;

/// The earliest year the year filter offers.
const firstSearchYear = 1960;

enum SearchFormat {
  all('All formats', {}),
  tv('TV', {'tv'}),
  movie('Movie', {'movie'}),
  ova('OVA', {'ova'}),
  ona('ONA', {'ona'}),
  special('Special', {'special', 'tv_special'}),
  music('Music', {'music'});

  new(this.label, this.mediaTypes);

  final String label;
  final Set<String> mediaTypes;
}

enum SearchStatus {
  any('Any status', null),
  airing('Airing', 'currently_airing'),
  finished('Finished', 'finished_airing'),
  upcoming('Upcoming', 'not_yet_aired');

  new(this.label, this.malStatus);

  final String label;
  final String? malStatus;
}

/// What the search results are narrowed down to. MAL's search takes no
/// filters, so they are applied to the results it returns.
class SearchFilters {
  const new({
    this.format = SearchFormat.all,
    this.status = SearchStatus.any,
    this.year,
  });

  final SearchFormat format;
  final SearchStatus status;
  final int? year;

  bool get isActive =>
      format != SearchFormat.all || status != SearchStatus.any || year != null;

  bool matches(Anime anime) {
    if (format != SearchFormat.all &&
        !format.mediaTypes.contains(anime.mediaType)) {
      return false;
    }
    if (status != SearchStatus.any && anime.status != status.malStatus) {
      return false;
    }
    if (year != null && anime.startYear != year) return false;
    return true;
  }

  List<Anime> apply(List<Anime> anime) =>
      isActive ? anime.where(matches).toList() : anime;
}
