import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';

/// The episodes watched as the app shows them. An entry marked Completed has
/// seen every episode, even when the list stored a lower count (set from
/// somewhere that did not fill it in), so it reads as the full [total].
int? displayedWatched(MyListStatus? list, int? total) {
  if (list == null) return null;
  final watched = list.numEpisodesWatched;
  if (list.status == WatchStatus.completed && total != null && total > 0) {
    return (watched ?? 0) < total ? total : watched;
  }
  return watched;
}
