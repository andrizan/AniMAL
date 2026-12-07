/// A block of a markdown document. Inline emphasis, code and links stay as the
/// source text of the block and are read by `parseMarkup`.
sealed class MarkdownBlock {
  const new();
}

/// `#` to `####`; deeper headings are read as level 4.
final class MarkdownHeading extends MarkdownBlock {
  const new(this.level, this.text);

  final int level;
  final String text;
}

/// Lines of one paragraph, joined by a space; a hard break is a newline.
final class MarkdownParagraph extends MarkdownBlock {
  const new(this.text);

  final String text;
}

/// One bullet or numbered item. [depth] is 0 to 2; [number] is the position
/// shown for an ordered item and 0 for a bullet.
final class MarkdownListItem extends MarkdownBlock {
  const new({
    required this.depth,
    required this.ordered,
    required this.number,
    required this.text,
  });

  final int depth;
  final bool ordered;
  final int number;
  final String text;
}

final class MarkdownQuote extends MarkdownBlock {
  const new(this.blocks);

  final List<MarkdownBlock> blocks;
}

final class MarkdownCode extends MarkdownBlock {
  const new(this.text, {this.language = ''});

  final String text;
  final String language;
}

final class MarkdownRule extends MarkdownBlock {
  const new();
}

/// Text the reader does not draw (an HTML comment, a table): shown as written.
final class MarkdownRawText extends MarkdownBlock {
  const new(this.text);

  final String text;
}

const _maxQuoteDepth = 3;
const _maxListDepth = 2;

final _fenceOpen = RegExp(r'^( *)(`{3,}|~{3,})(.*)$');
final _heading = RegExp(r'^ {0,3}(#{1,6})(?=[ \t]|$)[ \t]*(.*)$');
final _headingClose = RegExp(r'(^|[ \t]+)#+$');
final _rule = RegExp(r'^ {0,3}([-*_])(?:[ \t]*\1){2,}[ \t]*$');
final _item = RegExp(r'^( *)([-+*]|\d{1,9}[.)])(?:( +)(.*)|$)');
final _quote = RegExp('^ {0,3}>');
final _comment = RegExp('^ {0,3}<!--');
final _tableDivider = RegExp(
  r'^ {0,3}\|?[ \t]*:?-+:?[ \t]*(?:\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*$',
);

/// Reads [source] as markdown blocks: headings, paragraphs, lists, quotes,
/// fenced code and rules. Anything else is kept as text, and no input throws.
List<MarkdownBlock> parseMarkdownBlocks(String source) {
  final text = source
      .replaceAll('﻿', '')
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  if (text.trim().isEmpty) return const [];
  return _BlockParser(text.split('\n'), 0).run();
}

String _expandTabs(String line) {
  if (!line.contains('\t')) return line;
  final out = StringBuffer();
  var column = 0;
  var leading = true;
  for (final unit in line.codeUnits) {
    if (leading && unit == 0x09) {
      final width = 4 - column % 4;
      out.write(' ' * width);
      column += width;
    } else {
      if (unit != 0x20) leading = false;
      out.writeCharCode(unit);
      column++;
    }
  }
  return out.toString();
}

bool _blank(String line) => line.trim().isEmpty;

int _indentOf(String line) {
  var n = 0;
  while (n < line.length && line.codeUnitAt(n) == 0x20) {
    n++;
  }
  return n;
}

bool _hardBreak(String line) {
  if (line.endsWith('  ')) return true;
  var slashes = 0;
  for (var i = line.length - 1; i >= 0 && line[i] == r'\'; i--) {
    slashes++;
  }
  return slashes.isOdd;
}

class _Open {
  new paragraph() : isItem = false, depth = 0, ordered = false, number = 0;

  new item({required this.depth, required this.ordered, required this.number})
    : isItem = true;

  final bool isItem;
  final int depth;
  final bool ordered;
  final int number;
  final _lines = <String>[];
  final _hard = <bool>[];
  bool blankSeen = false;

  void add(String line, {bool afterBlank = false}) {
    if (afterBlank && _hard.isNotEmpty) _hard[_hard.length - 1] = true;
    _hard.add(_hardBreak(line));
    _lines.add(line.trim());
  }

  String get text {
    final out = StringBuffer();
    for (var i = 0; i < _lines.length; i++) {
      var line = _lines[i];
      if (i > 0) out.write(_hard[i - 1] ? '\n' : ' ');
      if (i + 1 < _lines.length && _hard[i] && line.endsWith(r'\')) {
        line = line.substring(0, line.length - 1);
      }
      out.write(line);
    }
    return out.toString();
  }
}

class _BlockParser {
  new(this._lines, this._depth);

  final List<String> _lines;
  final int _depth;
  final _blocks = <MarkdownBlock>[];
  final _indents = <int>[];
  final _counters = <int?>[null, null, null];
  late final int _lastCommentClose = _lines.lastIndexWhere(
    (line) => line.contains('-->'),
  );
  _Open? _open;
  var _i = 0;

  List<MarkdownBlock> run() {
    while (_i < _lines.length) {
      _step(_expandTabs(_lines[_i]));
    }
    _flush();
    return _blocks;
  }

  void _step(String line) {
    if (_blank(line)) {
      final open = _open;
      if (open != null && open.isItem) {
        open.blankSeen = true;
      } else {
        _flush();
      }
      _i++;
      return;
    }
    final indent = _indentOf(line);

    final fence = _fenceOpen.firstMatch(line);
    if (fence != null && _validFence(fence)) {
      _flush();
      if (indent == 0) _resetList();
      _readFence(fence);
      return;
    }

    if (_quote.hasMatch(line) && _depth < _maxQuoteDepth) {
      _flush();
      _resetList();
      _readQuote();
      return;
    }

    final heading = _heading.firstMatch(line);
    if (heading != null) {
      _flush();
      if (indent == 0) _resetList();
      var text = heading.group(2)!.trimRight();
      text = text.replaceFirst(_headingClose, '').trim();
      final level = heading.group(1)!.length.clamp(1, 4);
      if (text.isNotEmpty) _blocks.add(MarkdownHeading(level, text));
      _i++;
      return;
    }

    if (_rule.hasMatch(line)) {
      _flush();
      if (indent == 0) _resetList();
      _blocks.add(const MarkdownRule());
      _i++;
      return;
    }

    if (_comment.hasMatch(line)) {
      _flush();
      _resetList();
      _readComment();
      return;
    }

    final item = _item.firstMatch(line);
    if (item != null && _startsItem(item)) {
      _flush();
      _readItem(item);
      return;
    }

    final open = _open;
    if (open != null) {
      if (open.isItem && open.blankSeen && indent < 2) {
        _flush();
        _resetList();
        _open = _Open.paragraph()..add(line);
      } else {
        open
          ..add(line, afterBlank: open.blankSeen)
          ..blankSeen = false;
      }
      _i++;
      return;
    }

    if (_startsTable(line)) {
      _resetList();
      _readTable();
      return;
    }
    _resetList();
    _open = _Open.paragraph()..add(line);
    _i++;
  }

  bool _startsItem(RegExpMatch match) {
    final open = _open;
    if (open == null || open.isItem) return true;
    final text = match.group(4) ?? '';
    if (text.trim().isEmpty) return false;
    final marker = match.group(2)!;
    final digits = marker.substring(0, marker.length - 1);
    final ordered =
        marker.codeUnitAt(0) >= 0x30 && marker.codeUnitAt(0) <= 0x39;
    return !ordered || int.parse(digits) == 1;
  }

  bool _startsBlock(String line) {
    if (_blank(line)) return false;
    final fence = _fenceOpen.firstMatch(line);
    if (fence != null && _validFence(fence)) return true;
    if (_quote.hasMatch(line) ||
        _heading.hasMatch(line) ||
        _rule.hasMatch(line) ||
        _comment.hasMatch(line)) {
      return true;
    }
    final item = _item.firstMatch(line);
    return item != null && _startsItem(item);
  }

  bool _validFence(RegExpMatch match) =>
      match.group(2)!.startsWith('~') || !match.group(3)!.contains('`');

  void _resetList() {
    _indents.clear();
    for (var i = 0; i < _counters.length; i++) {
      _counters[i] = null;
    }
  }

  void _flush() {
    final open = _open;
    if (open == null) return;
    _open = null;
    final text = open.text;
    if (text.isEmpty) return;
    _blocks.add(
      open.isItem
          ? MarkdownListItem(
              depth: open.depth,
              ordered: open.ordered,
              number: open.number,
              text: text,
            )
          : MarkdownParagraph(text),
    );
  }

  int _depthFor(int indent) {
    if (_indents.isEmpty) {
      _indents.add(indent);
      return 0;
    }
    while (_indents.length > 1 && indent <= _indents.last - 2) {
      _indents.removeLast();
    }
    if (indent >= _indents.last + 2 && _indents.length <= _maxListDepth) {
      _indents.add(indent);
    }
    return _indents.length - 1;
  }

  void _readItem(RegExpMatch match) {
    final indent = match.group(1)!.length;
    final marker = match.group(2)!;
    final first = marker.codeUnitAt(0);
    final ordered = first >= 0x30 && first <= 0x39;
    final depth = _depthFor(indent);
    for (var k = depth + 1; k < _counters.length; k++) {
      _counters[k] = null;
    }
    var number = 0;
    if (ordered) {
      final written = int.parse(marker.substring(0, marker.length - 1));
      final previous = _counters[depth];
      number = previous == null ? written : previous + 1;
      _counters[depth] = number;
    } else {
      _counters[depth] = null;
    }
    _open = _Open.item(depth: depth, ordered: ordered, number: number)
      ..add(match.group(4) ?? '');
    _i++;
  }

  void _readFence(RegExpMatch match) {
    final indent = match.group(1)!.length;
    final fence = match.group(2)!;
    final char = fence[0];
    final info = match.group(3)!.trim();
    final language = info.isEmpty ? '' : info.split(RegExp(r'\s+')).first;
    final content = <String>[];
    _i++;
    while (_i < _lines.length) {
      final line = _expandTabs(_lines[_i]);
      _i++;
      if (_closesFence(line, char, fence.length, indent + 3)) break;
      content.add(_dedent(line, indent));
    }
    while (content.isNotEmpty && _blank(content.last)) {
      content.removeLast();
    }
    _blocks.add(MarkdownCode(content.join('\n'), language: language));
  }

  bool _closesFence(String line, String char, int length, int maxIndent) {
    if (_indentOf(line) > maxIndent) return false;
    final trimmed = line.trim();
    if (trimmed.length < length) return false;
    for (var k = 0; k < trimmed.length; k++) {
      if (trimmed[k] != char) return false;
    }
    return true;
  }

  String _dedent(String line, int amount) {
    final strip = _indentOf(line) < amount ? _indentOf(line) : amount;
    return line.substring(strip);
  }

  void _readQuote() {
    final inner = <String>[];
    var lastText = false;
    while (_i < _lines.length) {
      final line = _expandTabs(_lines[_i]);
      if (_quote.hasMatch(line)) {
        var rest = line.substring(line.indexOf('>') + 1);
        if (rest.startsWith(' ')) rest = rest.substring(1);
        inner.add(rest);
        lastText = !_blank(rest);
      } else if (lastText && !_blank(line) && !_startsBlock(line)) {
        inner.add(line.trimLeft());
      } else {
        break;
      }
      _i++;
    }
    final blocks = _BlockParser(inner, _depth + 1).run();
    if (blocks.isNotEmpty) _blocks.add(MarkdownQuote(blocks));
  }

  void _readComment() {
    final first = _lines[_i];
    final start = first.indexOf('<!--');
    var end = _i;
    if (!first.substring(start + 4).contains('-->')) {
      if (_lastCommentClose > _i) {
        end = _lines.indexWhere((line) => line.contains('-->'), _i + 1);
      } else {
        while (end + 1 < _lines.length && !_blank(_lines[end + 1])) {
          end++;
        }
      }
    }
    final raw = [for (var k = _i; k <= end; k++) _lines[k].trimRight()]
        .join('\n');
    _blocks.add(MarkdownRawText(raw.trimLeft()));
    _i = end + 1;
  }

  bool _startsTable(String line) {
    if (!line.contains('|') || _i + 1 >= _lines.length) return false;
    final divider = _expandTabs(_lines[_i + 1]);
    return divider.contains('|') && _tableDivider.hasMatch(divider);
  }

  void _readTable() {
    var end = _i + 1;
    while (end + 1 < _lines.length &&
        _lines[end + 1].contains('|') &&
        !_blank(_lines[end + 1])) {
      end++;
    }
    final raw = [for (var k = _i; k <= end; k++) _lines[k].trim()].join('\n');
    _blocks.add(MarkdownRawText(raw));
    _i = end + 1;
  }
}
