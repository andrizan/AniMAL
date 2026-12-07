import 'package:animal/data/models/anime.dart';
import 'package:animal/features/home/domain/list_title_search.dart';
import 'package:flutter_test/flutter_test.dart';

Anime _anime(
  int id,
  String title, {
  String? en,
  String? ja,
  List<String> synonyms = const [],
}) => Anime(
  id: id,
  title: title,
  alternativeTitles: AlternativeTitles(en: en, ja: ja, synonyms: synonyms),
);

void main() {
  final library = [
    _anime(
      1,
      'Shingeki no Kyojin',
      en: 'Attack on Titan',
      ja: '進撃の巨人',
      synonyms: ['AoT', 'Snk'],
    ),
    _anime(2, 'Shōwa Genroku Rakugo Shinjū', en: 'Descending Stories'),
    const Anime(id: 3, title: 'Re:Zero kara Hajimeru Isekai Seikatsu'),
    _anime(4, 'Ōkami-san to Shichinin no Nakama-tachi', en: 'Wolf Girl'),
    _anime(5, 'Fate/stay night', en: '', ja: '', synonyms: ['']),
  ];

  List<int> found(String query) =>
      findInList(library, query).map((a) => a.id).toList();

  test('an empty or blank query keeps the very same list', () {
    expect(identical(findInList(library, ''), library), isTrue);
    expect(identical(findInList(library, '   '), library), isTrue);
  });

  group('matches', () {
    test('the main title', () => expect(found('kyojin'), [1]));

    test('the English title', () => expect(found('attack on'), [1]));

    test('the Japanese title', () => expect(found('進撃'), [1]));

    test('a synonym', () {
      expect(found('aot'), [1]);
      expect(found('snk'), [1]);
    });

    test('whatever the case', () {
      expect(found('ATTACK ON TITAN'), [1]);
      expect(found('rE:zErO'), [3]);
    });

    test('part of a word', () => expect(found('genro'), [2]));

    test('every word, in any order and across spacing', () {
      expect(found('titan attack'), [1]);
      expect(found('  attack    titan '), [1]);
    });

    test('words that sit in the same title only', () {
      expect(found('kyojin descending'), isEmpty);
    });

    test('punctuation split into words', () {
      expect(found('re zero'), [3]);
      expect(found('fate stay'), [5]);
    });
  });

  group('ignores accents', () {
    test('typed without them', () {
      expect(found('showa'), [2]);
      expect(found('shinju'), [2]);
      expect(found('okami'), [4]);
    });

    test('typed with them', () {
      expect(found('shōwa'), [2]);
      expect(found('ŌKAMI'), [4]);
    });

    test('written as a letter and a combining mark', () {
      expect(found('shōwa'), [2]);
    });
  });

  test('a query nothing holds finds nothing', () {
    expect(found('zzz'), isEmpty);
  });

  test('keeps the order of the list and does not touch it', () {
    final source = List<Anime>.of(library);

    expect(found('o'), [1, 2, 3, 4]);
    expect(source.map((a) => a.id), library.map((a) => a.id));
  });

  test('an anime without alternative titles matches on its title', () {
    final result = findInList(const [Anime(id: 9, title: 'Solo')], 'sol');

    expect(result.single.id, 9);
  });

  test('foldTitle lower-cases and strips accents', () {
    expect(foldTitle('ŌKAMI Shōwa Çé ñ'), 'okami showa ce n');
    expect(foldTitle('進撃の巨人 ABC'), '進撃の巨人 abc');
  });
}
