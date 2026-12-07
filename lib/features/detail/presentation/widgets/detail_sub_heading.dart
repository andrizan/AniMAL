import 'package:animal/core/theme/app_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// The padding of the section cards of the detail page.
const detailCardPadding = 18.0;

const detailCardInsets = EdgeInsets.all(detailCardPadding);

/// A heading inside a section card, one step under the card title, with an
/// optional count at the end.
class DetailSubHeading extends StatelessWidget {
  const new(this.title, {super.key, this.count});

  final String title;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: AppTextStyles.withWeight(
                theme.textTheme.bodyLarge!,
                FontWeight.w700,
              ),
            ),
          ),
        ),
        if (count != null)
          Text(
            count!,
            style:
                AppTextStyles.withWeight(
                  theme.textTheme.labelMedium!,
                  FontWeight.w700,
                ).copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
      ],
    );
  }
}
