import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/shared/widgets/hero_panel.dart';
import 'package:animal/shared/widgets/section_card.dart';
import 'package:animal/shared/widgets/stat_highlight.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _show(WidgetTester tester, Widget child, {double width = 320}) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

void main() {
  group('SectionCard', () {
    testWidgets('shows an optional title, caption and its content', (
      tester,
    ) async {
      await _show(
        tester,
        const SectionCard(
          title: 'Title',
          trailing: '3',
          child: Text('content'),
        ),
      );

      expect(find.text('Title'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('content'), findsOneWidget);
    });

    testWidgets('works without a title and can be tinted', (tester) async {
      await _show(
        tester,
        const SectionCard(color: Color(0xFF123456), child: Text('content')),
      );

      expect(find.text('content'), findsOneWidget);
      expect(
        tester.widget<Card>(find.byType(Card)).color,
        const Color(0xFF123456),
      );
    });

    testWidgets('pads its content by 18px unless told otherwise', (
      tester,
    ) async {
      await _show(tester, const SectionCard(child: Text('content')));

      expect(SectionCard.defaultPadding, const EdgeInsets.all(18));
      expect(
        find.descendant(
          of: find.byType(Card),
          matching: find.byWidgetPredicate(
            (w) => w is Padding && w.padding == SectionCard.defaultPadding,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('has no outer margin so pages control the spacing', (
      tester,
    ) async {
      await _show(tester, const SectionCard(child: Text('content')));

      expect(tester.widget<Card>(find.byType(Card)).margin, EdgeInsets.zero);
    });
  });

  group('HeroPanel', () {
    testWidgets('only lays out its child by default', (tester) async {
      await _show(tester, const HeroPanel(child: Text('inside')));

      expect(find.text('inside'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(HeroPanel),
          matching: find.byType(Container),
        ),
        findsNothing,
      );
    });

    testWidgets('raised is the card that floats over the cover', (
      tester,
    ) async {
      await _show(tester, const HeroPanel(raised: true, child: Text('inside')));

      final box = tester.widget<Container>(
        find.descendant(
          of: find.byType(HeroPanel),
          matching: find.byType(Container),
        ),
      );
      final scheme = Theme.of(tester.element(find.byType(HeroPanel)))
          .colorScheme;
      final decoration = box.decoration! as BoxDecoration;
      expect(find.text('inside'), findsOneWidget);
      expect(decoration.borderRadius, BorderRadius.circular(AppRadius.hero));
      expect(decoration.color, scheme.surfaceContainerLow);
      expect(decoration.gradient, isNull);
      expect(decoration.boxShadow, isNotEmpty);
      expect(
        box.padding,
        const EdgeInsets.all(AppSpacing.page),
        reason: 'the page gutter unless told otherwise',
      );
    });

    testWidgets('takes a padding either way', (tester) async {
      await _show(
        tester,
        const HeroPanel(padding: EdgeInsets.all(7), child: Text('inside')),
      );

      expect(
        tester
            .widget<Padding>(
              find
                  .descendant(
                    of: find.byType(HeroPanel),
                    matching: find.byType(Padding),
                  )
                  .first,
            )
            .padding,
        const EdgeInsets.all(7),
      );
    });
  });

  group('StatHighlight', () {
    testWidgets('shows the value, label and optional icon', (tester) async {
      await _show(
        tester,
        const StatHighlight(
          value: '9.31',
          label: 'Score',
          icon: Icons.star_rounded,
        ),
      );

      expect(find.text('9.31'), findsOneWidget);
      expect(find.text('Score'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    });

    testWidgets('is a card with a 36px icon tile, tinted for a star', (
      tester,
    ) async {
      await _show(
        tester,
        const StatHighlight(
          value: '9.31',
          label: 'Score',
          icon: Icons.star_rounded,
        ),
      );

      expect(find.byType(Card), findsOneWidget);
      expect(tester.widget<Card>(find.byType(Card)).margin, EdgeInsets.zero);
      final tile = find
          .ancestor(
            of: find.byIcon(Icons.star_rounded),
            matching: find.byType(Container),
          )
          .first;
      expect(tester.getSize(tile), const Size(36, 36));
      final status = StatusColors.of(tester.element(tile));
      expect(
        (tester.widget<Container>(tile).decoration! as BoxDecoration).color,
        status.upcomingContainer,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.star_rounded)).color,
        status.onUpcomingContainer,
      );
    });

    testWidgets('another icon takes the soft accent, or the pair it is given', (
      tester,
    ) async {
      await _show(
        tester,
        const StatHighlight(
          value: '#214',
          label: 'Rank',
          icon: Icons.trending_up_rounded,
        ),
      );
      final scheme = Theme.of(tester.element(find.byType(Card))).colorScheme;
      expect(
        tester.widget<Icon>(find.byIcon(Icons.trending_up_rounded)).color,
        scheme.onPrimaryContainer,
      );

      await _show(
        tester,
        const StatHighlight(
          value: '#480',
          label: 'Popularity',
          icon: Icons.favorite_rounded,
          iconBackground: Color(0xFF111111),
          iconForeground: Color(0xFFEEEEEE),
        ),
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.favorite_rounded)).color,
        const Color(0xFFEEEEEE),
      );
    });

    testWidgets('has no icon tile without an icon', (tester) async {
      await _show(tester, const StatHighlight(value: '#3', label: 'Rank'));

      expect(find.byType(Icon), findsNothing);
      expect(find.text('#3'), findsOneWidget);
    });

    testWidgets('shrinks a long value instead of overflowing', (tester) async {
      await _show(
        tester,
        const StatHighlight(
          value: '1,234,567,890',
          label: 'A rather long caption for a narrow column',
          icon: Icons.star_rounded,
        ),
        width: 60,
      );

      expect(tester.takeException(), isNull);
    });
  });
}
