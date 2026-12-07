/// A run of text with the emphasis it was written with, tappable when `url`
/// is set. `code` marks an inline `code` run.
typedef MarkupSpan = ({
  String text,
  String? url,
  bool bold,
  bool italic,
  bool strike,
  bool code,
});

const _bold = 1;
const _italic = 2;
const _strike = 4;

const _maxLine = 10000;
const _maxLabel = 1000;
const _maxDestination = 2000;
const _maxNesting = 3;
const _trailingPunctuation = '.,;:!?\'"*_~';

final _scheme = RegExp('https?://', caseSensitive: false);
final _web = RegExp(r'^https?://\S', caseSensitive: false);

enum _Kind { text, code, link, delimiter }

class _Node {
  new(
    this.kind, {
    this.text = '',
    this.url,
    this.children = const [],
    this.char = '',
    this.count = 0,
    this.canOpen = false,
    this.canClose = false,
  }) : original = count;

  final _Kind kind;
  final String text;
  final String? url;
  final List<MarkupSpan> children;
  final String char;
  final int original;
  int count;
  bool canOpen;
  bool canClose;
  int flags = 0;
}

/// Reads the inline markdown of AniList descriptions and GitHub release
/// notes: `**bold**` or `__bold__`, `*italic*` or `_italic_`, `~~strike~~`,
/// `` `code` ``, `[label](url)` and `<url>` links, bare addresses and
/// backslash escapes. Only `http(s)` addresses become links and an image is
/// shown as its alt text. Markers that do not pair up stay as written, and
/// emphasis never runs across a line.
List<MarkupSpan> parseMarkup(String text) {
  final spans = <MarkupSpan>[];
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    if (i > 0) spans.add(_span('\n', 0));
    spans.addAll(_line(lines[i], 0));
  }
  return _merge(spans);
}

MarkupSpan _span(String text, int flags, {String? url, bool code = false}) => (
  text: text,
  url: url,
  bold: flags & _bold != 0,
  italic: flags & _italic != 0,
  strike: flags & _strike != 0,
  code: code,
);

List<MarkupSpan> _merge(List<MarkupSpan> spans) {
  final out = <MarkupSpan>[];
  for (final span in spans) {
    if (span.text.isEmpty) continue;
    if (out.isNotEmpty) {
      final last = out.last;
      if (last.url == span.url &&
          last.bold == span.bold &&
          last.italic == span.italic &&
          last.strike == span.strike &&
          last.code == span.code) {
        out[out.length - 1] = (
          text: last.text + span.text,
          url: last.url,
          bold: last.bold,
          italic: last.italic,
          strike: last.strike,
          code: last.code,
        );
        continue;
      }
    }
    out.add(span);
  }
  return out;
}

List<MarkupSpan> _line(String line, int nesting) {
  if (line.length > _maxLine) return [_span(line, 0)];
  final nodes = _scan(line, nesting);
  _pair(nodes);
  return _spans(nodes);
}

bool _space(int unit) =>
    unit == 0x20 ||
    unit == 0x09 ||
    unit == 0x0A ||
    unit == 0x0D ||
    unit == 0xA0 ||
    unit == 0x3000 ||
    (unit >= 0x2000 && unit <= 0x200A);

bool _asciiPunctuation(int unit) =>
    (unit >= 0x21 && unit <= 0x2F) ||
    (unit >= 0x3A && unit <= 0x40) ||
    (unit >= 0x5B && unit <= 0x60) ||
    (unit >= 0x7B && unit <= 0x7E);

bool _punctuation(int unit) =>
    _asciiPunctuation(unit) ||
    (unit >= 0x2010 && unit <= 0x2027) ||
    (unit >= 0x2030 && unit <= 0x205E) ||
    (unit >= 0x3001 && unit <= 0x3003) ||
    (unit >= 0x3008 && unit <= 0x3011) ||
    (unit >= 0xFF01 && unit <= 0xFF0F) ||
    (unit >= 0xFF1A && unit <= 0xFF20);

bool _alphanumeric(int unit) =>
    (unit >= 0x30 && unit <= 0x39) ||
    (unit >= 0x41 && unit <= 0x5A) ||
    (unit >= 0x61 && unit <= 0x7A);

List<_Node> _scan(String s, int nesting) {
  final nodes = <_Node>[];
  final buffer = StringBuffer();
  final noCloser = <int>{};

  void flush() {
    if (buffer.isEmpty) return;
    nodes.add(_Node(_Kind.text, text: buffer.toString()));
    buffer.clear();
  }

  var i = 0;
  while (i < s.length) {
    final unit = s.codeUnitAt(i);

    if (unit == 0x5C) {
      if (i + 1 < s.length && _asciiPunctuation(s.codeUnitAt(i + 1))) {
        buffer.write(s[i + 1]);
        i += 2;
      } else {
        buffer.write(r'\');
        i++;
      }
      continue;
    }

    if (unit == 0x60) {
      final code = _codeSpan(s, i, noCloser);
      if (code.content == null) {
        buffer.write(s.substring(i, code.end));
      } else {
        flush();
        nodes.add(_Node(_Kind.code, text: code.content!));
      }
      i = code.end;
      continue;
    }

    if (unit == 0x21 && i + 1 < s.length && s[i + 1] == '[') {
      final image = nesting < _maxNesting ? _image(s, i, nesting) : null;
      if (image != null) {
        flush();
        nodes.add(_Node(_Kind.text, text: image.alt));
        i = image.end;
        continue;
      }
    }

    if (unit == 0x5B && nesting == 0) {
      final link = _link(s, i, nesting);
      if (link != null) {
        flush();
        nodes.add(link.node);
        i = link.end;
        continue;
      }
    }

    if (unit == 0x3C && nesting == 0) {
      final close = s.indexOf('>', i + 1);
      if (close > i && close - i <= _maxDestination) {
        final inner = s.substring(i + 1, close);
        if (_web.hasMatch(inner) && !inner.contains(RegExp(r'[\s<]'))) {
          flush();
          nodes.add(_Node(_Kind.link, url: inner, children: [_span(inner, 0)]));
          i = close + 1;
          continue;
        }
      }
    }

    if ((unit == 0x68 || unit == 0x48) &&
        nesting == 0 &&
        (i == 0 || !_alphanumeric(s.codeUnitAt(i - 1)))) {
      final url = _bareUrl(s, i);
      if (url != null) {
        flush();
        nodes.add(_Node(_Kind.link, url: url, children: [_span(url, 0)]));
        i += url.length;
        continue;
      }
    }

    if (unit == 0x2A || unit == 0x5F || unit == 0x7E) {
      var end = i;
      while (end < s.length && s.codeUnitAt(end) == unit) {
        end++;
      }
      final delimiter = _delimiter(s, i, end);
      if (delimiter == null) {
        buffer.write(s.substring(i, end));
      } else {
        flush();
        nodes.add(delimiter);
      }
      i = end;
      continue;
    }

    buffer.write(s[i]);
    i++;
  }
  flush();
  return nodes;
}

_Node? _delimiter(String s, int start, int end) {
  final unit = s.codeUnitAt(start);
  final count = end - start;
  if (unit == 0x7E && count != 2) return null;
  final before = start == 0 ? 0x20 : s.codeUnitAt(start - 1);
  final after = end >= s.length ? 0x20 : s.codeUnitAt(end);
  final beforeSpace = _space(before);
  final afterSpace = _space(after);
  final beforePunct = _punctuation(before);
  final afterPunct = _punctuation(after);
  final left = !afterSpace && (!afterPunct || beforeSpace || beforePunct);
  final right = !beforeSpace && (!beforePunct || afterSpace || afterPunct);
  final underscore = unit == 0x5F;
  final canOpen = underscore ? left && (!right || beforePunct) : left;
  final canClose = underscore ? right && (!left || afterPunct) : right;
  if (!canOpen && !canClose) return null;
  return _Node(
    _Kind.delimiter,
    char: s[start],
    count: count,
    canOpen: canOpen,
    canClose: canClose,
  );
}

({String? content, int end}) _codeSpan(String s, int start, Set<int> noCloser) {
  var open = start;
  while (open < s.length && s.codeUnitAt(open) == 0x60) {
    open++;
  }
  final length = open - start;
  if (noCloser.contains(length)) return (content: null, end: open);
  var from = open;
  while (from < s.length) {
    final tick = s.indexOf('`', from);
    if (tick < 0) break;
    var end = tick;
    while (end < s.length && s.codeUnitAt(end) == 0x60) {
      end++;
    }
    if (end - tick == length) {
      var content = s.substring(open, tick);
      if (content.length > 2 &&
          content.startsWith(' ') &&
          content.endsWith(' ') &&
          content.trim().isNotEmpty) {
        content = content.substring(1, content.length - 1);
      }
      return (content: content, end: end);
    }
    from = end;
  }
  noCloser.add(length);
  return (content: null, end: open);
}

int _matchBracket(String s, int open) {
  final limit = open + _maxLabel < s.length ? open + _maxLabel : s.length;
  var depth = 0;
  for (var j = open; j < limit; j++) {
    final unit = s.codeUnitAt(j);
    if (unit == 0x5C) {
      j++;
    } else if (unit == 0x5B) {
      depth++;
    } else if (unit == 0x5D) {
      depth--;
      if (depth == 0) return j;
    }
  }
  return -1;
}

String _unescape(String text) {
  if (!text.contains(r'\')) return text;
  final out = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (text[i] == r'\' &&
        i + 1 < text.length &&
        _asciiPunctuation(text.codeUnitAt(i + 1))) {
      i++;
    }
    out.write(text[i]);
  }
  return out.toString();
}

({String url, int end})? _destination(String s, int start) {
  var j = start;
  while (j < s.length && (s[j] == ' ' || s[j] == '\t')) {
    j++;
  }
  String url;
  if (j < s.length && s[j] == '<') {
    final close = s.indexOf('>', j + 1);
    if (close < 0 || close - j > _maxDestination) return null;
    url = s.substring(j + 1, close);
    if (url.contains('<')) return null;
    j = close + 1;
  } else {
    var depth = 0;
    var k = j;
    while (k < s.length && k - j < _maxDestination) {
      final unit = s.codeUnitAt(k);
      if (unit <= 0x20) break;
      if (unit == 0x5C &&
          k + 1 < s.length &&
          _asciiPunctuation(s.codeUnitAt(k + 1))) {
        k += 2;
        continue;
      }
      if (unit == 0x28) {
        depth++;
      } else if (unit == 0x29) {
        if (depth == 0) break;
        depth--;
      }
      k++;
    }
    if (depth != 0) return null;
    url = _unescape(s.substring(j, k));
    j = k;
  }
  while (j < s.length && (s[j] == ' ' || s[j] == '\t')) {
    j++;
  }
  if (j < s.length && (s[j] == '"' || s[j] == "'" || s[j] == '(')) {
    final quote = s[j] == '(' ? ')' : s[j];
    var k = j + 1;
    while (k < s.length && s[k] != quote) {
      if (s[k] == r'\') k++;
      k++;
    }
    if (k >= s.length) return null;
    j = k + 1;
    while (j < s.length && (s[j] == ' ' || s[j] == '\t')) {
      j++;
    }
  }
  if (j >= s.length || s[j] != ')') return null;
  return (url: url, end: j + 1);
}

({_Node node, int end})? _link(String s, int open, int nesting) {
  final close = _matchBracket(s, open);
  if (close < 0 || close + 1 >= s.length || s[close + 1] != '(') return null;
  final destination = _destination(s, close + 2);
  if (destination == null) return null;
  final url = destination.url;
  final safe = _web.hasMatch(url);
  var children = _line(s.substring(open + 1, close), nesting + 1);
  if (children.isEmpty && safe) children = [_span(url, 0)];
  return (
    node: _Node(_Kind.link, url: safe ? url : null, children: children),
    end: destination.end,
  );
}

({String alt, int end})? _image(String s, int start, int nesting) {
  final close = _matchBracket(s, start + 1);
  if (close < 0 || close + 1 >= s.length || s[close + 1] != '(') return null;
  final destination = _destination(s, close + 2);
  if (destination == null) return null;
  final alt = _line(
    s.substring(start + 2, close),
    nesting + 1,
  ).map((span) => span.text).join();
  return (alt: alt.trim().isEmpty ? 'image' : alt, end: destination.end);
}

String? _bareUrl(String s, int start) {
  final scheme = _scheme.matchAsPrefix(s, start);
  if (scheme == null) return null;
  var end = scheme.end;
  while (end < s.length) {
    final unit = s.codeUnitAt(end);
    if (_space(unit) ||
        unit < 0x20 ||
        unit == 0x3C ||
        unit == 0x3E ||
        unit == 0x5B ||
        unit == 0x5D ||
        unit == 0x60) {
      break;
    }
    end++;
  }
  var trimmed = end;
  while (trimmed > scheme.end) {
    final last = s[trimmed - 1];
    if (_trailingPunctuation.contains(last)) {
      trimmed--;
    } else if (last == ')' &&
        _count(s, ')', start, trimmed) > _count(s, '(', start, trimmed)) {
      trimmed--;
    } else {
      break;
    }
  }
  return trimmed > scheme.end ? s.substring(start, trimmed) : null;
}

int _count(String s, String char, int start, int end) {
  var n = 0;
  for (var i = start; i < end; i++) {
    if (s[i] == char) n++;
  }
  return n;
}

void _pair(List<_Node> nodes) {
  final bottoms = <int, int>{};
  for (var ci = 0; ci < nodes.length; ci++) {
    final closer = nodes[ci];
    if (closer.kind != _Kind.delimiter || !closer.canClose) continue;
    final key =
        closer.char.codeUnitAt(0) * 8 +
        (closer.canOpen ? 4 : 0) +
        closer.original % 3;
    while (closer.count > 0) {
      var found = -1;
      for (var oi = ci - 1; oi > (bottoms[key] ?? -1); oi--) {
        final opener = nodes[oi];
        if (opener.kind != _Kind.delimiter ||
            !opener.canOpen ||
            opener.count == 0 ||
            opener.char != closer.char) {
          continue;
        }
        final sum = opener.original + closer.original;
        if ((opener.canClose || closer.canOpen) &&
            sum % 3 == 0 &&
            !(opener.original % 3 == 0 && closer.original % 3 == 0)) {
          continue;
        }
        found = oi;
        break;
      }
      if (found < 0) {
        bottoms[key] = ci - 1;
        break;
      }
      final opener = nodes[found];
      final strike = closer.char == '~';
      final both = opener.count >= 2 && closer.count >= 2;
      final use = strike || both ? 2 : 1;
      final flag = strike ? _strike : (both ? _bold : _italic);
      for (var k = found + 1; k < ci; k++) {
        nodes[k].flags |= flag;
        if (nodes[k].kind == _Kind.delimiter) {
          nodes[k]
            ..canOpen = false
            ..canClose = false;
        }
      }
      opener.count -= use;
      closer.count -= use;
    }
  }
}

List<MarkupSpan> _spans(List<_Node> nodes) {
  final out = <MarkupSpan>[];
  for (final node in nodes) {
    switch (node.kind) {
      case _Kind.text:
        out.add(_span(node.text, node.flags));
      case _Kind.code:
        out.add(_span(node.text, node.flags, code: true));
      case _Kind.delimiter:
        if (node.count > 0) {
          out.add(_span(node.char * node.count, node.flags));
        }
      case _Kind.link:
        for (final child in node.children) {
          out.add((
            text: child.text,
            url: node.url,
            bold: child.bold || node.flags & _bold != 0,
            italic: child.italic || node.flags & _italic != 0,
            strike: child.strike || node.flags & _strike != 0,
            code: child.code,
          ));
        }
    }
  }
  return out;
}
