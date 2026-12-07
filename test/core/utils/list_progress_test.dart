import 'package:animal/core/utils/list_progress.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MyListStatus status(WatchStatus s, int? watched) =>
      MyListStatus(status: s, numEpisodesWatched: watched);

  test('no list entry has no count', () {
    expect(displayedWatched(null, 12), isNull);
  });

  test('a watching entry shows what was stored', () {
    expect(displayedWatched(status(WatchStatus.watching, 5), 12), 5);
    expect(displayedWatched(status(WatchStatus.watching, null), 12), isNull);
  });

  test('a completed entry with fewer episodes reads as every episode', () {
    expect(displayedWatched(status(WatchStatus.completed, 5), 12), 12);
    expect(displayedWatched(status(WatchStatus.completed, 0), 12), 12);
    expect(displayedWatched(status(WatchStatus.completed, null), 12), 12);
  });

  test('a completed entry that already has them all is unchanged', () {
    expect(displayedWatched(status(WatchStatus.completed, 12), 12), 12);
  });

  test('a completed entry never shows fewer than it has stored', () {
    expect(displayedWatched(status(WatchStatus.completed, 14), 12), 14);
  });

  test('an unknown total leaves a completed entry as stored', () {
    expect(displayedWatched(status(WatchStatus.completed, 5), null), 5);
    expect(displayedWatched(status(WatchStatus.completed, 5), 0), 5);
  });

  test('other statuses keep their own count even when finished airing', () {
    expect(displayedWatched(status(WatchStatus.dropped, 3), 12), 3);
    expect(displayedWatched(status(WatchStatus.onHold, 7), 12), 7);
    expect(displayedWatched(status(WatchStatus.planToWatch, 0), 12), 0);
  });
}
