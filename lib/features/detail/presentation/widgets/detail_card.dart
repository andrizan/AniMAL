import 'package:animal/features/detail/presentation/widgets/detail_sub_heading.dart';
import 'package:animal/shared/widgets/section_card.dart';
import 'package:animal/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

/// A [SectionCard] of the detail page. [headerGap] is the space between the
/// title and the content: lists whose rows already carry their own padding
/// sit closer under the title than the other cards do.
class DetailCard extends StatelessWidget {
  const new({
    required this.title,
    required this.child,
    super.key,
    this.trailing,
    this.padding = detailCardInsets,
    this.headerGap = 14,
  });

  final String title;
  final String? trailing;
  final EdgeInsetsGeometry padding;
  final double headerGap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title, trailing: trailing, bottomPadding: headerGap),
          child,
        ],
      ),
    );
  }
}

/// Draws [child] at its own size and answers taps in a box at least
/// [kMinInteractiveDimension] high around it, so a 40px pill keeps its look
/// and still has a 48px hit area. A tap on the child itself goes to the
/// child's own ink well, which keeps the ripple.
class TapTarget extends StatelessWidget {
  const new({required this.onTap, required this.child, super.key});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Align(widthFactor: 1, child: child),
      ),
    );
  }
}
