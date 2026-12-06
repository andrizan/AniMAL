import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/shared/widgets/empty_view.dart';
import 'package:animal/shared/widgets/error_view.dart';
import 'package:animal/shared/widgets/section_header.dart';
import 'package:animal/shared/widgets/state_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _show(WidgetTester tester, Widget child) =>
    tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

void main() {
  group('ErrorView', () {
    testWidgets('shows the message on a dropped-tint icon tile', (
      tester,
    ) async {
      await _show(tester, const ErrorView(message: 'Failed to load things'));

      expect(find.text('Failed to load things'), findsOneWidget);
      final status = StatusColors.of(tester.element(find.byType(ErrorView)));
      final icon = tester.widget<Icon>(find.byType(Icon));
      expect(icon.size, 34);
      expect(icon.color, status.onDroppedContainer);
      final tile = tester.widget<Container>(
        find.ancestor(of: find.byType(Icon), matching: find.byType(Container)),
      );
      expect(tester.getSize(find.byType(StateTile)), const Size(76, 76));
      expect(
        (tile.decoration! as BoxDecoration).color,
        status.droppedContainer,
      );
    });

    testWidgets('takes its own icon and a hint', (tester) async {
      await _show(
        tester,
        const ErrorView(
          message: 'Failed to load things',
          hint: 'Check your connection.',
          icon: Icons.wifi_off_rounded,
        ),
      );

      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
      expect(find.text('Check your connection.'), findsOneWidget);
    });

    testWidgets('offers Retry only when it can retry', (tester) async {
      await _show(tester, const ErrorView(message: 'x'));
      expect(find.text('Retry'), findsNothing);

      var retried = 0;
      await _show(tester, ErrorView(message: 'x', onRetry: () => retried++));
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      expect(retried, 1);
    });

    testWidgets('a long message wraps instead of overflowing', (tester) async {
      await _show(tester, ErrorView(message: 'word ' * 60, onRetry: () {}));

      expect(tester.takeException(), isNull);
    });
  });

  group('EmptyView', () {
    testWidgets('shows the icon and message', (tester) async {
      await _show(
        tester,
        const EmptyView(icon: Icons.inbox_outlined, message: 'Nothing here'),
      );

      expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
      final scheme = Theme.of(tester.element(find.byType(EmptyView)))
          .colorScheme;
      expect(tester.widget<Icon>(find.byType(Icon)).size, 34);
      expect(
        tester.widget<Icon>(find.byType(Icon)).color,
        scheme.onPrimaryContainer,
      );
      expect(
        (tester
                    .widget<Container>(
                      find.ancestor(
                        of: find.byType(Icon),
                        matching: find.byType(Container),
                      ),
                    )
                    .decoration!
                as BoxDecoration)
            .color,
        scheme.primaryContainer,
      );
      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('shows the hint when given', (tester) async {
      await _show(
        tester,
        const EmptyView(
          icon: Icons.search_off,
          message: 'Not found',
          hint: 'Try another word',
        ),
      );

      expect(find.text('Try another word'), findsOneWidget);
    });

    testWidgets('Retry calls back', (tester) async {
      var retried = 0;
      await _show(
        tester,
        EmptyView(
          icon: Icons.tv_off,
          message: 'No schedule',
          onRetry: () => retried++,
        ),
      );

      await tester.tap(find.text('Retry'));

      expect(retried, 1);
    });

    testWidgets('the action takes its own label and icon', (tester) async {
      var cleared = 0;
      await _show(
        tester,
        EmptyView(
          icon: Icons.search_off,
          message: 'No results',
          onRetry: () => cleared++,
          actionLabel: 'Clear filters',
          actionIcon: Icons.filter_alt_off_rounded,
        ),
      );

      expect(find.text('Retry'), findsNothing);
      expect(find.byIcon(Icons.refresh), findsNothing);
      expect(find.byIcon(Icons.filter_alt_off_rounded), findsOneWidget);

      await tester.tap(find.text('Clear filters'));

      expect(cleared, 1);
    });
  });

  group('StateTile', () {
    testWidgets('scales its corners and icon with its size', (tester) async {
      await _show(
        tester,
        const Center(child: StateTile(icon: Icons.check, size: 100)),
      );

      expect(tester.getSize(find.byType(StateTile)), const Size(100, 100));
      expect(tester.widget<Icon>(find.byType(Icon)).size, 45);
      final box = tester.widget<Container>(
        find.ancestor(of: find.byType(Icon), matching: find.byType(Container)),
      );
      expect(
        (box.decoration! as BoxDecoration).borderRadius,
        BorderRadius.circular(34),
      );
    });

    testWidgets('takes a status pair', (tester) async {
      await _show(
        tester,
        const Center(
          child: StateTile(
            icon: Icons.check,
            background: Color(0xFF123456),
            foreground: Color(0xFFABCDEF),
          ),
        ),
      );

      expect(
        tester.widget<Icon>(find.byType(Icon)).color,
        const Color(0xFFABCDEF),
      );
    });
  });

  group('SectionHeader', () {
    testWidgets('shows the title and an optional trailing caption', (
      tester,
    ) async {
      await _show(tester, const SectionHeader('Genres', trailing: '3 genres'));

      expect(find.text('Genres'), findsOneWidget);
      expect(find.text('3 genres'), findsOneWidget);
    });

    testWidgets('leaves the bottom gap to the caller', (tester) async {
      await _show(tester, const SectionHeader('Genres'));
      final tight = tester.getSize(find.byType(SectionHeader)).height;

      await _show(tester, const SectionHeader('Genres', bottomPadding: 24));
      final roomy = tester.getSize(find.byType(SectionHeader)).height;

      expect(roomy - tight, 16);
    });
  });
}
