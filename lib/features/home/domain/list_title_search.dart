import 'package:animal/data/models/anime.dart';

const _folds = {
  'a': 'àáâãäåāăą',
  'c': 'çćčĉċ',
  'd': 'ďđ',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'i': 'ìíîïĩīĭįı',
  'l': 'łĺļľ',
  'n': 'ñńņň',
  'o': 'òóôõöøōŏő',
  'r': 'ŕŗř',
  's': 'śŝşš',
  't': 'ţťŧ',
  'u': 'ùúûüũūŭůűų',
  'y': 'ýÿŷ',
  'z': 'źżž',
};

final Map<int, String> _plainOf = {
  for (final entry in _folds.entries)
    for (final rune in entry.value.runes) rune: entry.key,
};

const _combiningFirst = 0x300;
const _combiningLast = 0x36f;

final RegExp _whitespace = RegExp(r'\s+');

/// Lower-cases [text] and strips the Latin accents and macrons romanised
/// titles use, so `shōwa` and `Showa` are the same word.
String foldTitle(String text) {
  final buffer = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    if (rune >= _combiningFirst && rune <= _combiningLast) continue;
    final plain = _plainOf[rune];
    if (plain == null) {
      buffer.writeCharCode(rune);
    } else {
      buffer.write(plain);
    }
  }
  return buffer.toString();
}

/// The entries of [list] one of whose titles (main, English, Japanese or a
/// synonym) holds every word of [query], in the order of [list]. An empty
/// [query] keeps everything.
List<Anime> findInList(List<Anime> list, String query) {
  final words = foldTitle(query)
      .split(_whitespace)
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return list;
  return [
    for (final anime in list)
      if (_titlesOf(anime).any((title) => words.every(title.contains))) anime,
  ];
}

Iterable<String> _titlesOf(Anime anime) {
  final alternative = anime.alternativeTitles;
  return [
    anime.title,
    ?alternative?.en,
    ?alternative?.ja,
    ...?alternative?.synonyms,
  ].map(foldTitle);
}
