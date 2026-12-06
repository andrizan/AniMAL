import 'dart:async';

import 'package:animal/core/router/deep_links.dart';
import 'package:animal/core/utils/link_utils.dart';
import 'package:animal/core/utils/markup_utils.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef _Piece = ({
  String text,
  TapGestureRecognizer? tap,
  bool bold,
  bool italic,
  bool strike,
});

/// Selectable body text whose web links open in the external browser. With
/// [markdown] the bold, italic and struck-through runs of the inline markdown
/// AniList uses are drawn as such.
class LinkedText extends StatefulWidget {
  const LinkedText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.markdown = false,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final bool markdown;

  @override
  State<LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<LinkedText> {
  var _pieces = <_Piece>[];

  @override
  void initState() {
    super.initState();
    _pieces = _split();
  }

  @override
  void didUpdateWidget(LinkedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.markdown != widget.markdown) {
      _disposeRecognizers();
      _pieces = _split();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  List<_Piece> _split() {
    final spans = widget.markdown
        ? parseMarkup(widget.text)
        : [
            for (final span in splitLinks(widget.text))
              (
                text: span.text,
                url: span.url,
                bold: false,
                italic: false,
                strike: false,
              ),
          ];
    return [
      for (final span in spans)
        (
          text: span.text,
          tap: span.url == null
              ? null
              : (TapGestureRecognizer()..onTap = () => _open(span.url!)),
          bold: span.bold,
          italic: span.italic,
          strike: span.strike,
        ),
    ];
  }

  void _disposeRecognizers() {
    for (final piece in _pieces) {
      piece.tap?.dispose();
    }
  }

  Future<void> _open(String url) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final uri = Uri.tryParse(url);
    final link = uri == null ? null : aniListLink(uri);
    if (link != null && await _openInApp(link)) return;
    if (!await openExternalUrl(url)) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Could not open the link')),
      );
    }
  }

  /// A link to an AniList character, staff member, studio or anime opens
  /// that page in the app. False when it cannot, and the browser takes it.
  Future<bool> _openInApp(({AniListLinkKind kind, int id}) link) async {
    final router = GoRouter.maybeOf(context);
    if (router == null) return false;
    if (link.kind != AniListLinkKind.anime) {
      final name = switch (link.kind) {
        AniListLinkKind.character => 'characterProfile',
        AniListLinkKind.staff => 'staffProfile',
        _ => 'studioProfile',
      };
      unawaited(router.pushNamed(name, pathParameters: {'id': '${link.id}'}));
      return true;
    }
    try {
      final malId = await ProviderScope.containerOf(
        context,
        listen: false,
      ).read(anilistApiProvider).getMalId(link.id);
      if (malId == null) return false;
      unawaited(
        router.pushNamed('animeDetail', pathParameters: {'id': '$malId'}),
      );
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    TextStyle? styleOf(_Piece piece) {
      final link = piece.tap != null;
      final decorations = [
        if (link) TextDecoration.underline,
        if (piece.strike) TextDecoration.lineThrough,
      ];
      if (!link && !piece.bold && !piece.italic && decorations.isEmpty) {
        return null;
      }
      return TextStyle(
        color: link ? scheme.primary : null,
        fontWeight: piece.bold ? FontWeight.w700 : null,
        fontStyle: piece.italic ? FontStyle.italic : null,
        decoration: decorations.isEmpty
            ? null
            : TextDecoration.combine(decorations),
        decorationColor: link ? scheme.primary : null,
      );
    }

    return SelectionArea(
      child: Text.rich(
        TextSpan(
          children: [
            for (final piece in _pieces)
              TextSpan(
                text: piece.text,
                recognizer: piece.tap,
                style: styleOf(piece),
              ),
          ],
        ),
        style: widget.style,
        maxLines: widget.maxLines,
      ),
    );
  }
}
