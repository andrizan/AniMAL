import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:animal/core/utils/markdown_blocks.dart';
import 'package:animal/shared/widgets/linked_text.dart';
import 'package:material_ui/material_ui.dart';

const _markerWidth = 22.0;
const _dotSize = 6.0;

/// Release notes and other untrusted markdown: headings, paragraphs, lists,
/// quotes, code and rules, with the inline emphasis, code and links of
/// `LinkedText`. HTML and images are never drawn (an image shows its alt
/// text) and only `http(s)` links open, in the external browser.
class MarkdownBody extends StatefulWidget {
  const new(this.data, {super.key, this.style, this.selectable = true});

  final String data;

  /// The body text; defaults to the `bodyMedium` slot.
  final TextStyle? style;
  final bool selectable;

  @override
  State<MarkdownBody> createState() => _MarkdownBodyState();
}

class _MarkdownBodyState extends State<MarkdownBody> {
  late List<MarkdownBlock> _blocks = parseMarkdownBlocks(widget.data);

  @override
  void didUpdateWidget(MarkdownBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _blocks = parseMarkdownBlocks(widget.data);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final styles = _Styles.build(
      textTheme,
      widget.style ?? textTheme.bodyMedium!,
    );
    final body = _Blocks(blocks: _blocks, styles: styles);
    return widget.selectable ? SelectionArea(child: body) : body;
  }
}

typedef _Run = ({TextStyle style, TextStyle bold});

class _Styles {
  const new(this.body, this.headings);

  factory build(TextTheme textTheme, TextStyle body) {
    _Run heading(TextStyle slot, FontWeight weight) {
      final style = AppTextStyles.withWeight(slot, weight);
      return (
        style: style,
        bold: weight == FontWeight.w800
            ? style
            : AppTextStyles.withWeight(style, FontWeight.w800),
      );
    }

    return _Styles(
      (
        style: body,
        bold: AppTextStyles.withWeight(
          body,
          (body.fontWeight?.value ?? 400) >= 700
              ? FontWeight.w800
              : FontWeight.w700,
        ),
      ),
      [
        heading(textTheme.titleMedium!, FontWeight.w800),
        heading(textTheme.titleSmall!, FontWeight.w800),
        heading(textTheme.titleSmall!, FontWeight.w700),
        heading(textTheme.labelLarge!, FontWeight.w700),
      ],
    );
  }

  final _Run body;
  final List<_Run> headings;

  _Styles withColor(Color color) {
    _Run tint(_Run run) => (
      style: run.style.copyWith(color: color),
      bold: run.bold.copyWith(color: color),
    );
    return _Styles(tint(body), [for (final heading in headings) tint(heading)]);
  }
}

double _gap(MarkdownBlock? previous, MarkdownBlock block) {
  if (previous == null) return 0;
  if (block is MarkdownHeading) return AppSpacing.md;
  if (previous is MarkdownHeading) return AppSpacing.xs;
  if (previous is MarkdownListItem && block is MarkdownListItem) {
    return AppSpacing.xs;
  }
  return AppSpacing.sm;
}

class _Blocks extends StatelessWidget {
  const new({required this.blocks, required this.styles});

  final List<MarkdownBlock> blocks;
  final _Styles styles;

  @override
  Widget build(BuildContext context) {
    MarkdownBlock? previous;
    final children = <Widget>[];
    for (final block in blocks) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: _gap(previous, block)),
          child: _build(context, block),
        ),
      );
      previous = block;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _build(BuildContext context, MarkdownBlock block) {
    return switch (block) {
      MarkdownHeading() => Semantics(
        header: true,
        headingLevel: block.level,
        child: _text(block.text, styles.headings[block.level - 1]),
      ),
      MarkdownParagraph() => _text(block.text, styles.body),
      MarkdownListItem() => _item(context, block),
      MarkdownQuote() => _quote(context, block),
      MarkdownCode() => _code(context, block),
      MarkdownRule() => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Divider(height: 1),
      ),
      MarkdownRawText() => Text(block.text, style: styles.body.style),
    };
  }

  Widget _text(String text, _Run run) => LinkedText(
    text,
    markdown: true,
    selectable: false,
    aniListLinks: false,
    style: run.style,
    boldStyle: run.bold,
  );

  Widget _item(BuildContext context, MarkdownListItem item) {
    final scheme = Theme.of(context).colorScheme;
    final style = styles.body.style;
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) *
        (style.height ?? 1.4);
    final Widget marker = item.ordered
        ? ConstrainedBox(
            constraints: const BoxConstraints(minWidth: _markerWidth),
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm - 2),
              child: Text(
                '${item.number}.',
                textAlign: TextAlign.end,
                softWrap: false,
                style: style.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          )
        : SizedBox(
            width: _markerWidth,
            height: lineHeight,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 2),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: _dotSize),
                ),
              ),
            ),
          );
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: marker),
        Expanded(child: _text(item.text, styles.body)),
      ],
    );
    final label = item.ordered ? '${item.number}.' : '•';
    return Padding(
      padding: EdgeInsets.only(left: item.depth * _markerWidth),
      child: item.text.contains('://')
          ? Semantics(container: true, label: label, child: row)
          : MergeSemantics(
              child: Semantics(label: label, child: row),
            ),
    );
  }

  Widget _quote(BuildContext context, MarkdownQuote block) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: _Blocks(
          blocks: block.blocks,
          styles: styles.withColor(scheme.onSurfaceVariant),
        ),
      ),
    );
  }

  Widget _code(BuildContext context, MarkdownCode block) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Text(
            block.text,
            softWrap: false,
            style: monospaceOf(styles.body.style),
          ),
        ),
      ),
    );
  }
}
