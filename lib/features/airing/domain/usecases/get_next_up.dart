import 'package:animal/shared/providers/airing_entry.dart';

/// Picks the one entry of the airing week that comes next: the earliest
/// airing time still ahead of the clock, the lowest AniList id on a tie.
class GetNextUp {
  const new();

  /// The entry of [entries] airing next as of [now], or null when none is
  /// ahead. An entry whose countdown has run out is not ahead: it shows
  /// `Aired`, so it never carries the tag.
  AiringEntry? call(Iterable<AiringEntry> entries, DateTime now) {
    final clock = now.toUtc();
    AiringEntry? next;
    for (final entry in entries) {
      if (entry.airingAt.toUtc().difference(clock).inSeconds <= 0) continue;
      if (next == null || _isBefore(entry, next)) next = entry;
    }
    return next;
  }

  bool _isBefore(AiringEntry a, AiringEntry b) {
    final byTime = a.airingAt.compareTo(b.airingAt);
    if (byTime != 0) return byTime < 0;
    final byId = a.anilistId.compareTo(b.anilistId);
    if (byId != 0) return byId < 0;
    return a.episode < b.episode;
  }
}
