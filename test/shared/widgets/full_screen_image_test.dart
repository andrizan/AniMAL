import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/full_screen_image.dart';
import 'package:animal/shared/widgets/scrim_icon_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pictures.dart';
import '../../support/theme_fonts.dart';

const _url = 'https://img.test/cover.jpg';

/// The loading spinner never stops, so `pumpAndSettle` would time out.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Finder _viewerText() => find.descendant(
  of: find.byType(FullScreenImageViewer),
  matching: find.byType(Text),
);

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);
  tearDown(() => AppCachedImage.debugImageProvider = null);

  Future<void> open(
    WidgetTester tester, {
    String? heroTag,
    String? caption,
    EdgeInsets padding = EdgeInsets.zero,
    Set<String>? failing,
  }) async {
    if (failing != null) {
      AppCachedImage.debugImageProvider = picturesFor(failing);
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: buildDarkTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(padding: padding),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => FullScreenImageViewer.show(
                  context,
                  imageUrl: _url,
                  heroTag: heroTag,
                  caption: caption,
                ),
                child: const Text('PAGE'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('PAGE'));
    await _settle(tester);
  }

  AppCachedImage image(WidgetTester tester) =>
      tester.widget<AppCachedImage>(find.byType(AppCachedImage));

  group('opening', () {
    testWidgets('shows the picture over the page it was opened from', (
      tester,
    ) async {
      await open(tester);

      expect(find.byType(FullScreenImageViewer), findsOneWidget);
      expect(image(tester).imageUrl, _url);
      expect(find.text('PAGE'), findsOneWidget, reason: 'route is see-through');
    });

    for (final tag in <String?>[null, 'cover-1']) {
      testWidgets('fits the whole picture instead of cropping it '
          '(${tag == null ? 'no hero' : 'with hero'})', (tester) async {
        await open(tester, heroTag: tag);

        expect(image(tester).fit, BoxFit.contain);
        expect(image(tester).errorBuilder, isNotNull);
        expect(image(tester).loadingWidget, isNotNull);
      });
    }

    testWidgets('is a see-through, dismissible route on the app barrier', (
      tester,
    ) async {
      await open(tester);

      final route =
          ModalRoute.of(tester.element(find.byType(FullScreenImageViewer)))!
              as PageRoute<void>;

      expect(route.opaque, isFalse);
      expect(route.barrierDismissible, isTrue);
      expect(route.barrierColor, AppColors.barrier);
    });

    testWidgets('fades in rather than sliding', (tester) async {
      await open(tester);

      expect(
        find.ancestor(
          of: find.byType(FullScreenImageViewer),
          matching: find.byType(FadeTransition),
        ),
        findsWidgets,
      );
    });

    testWidgets('shares a hero with the thumbnail when given a tag', (
      tester,
    ) async {
      await open(tester, heroTag: 'cover-1');

      final hero = tester.widget<Hero>(find.byType(Hero));

      expect(hero.tag, 'cover-1');
      expect(
        find.descendant(
          of: find.byType(Hero),
          matching: find.byType(AppCachedImage),
        ),
        findsOneWidget,
      );
    });

    testWidgets('has no hero without a tag', (tester) async {
      await open(tester);

      expect(find.byType(Hero), findsNothing);
      expect(find.byType(AppCachedImage), findsOneWidget);
    });
  });

  group('zoom', () {
    testWidgets('allows pinching from half size up to four times', (
      tester,
    ) async {
      await open(tester);

      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );

      expect(viewer.minScale, 0.5);
      expect(viewer.maxScale, 4);
    });

    testWidgets('the picture is inside the zoomable area', (tester) async {
      await open(tester);

      expect(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(AppCachedImage),
        ),
        findsOneWidget,
      );
    });
  });

  group('close button', () {
    testWidgets('is a labelled 48px button', (tester) async {
      await open(tester);

      final button = find.byType(ScrimIconButton);

      expect(button, findsOneWidget);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
    });

    testWidgets('closes the viewer and shows the page again', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Close'));
      await _settle(tester);

      expect(find.byType(FullScreenImageViewer), findsNothing);
      expect(find.text('PAGE'), findsOneWidget);
    });

    testWidgets('sits at the top left below the status bar', (tester) async {
      await open(tester, padding: const EdgeInsets.only(top: 40));

      final topLeft = tester.getTopLeft(find.byType(ScrimIconButton));

      expect(topLeft.dy, 40 + 8);
      expect(topLeft.dx, 16);
    });

    testWidgets('also closes with the system back button', (tester) async {
      await open(tester);

      await tester.binding.handlePopRoute();
      await _settle(tester);

      expect(find.byType(FullScreenImageViewer), findsNothing);
    });
  });

  group('caption and hint', () {
    testWidgets('has no caption unless one is given', (tester) async {
      await open(tester);

      expect(_viewerText(), findsOneWidget, reason: 'the hint only');
    });

    testWidgets('writes the caption centred in white, 64px above the edge', (
      tester,
    ) async {
      await open(
        tester,
        caption: 'Moonlit Courier',
        padding: const EdgeInsets.only(bottom: 34),
      );

      final caption = find.text('Moonlit Courier');
      final style = tester.widget<Text>(caption).style!;
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

      expect(style.fontSize, 17);
      expect(style.height, closeTo(22 / 17, 0.001));
      expect(style.fontWeight, FontWeight.w700);
      expect(style.color, AppColors.iconLight);
      expect(tester.widget<Text>(caption).textAlign, TextAlign.center);
      expect(tester.getCenter(caption).dx, screen.width / 2);
      expect(tester.getBottomLeft(caption).dy, screen.height - 34 - 64);
    });

    testWidgets('keeps a long caption to two lines', (tester) async {
      await open(tester, caption: 'A very long title ' * 30);

      final text = tester.widget<Text>(find.textContaining('A very long'));

      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('leaves an empty caption out', (tester) async {
      await open(tester, caption: '');

      expect(_viewerText(), findsOneWidget);
    });

    testWidgets('says how to zoom and close, 28px above the edge', (
      tester,
    ) async {
      await open(tester, padding: const EdgeInsets.only(bottom: 34));

      final hint = find.text('Pinch to zoom, tap outside to close');
      final style = tester.widget<Text>(hint).style!;
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

      expect(style.fontSize, 13);
      expect(style.fontWeight, FontWeight.w600);
      expect(style.color, AppColors.iconMuted);
      expect(tester.getBottomLeft(hint).dy, screen.height - 34 - 28);
      expect(tester.getCenter(hint).dx, screen.width / 2);
    });

    testWidgets('puts the caption between the picture and the hint', (
      tester,
    ) async {
      await open(tester, caption: 'Moonlit Courier');

      final zoomArea = tester.getRect(find.byType(InteractiveViewer));

      expect(
        tester.getTopLeft(find.text('Moonlit Courier')).dy,
        greaterThanOrEqualTo(zoomArea.bottom),
      );
      expect(
        tester.getTopLeft(find.text('Pinch to zoom, tap outside to close')).dy,
        greaterThan(tester.getBottomLeft(find.text('Moonlit Courier')).dy),
      );
    });

    testWidgets('keeps the picture below the top row', (tester) async {
      await open(tester, padding: const EdgeInsets.only(top: 40));

      expect(
        tester.getTopLeft(find.byType(InteractiveViewer)).dy,
        greaterThanOrEqualTo(40 + 8 + 48),
      );
    });
  });

  group('tapping', () {
    testWidgets('beside the picture closes the viewer', (tester) async {
      await open(tester, failing: const {});
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      await tester.tapAt(const Offset(60, 300));
      await _settle(tester);

      expect(find.byType(FullScreenImageViewer), findsNothing);
    });

    testWidgets('on the picture does not', (tester) async {
      await open(tester, failing: const {});
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      await tester.tap(find.byType(RawImage));
      await _settle(tester);

      expect(find.byType(FullScreenImageViewer), findsOneWidget);
    });

    testWidgets('on the empty space under the hint closes the viewer', (
      tester,
    ) async {
      await open(tester, caption: 'Moonlit Courier');
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

      await tester.tapAt(Offset(12, screen.height - 6));
      await _settle(tester);

      expect(find.byType(FullScreenImageViewer), findsNothing);
    });
  });

  group('loading', () {
    testWidgets('shows a 44px ring named Loading picture', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);

      final ring = find.byType(CircularProgressIndicator);
      final scheme = Theme.of(tester.element(ring)).colorScheme;
      final indicator = tester.widget<CircularProgressIndicator>(ring);

      expect(tester.getSize(ring), const Size.square(44));
      expect(indicator.color, AppColors.primaryOnBarrier(scheme));
      expect(indicator.backgroundColor, AppColors.scrimTrack);
      expect(find.bySemanticsLabel('Loading picture'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a tap on the ring does not close the viewer', (tester) async {
      await open(tester);

      await tester.tap(find.byType(CircularProgressIndicator));
      await _settle(tester);

      expect(find.byType(FullScreenImageViewer), findsOneWidget);
    });
  });

  group('a picture that fails', () {
    testWidgets('says so, with a Retry button and Close still there', (
      tester,
    ) async {
      await open(tester, failing: {_url}, heroTag: 'cover-1');

      expect(find.text("Couldn't load this picture"), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(FilledButton, 'Retry')).height,
        48,
      );
    });

    testWidgets('cannot be zoomed or panned', (tester) async {
      await open(tester, failing: {_url});

      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );

      expect(viewer.scaleEnabled, isFalse);
      expect(viewer.panEnabled, isFalse);
    });

    testWidgets('a tap on the message does not close the viewer', (
      tester,
    ) async {
      await open(tester, failing: {_url});

      await tester.tap(find.text("Couldn't load this picture"));
      await _settle(tester);

      expect(find.byType(FullScreenImageViewer), findsOneWidget);
    });

    testWidgets('Retry loads the picture again', (tester) async {
      final failing = {_url};
      await open(tester, failing: failing);

      failing.clear();
      await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await _settle(tester);

      expect(find.text("Couldn't load this picture"), findsNothing);
      expect(find.byType(RawImage), findsOneWidget);
      expect(
        tester
            .widget<InteractiveViewer>(find.byType(InteractiveViewer))
            .scaleEnabled,
        isTrue,
      );
    });

    testWidgets('Retry that fails again shows the message again', (
      tester,
    ) async {
      await open(tester, failing: {_url});

      await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
      await _settle(tester);
      await tester.pump();

      expect(find.text("Couldn't load this picture"), findsOneWidget);
    });
  });
}
