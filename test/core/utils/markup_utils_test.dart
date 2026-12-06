import 'package:animal/core/utils/markup_utils.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _show(String text) => parseMarkup(text).map((s) {
  final style =
      '${s.bold ? 'b' : ''}${s.italic ? 'i' : ''}${s.strike ? 's' : ''}';
  final url = s.url == null ? '' : '@${s.url}';
  return '$style$url:${s.text}';
}).toList();

void main() {
  group('plain text', () {
    test('is one unstyled run', () {
      expect(_show('Just text.'), [':Just text.']);
    });

    test('is nothing when empty', () {
      expect(parseMarkup(''), isEmpty);
    });
  });

  group('emphasis', () {
    test('reads bold written either way', () {
      expect(_show('a **b** c'), [':a ', 'b:b', ': c']);
      expect(_show('a __b__ c'), [':a ', 'b:b', ': c']);
    });

    test('reads italic written either way', () {
      expect(_show('a *b* c'), [':a ', 'i:b', ': c']);
      expect(_show('a _b_ c'), [':a ', 'i:b', ': c']);
    });

    test('reads strike-through', () {
      expect(_show('a ~~b~~ c'), [':a ', 's:b', ': c']);
    });

    test('keeps the colon of a bold label inside it', () {
      expect(_show('__Height:__ 164 cm'), ['b:Height:', ': 164 cm']);
    });

    test('nests italic inside bold', () {
      expect(_show('**bold _and italic_**'), ['b:bold ', 'bi:and italic']);
    });

    test('reads several runs on one line', () {
      expect(_show('__A:__ x __B:__ y'), ['b:A:', ': x ', 'b:B:', ': y']);
    });
  });

  group('markers that are not emphasis', () {
    test('underscores inside a word stay', () {
      expect(_show('snake_case_name'), [':snake_case_name']);
    });

    test('spaced stars stay', () {
      expect(_show('2 * 3 * 4'), [':2 * 3 * 4']);
    });

    test('an unpaired marker stays', () {
      expect(_show('**unclosed'), [':**unclosed']);
      expect(_show('open__'), [':open__']);
    });

    test('emphasis does not run across lines', () {
      expect(_show('**a\nb**'), [':**a\nb**']);
    });

    test('an empty pair stays', () {
      expect(_show('a **** b'), [':a **** b']);
    });
  });

  group('links', () {
    test('a markdown link keeps its label and address', () {
      expect(_show('See [Gon](https://anilist.co/character/30/Gon)!'), [
        ':See ',
        '@https://anilist.co/character/30/Gon:Gon',
        ':!',
      ]);
    });

    test('underscores in an address are not italic', () {
      expect(_show('[a](https://x.test/a_b_c) and _it_'), [
        '@https://x.test/a_b_c:a',
        ': and ',
        'i:it',
      ]);
    });

    test('a link can be bold', () {
      expect(_show('__[Gon](https://x.test/g)__ runs'), [
        'b@https://x.test/g:Gon',
        ': runs',
      ]);
    });

    test('a bare address is a link', () {
      expect(_show('go to https://x.test/p now'), [
        ':go to ',
        '@https://x.test/p:https://x.test/p',
        ': now',
      ]);
    });
  });
}
