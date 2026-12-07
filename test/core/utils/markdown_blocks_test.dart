import 'package:animal/core/utils/markdown_blocks.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _dump(List<MarkdownBlock> blocks, [String indent = '']) => [
  for (final block in blocks)
    switch (block) {
      MarkdownHeading() => '${indent}h${block.level}:${block.text}',
      MarkdownParagraph() => '${indent}p:${block.text.replaceAll('\n', r'\n')}',
      MarkdownListItem() =>
        '$indent${'  ' * block.depth}'
            '${block.ordered ? '${block.number}.' : '-'} '
            '${block.text.replaceAll('\n', r'\n')}',
      MarkdownQuote() => '$indent>[${_dump(block.blocks).join(' | ')}]',
      MarkdownCode() =>
        '${indent}code(${block.language}):${block.text.replaceAll('\n', r'\n')}',
      MarkdownRule() => '$indent---',
      MarkdownRawText() => '${indent}raw:${block.text.replaceAll('\n', r'\n')}',
    },
];

List<String> _parse(String source) => _dump(parseMarkdownBlocks(source));

void main() {
  group('paragraphs', () {
    test('a blank line ends a paragraph', () {
      expect(_parse('one\n\ntwo'), ['p:one', 'p:two']);
    });

    test('lines of one paragraph join with a space', () {
      expect(_parse('one\ntwo\n  three'), ['p:one two three']);
    });

    test('two trailing spaces make a line break', () {
      expect(_parse('one  \ntwo'), [r'p:one\ntwo']);
    });

    test('a trailing backslash makes a line break', () {
      expect(_parse('one\\\ntwo'), [r'p:one\ntwo']);
    });

    test('an escaped trailing backslash is not a line break', () {
      expect(_parse('one\\\\\ntwo'), [r'p:one\\ two']);
    });

    test('a trailing backslash at the end of a paragraph stays', () {
      expect(_parse(r'one\'), [r'p:one\']);
    });

    test('trailing spaces at the end of a paragraph are dropped', () {
      expect(_parse('one  '), ['p:one']);
    });

    test('keeps the inline markers for the inline reader', () {
      expect(_parse('a **b** `c` [d](https://e.test)'), [
        'p:a **b** `c` [d](https://e.test)',
      ]);
    });

    test('a hash without a space is text', () {
      expect(_parse('#hashtag'), ['p:#hashtag']);
    });
  });

  group('headings', () {
    test('reads levels one to four', () {
      expect(_parse('# a\n## b\n### c\n#### d'), [
        'h1:a',
        'h2:b',
        'h3:c',
        'h4:d',
      ]);
    });

    test('levels five and six read as four', () {
      expect(_parse('##### a\n###### b'), ['h4:a', 'h4:b']);
    });

    test('seven hashes are text', () {
      expect(_parse('####### a'), ['p:####### a']);
    });

    test('drops the closing hashes', () {
      expect(_parse('## Title ##'), ['h2:Title']);
      expect(_parse('## C#'), ['h2:C#']);
      expect(_parse('## Issue #12'), ['h2:Issue #12']);
    });

    test('an empty heading is left out', () {
      expect(_parse('##\ntext'), ['p:text']);
      expect(_parse('## ##\ntext'), ['p:text']);
    });

    test('interrupts a paragraph and needs no blank line', () {
      expect(_parse('text\n## Head\nmore'), ['p:text', 'h2:Head', 'p:more']);
    });

    test('allows up to three spaces of indent', () {
      expect(_parse('   ## Head'), ['h2:Head']);
      expect(_parse('    ## Head'), ['p:## Head']);
    });

    test('the changelog heading keeps its brackets', () {
      expect(_parse('## [2.19.0] - 2026-12-07'), ['h2:[2.19.0] - 2026-12-07']);
    });
  });

  group('lists', () {
    test('reads the three bullet markers', () {
      expect(_parse('- a\n* b\n+ c'), ['- a', '- b', '- c']);
    });

    test('reads numbers from the first one', () {
      expect(_parse('1. a\n2. b\n3. c'), ['1. a', '2. b', '3. c']);
      expect(_parse('3. a\n3. b\n1. c'), ['3. a', '4. b', '5. c']);
    });

    test('reads a closing parenthesis as a number marker', () {
      expect(_parse('1) a\n2) b'), ['1. a', '2. b']);
    });

    test('nests by two spaces up to three levels', () {
      expect(_parse('- a\n  - b\n    - c\n- d'), [
        '- a',
        '  - b',
        '    - c',
        '- d',
      ]);
    });

    test('nests by four spaces up to three levels', () {
      expect(_parse('- a\n    - b\n        - c\n- d'), [
        '- a',
        '  - b',
        '    - c',
        '- d',
      ]);
    });

    test('nests by tabs', () {
      expect(_parse('- a\n\t- b\n\t\t- c'), ['- a', '  - b', '    - c']);
    });

    test('goes no deeper than three levels', () {
      expect(_parse('- a\n  - b\n    - c\n      - d\n        - e'), [
        '- a',
        '  - b',
        '    - c',
        '    - d',
        '    - e',
      ]);
    });

    test('returns to a shallower level', () {
      expect(_parse('- a\n  - b\n    - c\n  - d\n- e'), [
        '- a',
        '  - b',
        '    - c',
        '  - d',
        '- e',
      ]);
    });

    test('mixes ordered and bullet items', () {
      expect(_parse('1. a\n   - b\n   - c\n2. d\n   1. e\n   2. f'), [
        '1. a',
        '  - b',
        '  - c',
        '2. d',
        '  1. e',
        '  2. f',
      ]);
    });

    test('a nested numbered list starts again', () {
      expect(_parse('1. a\n   1. b\n   2. c\n2. d\n   1. e'), [
        '1. a',
        '  1. b',
        '  2. c',
        '2. d',
        '  1. e',
      ]);
    });

    test('a different marker at the same level restarts the number', () {
      expect(_parse('1. a\n2. b\n- c\n3. d'), ['1. a', '2. b', '- c', '3. d']);
    });

    test('a lone space of indent is the same level', () {
      expect(_parse('- a\n - b'), ['- a', '- b']);
    });

    test('a continuation line joins the item', () {
      expect(_parse('- one\n  two\n- three'), ['- one two', '- three']);
      expect(_parse('- one\ntwo'), ['- one two']);
    });

    test('a hard break inside an item', () {
      expect(_parse('- one  \n  two'), [r'- one\ntwo']);
    });

    test('a blank line between items keeps one list', () {
      expect(_parse('1. a\n\n2. b\n\n   text\n\n3. c'), [
        '1. a',
        r'2. b\ntext',
        '3. c',
      ]);
    });

    test('an unindented paragraph after a blank line ends the list', () {
      expect(_parse('- a\n\ntext\n\n- b'), ['- a', 'p:text', '- b']);
      expect(_parse('1. a\n\ntext\n\n3. b'), ['1. a', 'p:text', '3. b']);
    });

    test('a heading ends the list', () {
      expect(_parse('- a\n  - b\n## H\n- c'), ['- a', '  - b', 'h2:H', '- c']);
    });

    test('bold at the start of a line is not a bullet', () {
      expect(_parse('**Full Changelog**: x'), ['p:**Full Changelog**: x']);
      expect(_parse('*emphasis* text'), ['p:*emphasis* text']);
    });

    test('a dash without a space is text', () {
      expect(_parse('-not a list'), ['p:-not a list']);
    });

    test('a number in a paragraph does not start a list unless it is one', () {
      expect(_parse('text\n2024. was a year'), ['p:text 2024. was a year']);
      expect(_parse('text\n1. first'), ['p:text', '1. first']);
    });

    test('an empty item is left out', () {
      expect(_parse('- a\n-\n- b'), ['- a', '- b']);
    });

    test('a task item keeps its box as text', () {
      expect(_parse('- [x] done\n- [ ] todo'), ['- [x] done', '- [ ] todo']);
    });

    test('a code block inside an item does not break the numbering', () {
      expect(_parse('1. a\n   ```\n   code\n   ```\n2. b'), [
        '1. a',
        'code():code',
        '2. b',
      ]);
    });

    test('a long number is read', () {
      expect(_parse('123456789. a'), ['123456789. a']);
      expect(_parse('1234567890. a'), ['p:1234567890. a']);
    });
  });

  group('GitHub generated notes', () {
    test('reads a list of changes and the changelog link', () {
      const body = '''
## What's Changed
* feat: add a find field by @andrizan in https://github.com/a/b/pull/12
* fix(card): keep the reminder in view by @someone in https://github.com/a/b/pull/13

## New Contributors
* @someone made their first contribution in https://github.com/a/b/pull/13

**Full Changelog**: https://github.com/a/b/compare/v2.18.0...v2.19.0
''';

      expect(_parse(body), [
        "h2:What's Changed",
        '- feat: add a find field by @andrizan in https://github.com/a/b/pull/12',
        '- fix(card): keep the reminder in view by @someone in https://github.com/a/b/pull/13',
        'h2:New Contributors',
        '- @someone made their first contribution in https://github.com/a/b/pull/13',
        'p:**Full Changelog**: https://github.com/a/b/compare/v2.18.0...v2.19.0',
      ]);
    });

    test('reads the changelog the release workflow produces', () {
      const body = '''
## [2.19.0] - 2026-12-07

### Chores

- Bump version to 2.18.0+26 [skip ci]

### Features

- Find in the list and sort by your score or last update
- Add a pure black option for OLED screens
''';

      expect(_parse(body), [
        'h2:[2.19.0] - 2026-12-07',
        'h3:Chores',
        '- Bump version to 2.18.0+26 [skip ci]',
        'h3:Features',
        '- Find in the list and sort by your score or last update',
        '- Add a pure black option for OLED screens',
      ]);
    });
  });

  group('quotes', () {
    test('a quote holds its own blocks', () {
      expect(_parse('> note\n> more\n>\n> - a\n> - b'), [
        '>[p:note more | - a | - b]',
      ]);
    });

    test('reads a quote without a space after the marker', () {
      expect(_parse('>note'), ['>[p:note]']);
    });

    test('a lazy line continues the quote paragraph', () {
      expect(_parse('> one\ntwo\n\nthree'), ['>[p:one two]', 'p:three']);
    });

    test('a quote ends at a blank line', () {
      expect(_parse('> one\n\n> two'), ['>[p:one]', '>[p:two]']);
    });

    test('a heading ends a lazy continuation', () {
      expect(_parse('> one\n## H'), ['>[p:one]', 'h2:H']);
    });

    test('a quote can hold code and a heading', () {
      expect(_parse('> ## H\n> ```\n> x\n> ```'), ['>[h2:H | code():x]']);
    });

    test('nests a quote', () {
      expect(_parse('> a\n> > b'), ['>[p:a | >[p:b]]']);
    });

    test('an empty quote is left out', () {
      expect(_parse('>\n>\ntext'), ['p:text']);
    });

    test('a deeply nested quote stops nesting', () {
      final blocks = parseMarkdownBlocks('>>>>>> deep');
      var quotes = 0;
      var current = blocks;
      while (current.length == 1 && current.single is MarkdownQuote) {
        quotes++;
        current = (current.single as MarkdownQuote).blocks;
      }
      expect(quotes, lessThanOrEqualTo(4));
      expect(current, isNotEmpty);
    });
  });

  group('code', () {
    test('reads a fence with a language', () {
      expect(_parse('```dart\nvar a = 1;\n```'), ['code(dart):var a = 1;']);
    });

    test('reads a fence without a language', () {
      expect(_parse('```\none\ntwo\n```'), [r'code():one\ntwo']);
    });

    test('reads tilde fences', () {
      expect(_parse('~~~sh\nls\n~~~'), ['code(sh):ls']);
    });

    test('keeps markdown inside code as written', () {
      expect(_parse('```\n# not a heading\n- not a list\n**x**\n```'), [
        r'code():# not a heading\n- not a list\n**x**',
      ]);
    });

    test('keeps blank lines and indentation inside code', () {
      expect(_parse('```\n  a\n\n    b\n```'), [r'code():  a\n\n    b']);
    });

    test('only the language word counts from the info string', () {
      expect(_parse('```js title="x"\n1\n```'), ['code(js):1']);
    });

    test('a longer fence is not closed by a shorter one', () {
      expect(_parse('````\n```\ninner\n```\n````'), [
        r'code():```\ninner\n```',
      ]);
    });

    test('a tilde fence is not closed by backticks', () {
      expect(_parse('~~~\na\n```\nb\n~~~'), [r'code():a\n```\nb']);
    });

    test('an unclosed fence runs to the end', () {
      expect(_parse('text\n```\nstill code\n- here'), [
        'p:text',
        r'code():still code\n- here',
      ]);
    });

    test('an unclosed fence at the very end is empty code', () {
      expect(_parse('```'), ['code():']);
    });

    test('an empty fence is empty code', () {
      expect(_parse('```\n```'), ['code():']);
    });

    test('a fence interrupts a paragraph', () {
      expect(_parse('text\n```\ncode\n```\nafter'), [
        'p:text',
        'code():code',
        'p:after',
      ]);
    });

    test('backticks in the info string are not a fence', () {
      expect(_parse('```inline``` text'), ['p:```inline``` text']);
    });

    test('an indented fence loses its indent inside', () {
      expect(_parse('- a\n  ```sh\n  ls\n    -l\n  ```'), [
        '- a',
        r'code(sh):ls\n  -l',
      ]);
    });

    test('drops blank lines at the end of the code', () {
      expect(_parse('```\ncode\n\n\n```'), ['code():code']);
    });
  });

  group('rules', () {
    test('reads dashes, stars and underscores', () {
      expect(_parse('---\n***\n___'), ['---', '---', '---']);
    });

    test('allows spaces between the marks and more than three', () {
      expect(_parse('- - -\n* * *\n------'), ['---', '---', '---']);
    });

    test('two marks are not a rule', () {
      expect(_parse('--'), ['p:--']);
    });

    test('interrupts a paragraph', () {
      expect(_parse('text\n---\nmore'), ['p:text', '---', 'p:more']);
    });

    test('ends a list', () {
      expect(_parse('- a\n---\n- b'), ['- a', '---', '- b']);
    });
  });

  group('raw text', () {
    test('a one line comment is a raw paragraph', () {
      expect(_parse('<!-- a note -->\ntext'), [
        'raw:<!-- a note -->',
        'p:text',
      ]);
    });

    test('a comment over several lines is one raw block', () {
      expect(_parse('<!--\nline one\n\nline two\n-->\ntext'), [
        r'raw:<!--\nline one\n\nline two\n-->',
        'p:text',
      ]);
    });

    test('an unclosed comment ends at the next blank line', () {
      expect(_parse('<!-- never closed\nmore\n\ntext'), [
        r'raw:<!-- never closed\nmore',
        'p:text',
      ]);
    });

    test('a comment inside a paragraph stays inline', () {
      expect(_parse('text <!-- c --> more'), ['p:text <!-- c --> more']);
    });

    test('a table is kept as raw text', () {
      expect(_parse('| a | b |\n|---|---|\n| 1 | 2 |\n\nafter'), [
        r'raw:| a | b |\n|---|---|\n| 1 | 2 |',
        'p:after',
      ]);
    });

    test('a table without outer pipes', () {
      expect(_parse('a | b\n--|--\n1 | 2'), [r'raw:a | b\n--|--\n1 | 2']);
    });

    test('a line with a pipe alone is a paragraph', () {
      expect(_parse('a | b\ntext'), ['p:a | b text']);
    });
  });

  group('line endings and whitespace', () {
    test('reads CRLF and CR the same as LF', () {
      expect(_parse('# a\r\n\r\n- b\r\n- c\r\n\r\ntext\r\nmore'), [
        'h1:a',
        '- b',
        '- c',
        'p:text more',
      ]);
      expect(_parse('a\rb\r\rc'), ['p:a b', 'p:c']);
    });

    test('a hard break survives CRLF', () {
      expect(_parse('one  \r\ntwo'), [r'p:one\ntwo']);
    });

    test('ignores a byte order mark', () {
      expect(_parse('﻿# a'), ['h1:a']);
    });

    test('is empty for empty and blank input', () {
      expect(parseMarkdownBlocks(''), isEmpty);
      expect(parseMarkdownBlocks('   \n\n\t\r\n  '), isEmpty);
    });

    test('tabs indent like four spaces', () {
      expect(_parse('\t# a'), ['p:# a']);
      expect(_parse('- a\n\t- b'), ['- a', '  - b']);
    });
  });

  group('robustness', () {
    test('reads several thousand lines quickly', () {
      final lines = <String>[];
      for (var i = 0; i < 4000; i++) {
        lines.addAll([
          '## Heading $i',
          '- item **$i** with `code` and https://example.com/$i',
          '  - nested $i',
          '1. numbered $i',
          '> quote $i',
          '',
        ]);
      }
      final stopwatch = Stopwatch()..start();

      final blocks = parseMarkdownBlocks(lines.join('\n'));

      expect(blocks, hasLength(20000));
      expect(stopwatch.elapsedMilliseconds, lessThan(5000));
    });

    test('a very long paragraph is one block', () {
      final text = List.filled(5000, 'word word word').join('\n');

      final blocks = parseMarkdownBlocks(text);

      expect(blocks, hasLength(1));
      expect(
        (blocks.single as MarkdownParagraph).text.length,
        5000 * 14 + 4999,
      );
    });

    test('many unclosed comments and fences do not blow up', () {
      final comments = List.filled(5000, '<!-- open').join('\n');
      final fences = List.filled(2000, '```js').join('\n');

      expect(() => parseMarkdownBlocks(comments), returnsNormally);
      expect(() => parseMarkdownBlocks(fences), returnsNormally);
    });

    test('malformed input never throws', () {
      const samples = [
        '#',
        '>',
        '>>>',
        '-',
        '- ',
        '1.',
        '```',
        '~~~',
        '<!--',
        '|',
        '|---|',
        '| a |\n|---|',
        '* * ',
        r'\',
        '\u0000\u0001\u0002',
        '\u{1F600}',
        '- a\n\t\t\t\t- b',
        '    - a\n  - b\n- c',
        '999999999999999999999. big',
        '- a\n\n\n\n  b\n\n\n- c',
        '> ```\n> unclosed',
        '1. a\n  2. b\n    3. c\n      4. d\n        5. e',
      ];
      for (final sample in samples) {
        expect(
          () => parseMarkdownBlocks(sample),
          returnsNormally,
          reason: sample,
        );
      }
    });

    test('random punctuation never throws', () {
      const alphabet = '#>-*+1.`~|<!-\\ \n\t[]()_';
      var seed = 7;
      for (var round = 0; round < 300; round++) {
        final text = StringBuffer();
        for (var i = 0; i < 80; i++) {
          seed = (seed * 1103515245 + 12345) & 0x7fffffff;
          text.write(alphabet[seed % alphabet.length]);
        }
        expect(
          () => parseMarkdownBlocks(text.toString()),
          returnsNormally,
          reason: text.toString(),
        );
      }
    });
  });
}
