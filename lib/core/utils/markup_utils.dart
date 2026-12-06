import 'package:animal/core/utils/link_utils.dart';

/// A run of text with the emphasis it was written with, tappable when `url`
/// is set.
typedef MarkupSpan = ({
  String text,
  String? url,
  bool bold,
  bool italic,
  bool strike,
});

typedef _Style = ({bool bold, bool italic, bool strike});

const ({bool bold, bool italic, bool strike}) _plain = (
  bold: false,
  italic: false,
  strike: false,
);

final _emphasis = RegExp(
  r'\*\*(?=\S)(.+?)(?<=\S)\*\*'
  r'|(?<![\w_])__(?=\S)(.+?)(?<=\S)__(?![\w_])'
  r'|~~(?=\S)(.+?)(?<=\S)~~'
  r'|(?<![\w*])\*(?=[^\s*])(.+?)(?<=[^\s*])\*(?![\w*])'
  r'|(?<![\w_])_(?=[^\s_])(.+?)(?<=[^\s_])_(?![\w_])',
);

final _placeholder = RegExp(r'(\d+)');

/// Reads the inline markdown AniList descriptions use: `**bold**` or
/// `__bold__`, `*italic*` or `_italic_`, `~~strike~~`, and `[label](url)`
/// links. Markers that do not pair up stay as written.
List<MarkupSpan> parseMarkup(String text) {
  final links = <LinkSpan>[];
  final masked = StringBuffer();
  for (final span in splitLinks(text)) {
    if (span.url == null) {
      masked.write(span.text);
    } else {
      masked.write('${links.length}');
      links.add(span);
    }
  }

  final spans = <MarkupSpan>[];

  void emit(String text, _Style style) {
    var cursor = 0;
    for (final match in _placeholder.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(_span(text.substring(cursor, match.start), null, style));
      }
      final link = links[int.parse(match.group(1)!)];
      spans.add(_span(link.text, link.url, style));
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(_span(text.substring(cursor), null, style));
    }
  }

  void walk(String text, _Style style) {
    var cursor = 0;
    for (final match in _emphasis.allMatches(text)) {
      if (match.start > cursor) {
        emit(text.substring(cursor, match.start), style);
      }
      final group = [1, 2, 3, 4, 5].firstWhere((g) => match.group(g) != null);
      walk(match.group(group)!, switch (group) {
        1 || 2 => (bold: true, italic: style.italic, strike: style.strike),
        3 => (bold: style.bold, italic: style.italic, strike: true),
        _ => (bold: style.bold, italic: true, strike: style.strike),
      });
      cursor = match.end;
    }
    if (cursor < text.length) emit(text.substring(cursor), style);
  }

  walk(masked.toString(), _plain);
  return spans;
}

MarkupSpan _span(String text, String? url, _Style style) => (
  text: text,
  url: url,
  bold: style.bold,
  italic: style.italic,
  strike: style.strike,
);
