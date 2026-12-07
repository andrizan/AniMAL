import 'package:animal/core/utils/markup_utils.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _show(String text) => parseMarkup(text).map((s) {
  final style =
      '${s.bold ? 'b' : ''}${s.italic ? 'i' : ''}${s.strike ? 's' : ''}'
      '${s.code ? 'c' : ''}';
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

  group('code', () {
    test('reads an inline code run', () {
      expect(_show('run `flutter test` now'), [
        ':run ',
        'c:flutter test',
        ': now',
      ]);
    });

    test('leaves markers inside code as written', () {
      expect(_show('`**not bold** and _x_ [a](https://x.test)`'), [
        'c:**not bold** and _x_ [a](https://x.test)',
      ]);
    });

    test('a longer fence holds a backtick', () {
      expect(_show('``a ` b``'), ['c:a ` b']);
    });

    test('strips one space from each side', () {
      expect(_show('`` `x` ``'), ['c:`x`']);
      expect(_show('` a `'), ['c:a']);
      expect(_show('`  `'), ['c:  ']);
    });

    test('an unclosed backtick stays', () {
      expect(_show('a `b'), [':a `b']);
      expect(_show('a ``b` c'), [':a ``b` c']);
    });

    test('code inside bold keeps the bold', () {
      expect(_show('**run `x` now**'), ['b:run ', 'bc:x', 'b: now']);
    });

    test('an escaped backtick is text', () {
      expect(_show(r'a \`b\` c'), [':a `b` c']);
    });

    test('a code run can start the line', () {
      expect(_show('`a` b'), ['c:a', ': b']);
    });
  });

  group('emphasis, in depth', () {
    test('reads bold italic', () {
      expect(_show('***both***'), ['bi:both']);
      expect(_show('a ___both___ b'), [':a ', 'bi:both', ': b']);
    });

    test('reads bold around italic and italic around bold', () {
      expect(_show('**a *b* c**'), ['b:a ', 'bi:b', 'b: c']);
      expect(_show('*a **b** c*'), ['i:a ', 'bi:b', 'i: c']);
    });

    test('strike nests with bold', () {
      expect(_show('~~**a** b~~'), ['bs:a', 's: b']);
    });

    test('a single tilde stays', () {
      expect(_show('~a~ and ~~~b~~~'), [':~a~ and ~~~b~~~']);
    });

    test('unmatched markers stay literal', () {
      expect(_show('**a'), [':**a']);
      expect(_show('a**'), [':a**']);
      expect(_show('*a'), [':*a']);
      expect(_show('~~a'), [':~~a']);
      expect(_show('**a*'), [':*', 'i:a']);
      expect(_show('a * b'), [':a * b']);
      expect(_show('_ a _'), [':_ a _']);
    });

    test('a star inside a word is emphasis, an underscore is not', () {
      expect(_show('a*b*c'), [':a', 'i:b', ':c']);
      expect(_show('a_b_c'), [':a_b_c']);
    });

    test('emphasis before punctuation', () {
      expect(_show('(**a**), *b*.'), [':(', 'b:a', ':), ', 'i:b', ':.']);
    });

    test('an escaped marker is text', () {
      expect(_show(r'\*a\* and \_b\_'), [':*a* and _b_']);
      expect(_show(r'\**a**'), [':*', 'i:a', ':*']);
    });

    test('a backslash before a letter stays', () {
      expect(_show(r'C:\Users\me'), [r':C:\Users\me']);
    });

    test('an escaped backslash is one backslash', () {
      expect(_show(r'a\\b'), [r':a\b']);
    });

    test('a bold label with a colon', () {
      expect(_show('**Full Changelog**: https://x.test/a'), [
        'b:Full Changelog',
        ':: ',
        '@https://x.test/a:https://x.test/a',
      ]);
    });

    test('a changelog scope in bold', () {
      expect(_show('**feat(card):** keep it'), ['b:feat(card):', ': keep it']);
    });

    test('newlines split emphasis and are kept', () {
      expect(_show('a\n**b**'), [':a\n', 'b:b']);
    });

    test('Japanese text next to markers', () {
      expect(_show('これは**太字**です'), [':これは', 'b:太字', ':です']);
    });
  });

  group('links, in depth', () {
    test('keeps parentheses inside an address', () {
      expect(_show('[w](https://en.wikipedia.org/wiki/Foo_(bar)) end'), [
        '@https://en.wikipedia.org/wiki/Foo_(bar):w',
        ': end',
      ]);
    });

    test('a bare address keeps balanced parentheses', () {
      expect(_show('see https://en.wikipedia.org/wiki/Foo_(bar) now'), [
        ':see ',
        '@https://en.wikipedia.org/wiki/Foo_(bar):https://en.wikipedia.org/wiki/Foo_(bar)',
        ': now',
      ]);
    });

    test(
      'a bare address drops trailing punctuation and a closing parenthesis',
      () {
        expect(_show('(see https://x.test/a).'), [
          ':(see ',
          '@https://x.test/a:https://x.test/a',
          ':).',
        ]);
        expect(_show('go to https://x.test/a, then https://x.test/b!'), [
          ':go to ',
          '@https://x.test/a:https://x.test/a',
          ':, then ',
          '@https://x.test/b:https://x.test/b',
          ':!',
        ]);
        expect(_show('https://x.test/a...'), [
          '@https://x.test/a:https://x.test/a',
          ':...',
        ]);
      },
    );

    test('a bare address inside bold closes the bold', () {
      expect(_show('**https://x.test/a**'), [
        'b@https://x.test/a:https://x.test/a',
      ]);
    });

    test('a bare address keeps its underscores and query', () {
      expect(_show('https://x.test/a_b_c?q=1&r=2#top'), [
        '@https://x.test/a_b_c?q=1&r=2#top:https://x.test/a_b_c?q=1&r=2#top',
      ]);
    });

    test('a bare address is found after a bracket', () {
      expect(_show('[https://x.test/a]'), [
        ':[',
        '@https://x.test/a:https://x.test/a',
        ':]',
      ]);
    });

    test('an angle bracket address is a link', () {
      expect(_show('<https://x.test/a?b=1> end'), [
        '@https://x.test/a?b=1:https://x.test/a?b=1',
        ': end',
      ]);
    });

    test('other angle brackets stay as written', () {
      expect(_show('<b>bold</b> <div> <ftp://x>'), [
        ':<b>bold</b> <div> <ftp://x>',
      ]);
    });

    test('a link label can hold emphasis and code', () {
      expect(_show('[**bold** and `code`](https://x.test/a)'), [
        'b@https://x.test/a:bold',
        '@https://x.test/a: and ',
        'c@https://x.test/a:code',
      ]);
    });

    test('a link title is dropped', () {
      expect(_show('[a](https://x.test/a "Title here") b'), [
        '@https://x.test/a:a',
        ': b',
      ]);
    });

    test('an address in angle brackets may hold spaces', () {
      expect(_show('[a](<https://x.test/a b>)'), ['@https://x.test/a b:a']);
    });

    test('an address with an escaped parenthesis', () {
      expect(_show(r'[a](https://x.test/a\)b)'), ['@https://x.test/a)b:a']);
    });

    test('a scheme other than http and https is not a link', () {
      expect(_show('[click](javascript:alert(1)) now'), [':click now']);
      expect(_show('[open](file:///etc/passwd)'), [':open']);
      expect(_show('[mail](mailto:a@b.c)'), [':mail']);
      expect(_show('[rel](./local.md)'), [':rel']);
      expect(_show('[data](data:text/html;base64,AAAA)'), [':data']);
    });

    test('the scheme is read without regard to case', () {
      expect(_show('[a](HTTPS://X.test/a)'), ['@HTTPS://X.test/a:a']);
      expect(_show('HTTP://X.test/a'), ['@HTTP://X.test/a:HTTP://X.test/a']);
    });

    test('a label with nothing in it shows the address', () {
      expect(_show('[](https://x.test/a)'), [
        '@https://x.test/a:https://x.test/a',
      ]);
    });

    test('brackets that are not a link stay', () {
      expect(_show('[a] and [b](not closed'), [':[a] and [b](not closed']);
      expect(_show('[skip ci] and (x)'), [':[skip ci] and (x)']);
      expect(_show('[a]()'), [':a']);
    });

    test('a word before an address keeps it text', () {
      expect(_show('xhttps://x.test/a'), [':xhttps://x.test/a']);
    });

    test('an address by itself or with nothing after the scheme', () {
      expect(_show('https:// and http://'), [':https:// and http://']);
    });

    test('a label may not hold another link', () {
      expect(_show('[see https://x.test/b](https://x.test/a)'), [
        '@https://x.test/a:see https://x.test/b',
      ]);
    });
  });

  group('images', () {
    test('show the alt text and nothing else', () {
      expect(_show('![a cat](https://x.test/cat.png) sat'), [':a cat sat']);
    });

    test('an image without alt text says image', () {
      expect(_show('![](https://x.test/cat.png)'), [':image']);
    });

    test('an image in a link keeps the link on the alt text', () {
      expect(_show('[![build](https://x.test/b.svg)](https://x.test/ci)'), [
        '@https://x.test/ci:build',
      ]);
    });

    test('markup in the alt text is read as text', () {
      expect(_show('![a **b**](https://x.test/c.png)'), [':a b']);
    });

    test('a broken image stays', () {
      expect(_show('![alt](https://x.test/c.png'), [
        ':![alt](',
        '@https://x.test/c.png:https://x.test/c.png',
      ]);
      expect(_show('! [a](https://x.test/c)'), [':! ', '@https://x.test/c:a']);
    });

    test('any address is hidden behind the alt text', () {
      expect(_show('![x](javascript:alert(1))'), [':x']);
    });
  });

  group('untrusted input', () {
    test('html is shown as written', () {
      expect(_show('<script>alert(1)</script> <img src=x onerror=y>'), [
        ':<script>alert(1)</script> <img src=x onerror=y>',
      ]);
    });

    test('the characters the old reader used as placeholders are text', () {
      expect(_show('\uE0000\uE001 x'), [':\uE0000\uE001 x']);
      expect(_show('\uE00099\uE001 [a](https://x.test/a)'), [
        ':\uE00099\uE001 ',
        '@https://x.test/a:a',
      ]);
    });

    test('a very long line is shown as it is', () {
      final line = '**a** ' * 5000;

      final spans = parseMarkup(line);

      expect(spans.map((s) => s.text).join(), line);
    });

    test('many unmatched markers stay fast', () {
      final stopwatch = Stopwatch()..start();
      [
        '*a ' * 3000,
        '_a ' * 3000,
        '[a ' * 3000,
        '`a ' * 3000,
        '``a `a ' * 1000,
        '**a *b ' * 1000,
        '[a](b ' * 1000,
        '![a](b ' * 1000,
        '<h ' * 3000,
        'http://a ' * 1000,
        '*_~~' * 2000,
        '[[[[[[[[' * 1000,
        '((((((((' * 1000,
      ].forEach(parseMarkup);

      expect(stopwatch.elapsedMilliseconds, lessThan(5000));
    });

    test('random punctuation never throws', () {
      const alphabet = '*_~`[]()<>!\\ \nhttp://a.b"\'#';
      var seed = 11;
      for (var round = 0; round < 500; round++) {
        final text = StringBuffer();
        for (var i = 0; i < 60; i++) {
          seed = (seed * 1103515245 + 12345) & 0x7fffffff;
          text.write(alphabet[seed % alphabet.length]);
        }
        expect(
          () => parseMarkup(text.toString()),
          returnsNormally,
          reason: text.toString(),
        );
      }
    });
  });
}
