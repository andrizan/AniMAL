import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/shared/widgets/app_snack_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

const _long =
    'Too late to schedule: Episode 7 airs in under 15 minutes or has aired';

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  Future<void> pumpHost(
    WidgetTester tester, {
    required void Function(BuildContext context) show,
    ThemeData? theme,
    ThemeMode mode = ThemeMode.light,
  }) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: mode,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => show(context),
              child: const Text('show'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('show'));
    await tester.pumpAndSettle();
  }

  Finder card(ColorScheme scheme) => find.byWidgetPredicate(
    (widget) => widget is Material && widget.color == scheme.inverseSurface,
  );

  TextStyle styleOf(WidgetTester tester, Finder finder) =>
      DefaultTextStyle.of(tester.element(finder)).style;

  group('kinds', () {
    test('success, info, copy and download each have their own icon', () {
      expect(AppSnackKind.success.icon, Icons.check_rounded);
      expect(AppSnackKind.info.icon, Icons.info_outline_rounded);
      expect(AppSnackKind.copy.icon, Icons.copy_rounded);
      expect(AppSnackKind.download.icon, Icons.download_rounded);
      expect({for (final kind in AppSnackKind.values) kind.icon}, hasLength(4));
    });

    for (final kind in AppSnackKind.values) {
      testWidgets('${kind.name} shows its icon beside the plain message', (
        tester,
      ) async {
        await pumpHost(
          tester,
          show: (context) => showAppSnackBar(context, 'Saved', kind: kind),
        );

        expect(find.text('Saved'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.byIcon(kind.icon),
          ),
          findsOneWidget,
        );
        for (final other in AppSnackKind.values.where((k) => k != kind)) {
          expect(find.byIcon(other.icon), findsNothing);
        }
        final text = tester.widget<Text>(find.text('Saved'));
        expect(text.data, 'Saved');
      });
    }

    testWidgets('a snack bar is info unless the caller says otherwise', (
      tester,
    ) async {
      await pumpHost(tester, show: (context) => showAppSnackBar(context, 'No'));

      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    });
  });

  for (final mode in ThemeMode.values.where((m) => m != ThemeMode.system)) {
    final scheme = mode == ThemeMode.dark
        ? buildDarkTheme().colorScheme
        : buildLightTheme().colorScheme;

    group('look in ${mode.name} mode', () {
      testWidgets('is a floating card in the inverted page colours', (
        tester,
      ) async {
        await pumpHost(
          tester,
          mode: mode,
          show: (context) => showAppSnackBar(context, 'Saved'),
        );

        final material = tester.widget<Material>(card(scheme));
        expect(material.color, scheme.inverseSurface);
        expect(
          (material.shape! as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(AppRadius.button),
        );
        expect(material.elevation, greaterThan(0));

        final rect = tester.getRect(card(scheme));
        expect(rect.left, AppSpacing.lg);
        expect(rect.right, 360 - AppSpacing.lg);
        expect(
          rect.bottom,
          lessThanOrEqualTo(800 - AppSpacing.lg),
          reason: 'floats above the bottom edge',
        );
      });

      testWidgets('the message and the icon take the page colour', (
        tester,
      ) async {
        await pumpHost(
          tester,
          mode: mode,
          show: (context) =>
              showAppSnackBar(context, 'Saved', kind: AppSnackKind.success),
        );

        final style = styleOf(tester, find.text('Saved'));
        expect(style.color, scheme.onInverseSurface);
        expect(style.fontSize, 15);
        expect(style.fontWeight, FontWeight.w600);
        final icon = tester.widget<Icon>(find.byIcon(Icons.check_rounded));
        expect(icon.color, scheme.onInverseSurface);
        expect(icon.size, 22);
      });

      testWidgets('pads 12 high and 18 wide with a 12 gap after the icon', (
        tester,
      ) async {
        await pumpHost(
          tester,
          mode: mode,
          show: (context) => showAppSnackBar(context, 'Saved'),
        );

        final rect = tester.getRect(card(scheme));
        final icon = tester.getRect(find.byIcon(Icons.info_outline_rounded));
        final text = tester.getRect(find.text('Saved'));
        expect(icon.left - rect.left, 18);
        expect(text.left - icon.right, AppSpacing.md);
        expect(text.top - rect.top, AppSpacing.md);
        expect(rect.bottom - text.bottom, AppSpacing.md);
        expect(icon.center.dy, closeTo(text.center.dy, 0.5));
      });

      testWidgets('the action sits on the right in 15px w800 and the accent '
          'container', (tester) async {
        await pumpHost(
          tester,
          mode: mode,
          show: (context) => showAppSnackBar(
            context,
            'Removed from list',
            action: AppSnackBarAction(label: 'Undo', onPressed: () {}),
          ),
        );

        final style = styleOf(tester, find.text('Undo'));
        expect(style.color, scheme.inversePrimary);
        expect(style.fontSize, 15);
        expect(style.fontWeight, FontWeight.w800);
        final rect = tester.getRect(card(scheme));
        final action = tester.getRect(find.text('Undo'));
        expect(rect.right - action.right, 18);
        expect(
          action.left,
          greaterThan(tester.getRect(find.text('Removed from list')).left),
        );
        expect(
          tester.getSize(find.widgetWithText(TextButton, 'Undo')).height,
          greaterThanOrEqualTo(48),
        );
      });

      testWidgets('the close icon takes the page colour', (tester) async {
        await pumpHost(
          tester,
          mode: mode,
          show: (context) =>
              showAppSnackBar(context, 'Saved', showCloseIcon: true),
        );

        final icon = tester.widget<IconButton>(find.byType(IconButton));
        expect(icon.color, scheme.onInverseSurface);
      });
    });
  }

  testWidgets('a long message wraps inside the card and keeps its icon', (
    tester,
  ) async {
    await pumpHost(tester, show: (context) => showAppSnackBar(context, _long));

    expect(tester.takeException(), isNull);
    final scheme = buildLightTheme().colorScheme;
    final rect = tester.getRect(card(scheme));
    final text = tester.getRect(find.text(_long));
    expect(text.height, greaterThanOrEqualTo(2 * 23));
    expect(rect.height, text.height + 2 * AppSpacing.md);
    expect(text.right, lessThanOrEqualTo(rect.right - 18));
    expect(
      tester.getRect(find.byIcon(Icons.info_outline_rounded)).center.dy,
      closeTo(rect.center.dy, 0.5),
    );
  });

  testWidgets('an update with an action and a close icon stays on one row', (
    tester,
  ) async {
    await pumpHost(
      tester,
      show: (context) => showAppSnackBar(
        context,
        'AniMAL v2.19.0 is available',
        kind: AppSnackKind.download,
        showCloseIcon: true,
        action: AppSnackBarAction(label: 'Download', onPressed: () {}),
      ),
    );

    expect(tester.takeException(), isNull);
    final action = tester.getRect(find.text('Download'));
    final close = tester.getRect(find.byIcon(Icons.close));
    final text = tester.getRect(find.text('AniMAL v2.19.0 is available'));
    expect(action.center.dy, closeTo(close.center.dy, 0.5));
    expect(action.center.dy, closeTo(text.center.dy, 0.5));
    expect(action.right, lessThan(close.left));
  });

  group('behaviour', () {
    testWidgets('the action runs once and hides the snack bar', (tester) async {
      var pressed = 0;
      await pumpHost(
        tester,
        show: (context) => showAppSnackBar(
          context,
          'Removed',
          action: AppSnackBarAction(label: 'Undo', onPressed: () => pressed++),
        ),
      );

      await tester.tap(find.text('Undo'));
      await tester.tap(find.text('Undo'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(pressed, 1);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('the action is still a SnackBarAction', (tester) async {
      await pumpHost(
        tester,
        show: (context) => showAppSnackBar(
          context,
          'Removed',
          action: AppSnackBarAction(label: 'Undo', onPressed: () {}),
        ),
      );

      expect(
        find.byWidgetPredicate((widget) => widget is SnackBarAction),
        findsOneWidget,
      );
    });

    testWidgets('lasts four seconds unless it is told otherwise', (
      tester,
    ) async {
      await pumpHost(tester, show: (context) => showAppSnackBar(context, 'A'));

      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).duration,
        const Duration(seconds: 4),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('A'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('A'), findsNothing);
    });

    testWidgets('keeps the duration it is given, with an action too', (
      tester,
    ) async {
      await pumpHost(
        tester,
        show: (context) => showAppSnackBar(
          context,
          'B',
          duration: const Duration(seconds: 2),
          action: AppSnackBarAction(label: 'Undo', onPressed: () {}),
        ),
      );

      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.duration, const Duration(seconds: 2));
      expect(bar.persist, isFalse);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('B'), findsNothing);
    });

    testWidgets('the close icon dismisses it', (tester) async {
      await pumpHost(
        tester,
        show: (context) => showAppSnackBar(context, 'C', showCloseIcon: true),
      );

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('showAppSnackBarOn shows it on a messenger held earlier', (
      tester,
    ) async {
      await pumpHost(
        tester,
        show: (context) => showAppSnackBarOn(
          ScaffoldMessenger.of(context),
          'Link copied',
          kind: AppSnackKind.copy,
        ),
      );

      expect(find.text('Link copied'), findsOneWidget);
      expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
    });

    testWidgets('a new message waits for the one on screen', (tester) async {
      await pumpHost(
        tester,
        show: (context) {
          showAppSnackBar(context, 'first');
          showAppSnackBar(context, 'second');
        },
      );

      expect(find.text('first'), findsOneWidget);
      expect(find.text('second'), findsNothing);
    });
  });

  group('semantics', () {
    testWidgets('read the message once, as a live region, with no icon label', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpHost(
        tester,
        show: (context) =>
            showAppSnackBar(context, 'Link copied', kind: AppSnackKind.copy),
      );

      final node = tester.getSemantics(find.text('Link copied'));
      expect(node.label, 'Link copied');
      expect(node.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('the action is a button with its label', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpHost(
        tester,
        show: (context) => showAppSnackBar(
          context,
          'Removed',
          action: AppSnackBarAction(label: 'Undo', onPressed: () {}),
        ),
      );

      expect(
        tester.getSemantics(find.widgetWithText(TextButton, 'Undo')),
        matchesSemantics(
          label: 'Undo',
          isButton: true,
          isEnabled: true,
          isFocusable: true,
          hasEnabledState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      handle.dispose();
    });
  });
}
