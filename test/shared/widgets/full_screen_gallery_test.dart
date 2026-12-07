import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/shared/widgets/app_cached_image.dart';
import 'package:animal/shared/widgets/full_screen_gallery.dart';
import 'package:animal/shared/widgets/scrim_icon_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pictures.dart';
import '../../support/theme_fonts.dart';

const _urls = [
  'https://img.test/1.jpg',
  'https://img.test/2.jpg',
  'https://img.test/3.jpg',
];

final List<String> _many = [
  for (var i = 1; i <= 12; i++) 'https://img.test/$i.jpg',
];
final List<String> _small = [
  for (var i = 1; i <= 12; i++) 'https://img.test/$i-small.jpg',
];

const _hint = 'Swipe to browse, pinch to zoom';
const _failedHint = 'Swipe to browse other pictures';

/// The loading spinner never stops, so `pumpAndSettle` would time out.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 300));
}

Finder _picture(String url) => find.descendant(
  of: find.byType(PageView),
  matching: find.byWidgetPredicate(
    (widget) => widget is AppCachedImage && widget.imageUrl == url,
  ),
);

Finder _thumb(String url) => find.descendant(
  of: find.byType(ListView),
  matching: find.byWidgetPredicate(
    (widget) => widget is AppCachedImage && widget.imageUrl == url,
  ),
);

Finder _zoomArea(String url) =>
    find.ancestor(of: _picture(url), matching: find.byType(InteractiveViewer));

Finder _hintText(String text) => find.text(text);

double _opacityOf(WidgetTester tester, Finder thumb) => tester
    .widget<Opacity>(
      find.ancestor(of: thumb, matching: find.byType(Opacity)).first,
    )
    .opacity;

BoxDecoration _decorationOf(WidgetTester tester, Finder thumb) =>
    tester
            .widget<DecoratedBox>(
              find
                  .ancestor(of: thumb, matching: find.byType(DecoratedBox))
                  .first,
            )
            .decoration
        as BoxDecoration;

AnimatedOpacity _fadeOf(WidgetTester tester, Finder inside) =>
    tester.widget<AnimatedOpacity>(
      find.ancestor(of: inside, matching: find.byType(AnimatedOpacity)).first,
    );

Future<void> _tapThumb(WidgetTester tester, String url) =>
    tester.tap(_thumb(url), warnIfMissed: false);

IgnorePointer _blockerOf(WidgetTester tester) => tester.widget<IgnorePointer>(
  find
      .descendant(
        of: find.byType(AnimatedOpacity),
        matching: find.byType(IgnorePointer),
      )
      .first,
);

int _page(WidgetTester tester) =>
    tester.widget<PageView>(find.byType(PageView)).controller!.page!.round();

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);
  tearDown(() => AppCachedImage.debugImageProvider = null);

  Future<void> open(
    WidgetTester tester, {
    int index = 0,
    List<String> urls = _urls,
    List<String>? thumbnails,
    EdgeInsets padding = EdgeInsets.zero,
    bool reduceMotion = false,
    Set<String>? failing,
    Size? size,
  }) async {
    if (size != null) {
      tester.view
        ..devicePixelRatio = 2
        ..physicalSize = size * 2;
      addTearDown(tester.view.reset);
    }
    if (failing != null) {
      AppCachedImage.debugImageProvider = picturesFor(failing);
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: buildDarkTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(padding: padding, disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => FullScreenGalleryViewer.show(
                  context,
                  imageUrls: urls,
                  initialIndex: index,
                  thumbnailUrls: thumbnails,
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

  Future<void> swipeLeft(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(-200, 0), 1500);
    await _settle(tester);
  }

  Future<void> swipeRight(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(200, 0), 1500);
    await _settle(tester);
  }

  Future<void> zoom(WidgetTester tester, String url, double scale) async {
    tester
        .widget<InteractiveViewer>(_zoomArea(url))
        .transformationController!
        .value = Matrix4.diagonal3Values(
      scale,
      scale,
      1,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  group('opening', () {
    testWidgets('starts on the picture that was tapped', (tester) async {
      await open(tester, index: 1);

      expect(find.byType(FullScreenGalleryViewer), findsOneWidget);
      expect(_picture(_urls[1]), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgets('fits each whole picture instead of cropping it', (
      tester,
    ) async {
      await open(tester);

      final image = tester.widget<AppCachedImage>(_picture(_urls[0]));
      expect(image.fit, BoxFit.contain);
      expect(image.loadingWidget, isNotNull);
      expect(image.errorBuilder, isNotNull);
    });

    testWidgets('is a see-through, dismissible route on the app barrier', (
      tester,
    ) async {
      await open(tester);

      final route =
          ModalRoute.of(tester.element(find.byType(FullScreenGalleryViewer)))!
              as PageRoute<void>;

      expect(route.opaque, isFalse);
      expect(route.barrierDismissible, isTrue);
      expect(route.barrierColor, AppColors.barrier);
    });

    testWidgets('shows the page it was opened from underneath', (tester) async {
      await open(tester);

      expect(find.text('PAGE'), findsOneWidget);
    });
  });

  group('counter', () {
    testWidgets('is read as a sentence, not as symbols', (tester) async {
      await open(tester, index: 2);

      final text = tester.widget<Text>(find.text('3 / 3'));
      expect(text.semanticsLabel, 'Picture 3 of 3');
    });

    testWidgets('follows the swipe', (tester) async {
      await open(tester);

      await swipeLeft(tester);
      expect(find.text('2 / 3'), findsOneWidget);
      expect(_picture(_urls[1]), findsOneWidget);

      await swipeRight(tester);
      expect(find.text('1 / 3'), findsOneWidget);
    });

    testWidgets('is a 36px pill in the middle of the top row', (tester) async {
      await open(
        tester,
        index: 2,
        padding: const EdgeInsets.only(top: 40),
        size: const Size(392, 848),
      );

      final pill = find
          .ancestor(of: find.text('3 / 3'), matching: find.byType(Container))
          .first;
      final box = tester.widget<Container>(pill).decoration! as BoxDecoration;

      expect(tester.getSize(pill).height, 36);
      expect(tester.getCenter(pill).dx, 196);
      expect(
        tester.getCenter(pill).dy,
        tester.getCenter(find.byType(ScrimIconButton)).dy,
      );
      expect(box.color, AppColors.overlayDarker);
      expect(box.borderRadius, BorderRadius.circular(999));
    });

    testWidgets('is white, bold, with figures of one width', (tester) async {
      await open(tester);

      final style = tester.widget<Text>(find.text('1 / 3')).style!;

      expect(style.color, AppColors.iconLight);
      expect(style.fontSize, 14);
      expect(style.fontWeight, FontWeight.w700);
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    });
  });

  group('swiping', () {
    testWidgets('stops at the last picture', (tester) async {
      await open(tester, index: 2);

      await swipeLeft(tester);

      expect(find.text('3 / 3'), findsOneWidget);
    });

    testWidgets('stops at the first picture', (tester) async {
      await open(tester);

      await swipeRight(tester);

      expect(find.text('1 / 3'), findsOneWidget);
    });

    testWidgets('a single picture shows 1 / 1 and stays put', (tester) async {
      await open(tester, urls: [_urls.first]);

      await swipeLeft(tester);

      expect(find.text('1 / 1'), findsOneWidget);
      expect(_picture(_urls.first), findsOneWidget);
    });
  });

  group('zoom', () {
    testWidgets('allows pinching up to four times', (tester) async {
      await open(tester);

      final viewer = tester.widget<InteractiveViewer>(_zoomArea(_urls[0]));

      expect(viewer.maxScale, 4);
    });

    testWidgets('a zoomed picture is panned, not swiped away', (tester) async {
      await open(tester);

      await zoom(tester, _urls[0], 2);

      expect(
        tester.widget<PageView>(find.byType(PageView)).physics,
        isA<NeverScrollableScrollPhysics>(),
      );
      await swipeLeft(tester);
      expect(_page(tester), 0);
      expect(_picture(_urls[0]), findsOneWidget);
    });

    testWidgets('swiping works again once the picture is back to full size', (
      tester,
    ) async {
      await open(tester);

      await zoom(tester, _urls[0], 2);
      await zoom(tester, _urls[0], 1);

      expect(tester.widget<PageView>(find.byType(PageView)).physics, isNull);
      await swipeLeft(tester);
      expect(find.text('2 / 3'), findsOneWidget);
    });
  });

  group('close button', () {
    testWidgets('is a labelled 48px button', (tester) async {
      await open(tester);

      expect(find.byType(ScrimIconButton), findsOneWidget);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(
        tester.getSize(find.byType(ScrimIconButton)).shortestSide,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('sits 16px from the left under the status bar', (tester) async {
      await open(tester, padding: const EdgeInsets.only(top: 40));

      final topLeft = tester.getTopLeft(find.byType(ScrimIconButton));

      expect(topLeft.dx, 16);
      expect(topLeft.dy, 40 + 8);
    });

    testWidgets('closes the viewer and shows the page again', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Close'));
      await _settle(tester);

      expect(find.byType(FullScreenGalleryViewer), findsNothing);
      expect(find.text('PAGE'), findsOneWidget);
    });

    testWidgets('also closes with the system back button', (tester) async {
      await open(tester);

      await tester.binding.handlePopRoute();
      await _settle(tester);

      expect(find.byType(FullScreenGalleryViewer), findsNothing);
    });
  });

  group('thumbnail strip', () {
    const phone = Size(392, 848);

    testWidgets('draws every picture as a 52 by 72 thumbnail, 8px apart', (
      tester,
    ) async {
      await open(tester, urls: _many, thumbnails: _small, size: phone);

      final first = tester.getRect(_thumb(_small[0]));
      final second = tester.getRect(_thumb(_small[1]));

      expect(first.size, const Size(52, 72));
      expect(second.left - first.right, 8);
      expect(
        tester.widget<AppCachedImage>(_thumb(_small[0])).borderRadius,
        BorderRadius.circular(12),
      );
    });

    testWidgets('uses the small addresses and decodes them small', (
      tester,
    ) async {
      await open(tester, urls: _many, thumbnails: _small, size: phone);

      final image = tester.widget<AppCachedImage>(_thumb(_small[0]));

      expect(image.memCacheWidth, 104);
      expect(_thumb(_many[0]), findsNothing);
    });

    testWidgets('falls back to the pictures themselves without small ones', (
      tester,
    ) async {
      await open(tester, size: phone);

      expect(_thumb(_urls[0]), findsOneWidget);
      expect(_thumb(_urls[2]), findsOneWidget);
    });

    testWidgets('the current picture sits in the middle with a ring', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
      );

      final current = _thumb(_small[3]);
      final scheme = Theme.of(tester.element(find.byType(ListView)))
          .colorScheme;
      final shadows = _decorationOf(tester, current).boxShadow!;

      expect(tester.getCenter(current).dx, 196);
      expect(_opacityOf(tester, current), 1);
      expect(shadows, hasLength(2));
      expect(shadows[0].color, AppColors.primaryOnBarrier(scheme));
      expect(shadows[0].spreadRadius, 4);
      expect(shadows[1].color, AppColors.barrier.withValues(alpha: 1));
      expect(shadows[1].spreadRadius, 2);
      expect(shadows.every((shadow) => shadow.blurRadius == 0), isTrue);
    });

    testWidgets('the other thumbnails sit back at 55 percent', (tester) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
      );

      for (final i in [2, 4]) {
        expect(_opacityOf(tester, _thumb(_small[i])), 0.55);
        expect(_decorationOf(tester, _thumb(_small[i])).boxShadow, isNull);
      }
      expect(
        tester.getCenter(_thumb(_small[4])).dx -
            tester.getCenter(_thumb(_small[3])).dx,
        60,
      );
    });

    testWidgets('scrolls sideways', (tester) async {
      await open(tester, urls: _many, thumbnails: _small, size: phone);

      final list = tester.widget<ListView>(find.byType(ListView));

      expect(list.scrollDirection, Axis.horizontal);
      await tester.drag(find.byType(ListView), const Offset(-120, 0));
      await tester.pump();
      expect(
        find.text('1 / 12'),
        findsOneWidget,
        reason: 'only the strip moved',
      );
      expect(tester.getCenter(_thumb(_small[0])).dx, lessThan(196 - 60));
    });

    testWidgets('tapping a thumbnail goes to that picture', (tester) async {
      await open(tester, urls: _many, thumbnails: _small, size: phone);

      await _tapThumb(tester, _small[1]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('2 / 12'), findsOneWidget);
      expect(_picture(_many[1]), findsOneWidget);
    });

    testWidgets('tapping a thumbnail far away jumps there', (tester) async {
      await open(tester, urls: _many, thumbnails: _small, size: phone);

      await _tapThumb(tester, _small[3]);
      await tester.pump();

      expect(find.text('4 / 12'), findsOneWidget);
      expect(_picture(_many[3]), findsOneWidget);
    });

    testWidgets('tapping the current thumbnail changes nothing', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
      );

      await _tapThumb(tester, _small[3]);
      await _settle(tester);

      expect(find.text('4 / 12'), findsOneWidget);
    });

    testWidgets('follows a swipe and keeps the current one in the middle', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
      );

      await swipeLeft(tester);

      expect(find.text('5 / 12'), findsOneWidget);
      expect(tester.getCenter(_thumb(_small[4])).dx, closeTo(196, 0.5));
      expect(_opacityOf(tester, _thumb(_small[4])), 1);
      expect(_opacityOf(tester, _thumb(_small[3])), 0.55);

      await swipeRight(tester);

      expect(find.text('4 / 12'), findsOneWidget);
      expect(tester.getCenter(_thumb(_small[3])).dx, closeTo(196, 0.5));
      expect(_opacityOf(tester, _thumb(_small[4])), 0.55);
    });

    testWidgets('follows a tap in the same way', (tester) async {
      await open(tester, urls: _many, thumbnails: _small, size: phone);

      await _tapThumb(tester, _small[3]);
      await _settle(tester);

      expect(tester.getCenter(_thumb(_small[3])).dx, closeTo(196, 0.5));
    });

    testWidgets('the first and the last thumbnail can be in the middle', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 11,
        size: phone,
      );

      expect(tester.getCenter(_thumb(_small[11])).dx, closeTo(196, 0.5));
    });

    testWidgets('each thumbnail is a labelled button with a 48px target', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Open picture 2 of 12')),
        matchesSemantics(
          label: 'Open picture 2 of 12',
          isButton: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Open picture 4 of 12')),
        matchesSemantics(
          label: 'Open picture 4 of 12',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      final target = find.ancestor(
        of: _thumb(_small[1]),
        matching: find.byType(Stack),
      );
      expect(
        tester.getSize(target.first).shortestSide,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester
            .getSize(
              find
                  .descendant(
                    of: find.byType(ListView),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .shortestSide,
        greaterThanOrEqualTo(48),
      );
      handle.dispose();
    });

    testWidgets('shows the swipe hint 28px above the bottom edge', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        padding: const EdgeInsets.only(bottom: 34),
        size: phone,
      );

      final hint = _hintText(_hint);
      final style = tester.widget<Text>(hint).style!;

      expect(tester.getBottomLeft(hint).dy, 848 - 34 - 28);
      expect(tester.getCenter(hint).dx, 196);
      expect(style.fontSize, 13);
      expect(style.fontWeight, FontWeight.w600);
      expect(style.color, AppColors.iconMuted);
    });

    testWidgets('puts the strip under the picture and above the hint', (
      tester,
    ) async {
      await open(tester, urls: _many, size: phone);

      final strip = tester.getRect(find.byType(ListView));

      expect(strip.height, 80);
      expect(
        tester.getRect(_picture(_many[0])).bottom,
        lessThanOrEqualTo(strip.top),
      );
      expect(tester.getTopLeft(_hintText(_hint)).dy, greaterThan(strip.bottom));
    });
  });

  group('zoomed', () {
    const phone = Size(392, 848);

    Future<void> zoomedIn(
      WidgetTester tester, {
      bool reduceMotion = false,
    }) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        reduceMotion: reduceMotion,
      );
      await zoom(tester, _many[3], 2.4);
    }

    testWidgets('replaces the counter with a chip showing the scale', (
      tester,
    ) async {
      await zoomedIn(tester);

      expect(find.text('2.4×'), findsOneWidget);
      expect(find.text('4 / 12'), findsNothing);
      expect(find.byIcon(Icons.zoom_in_rounded), findsOneWidget);
      expect(tester.getCenter(find.text('2.4×')).dx, closeTo(196 + 11, 1));
    });

    testWidgets('rounds the scale to one decimal and follows the pinch', (
      tester,
    ) async {
      await zoomedIn(tester);

      await zoom(tester, _many[3], 3.14159);
      expect(find.text('3.1×'), findsOneWidget);

      await zoom(tester, _many[3], 1.5);
      expect(find.text('1.5×'), findsOneWidget);
    });

    testWidgets('the chip is read as a sentence', (tester) async {
      await zoomedIn(tester);

      expect(
        tester.widget<Text>(find.text('2.4×')).semanticsLabel,
        'Zoom 2.4 times',
      );
    });

    testWidgets('fades the strip and the hint out and stops their taps', (
      tester,
    ) async {
      await zoomedIn(tester);

      final fade = _fadeOf(tester, _thumb(_small[3]));

      expect(fade.opacity, 0);
      expect(fade.duration, const Duration(milliseconds: 200));
      expect(_fadeOf(tester, _hintText(_hint)), same(fade));
      expect(_blockerOf(tester).ignoring, isTrue);
    });

    testWidgets('hides the thumbnails from screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await zoomedIn(tester);

      expect(find.semantics.byLabel('Open picture 2 of 12'), findsNothing);
      handle.dispose();
    });

    testWidgets('fades with no delay when animations are off', (tester) async {
      await zoomedIn(tester, reduceMotion: true);

      expect(_fadeOf(tester, _hintText(_hint)).duration, Duration.zero);
      expect(_fadeOf(tester, _hintText(_hint)).opacity, 0);
    });

    testWidgets('keeps swiping paused', (tester) async {
      await zoomedIn(tester);

      await swipeLeft(tester);

      expect(_page(tester), 3);
    });

    testWidgets('brings everything back at full size', (tester) async {
      await zoomedIn(tester);

      await zoom(tester, _many[3], 1);

      expect(find.text('4 / 12'), findsOneWidget);
      expect(find.text('1.0×'), findsNothing);
      expect(find.byIcon(Icons.zoom_in_rounded), findsNothing);
      expect(_fadeOf(tester, _hintText(_hint)).opacity, 1);
      expect(_blockerOf(tester).ignoring, isFalse);
    });

    testWidgets('starts again at full size on the next picture', (
      tester,
    ) async {
      await open(tester, urls: _many, thumbnails: _small, size: phone);
      await _tapThumb(tester, _small[1]);
      await _settle(tester);

      expect(find.text('2 / 12'), findsOneWidget);
      expect(find.byIcon(Icons.zoom_in_rounded), findsNothing);
    });

    testWidgets('keeps Close in place', (tester) async {
      await zoomedIn(tester);

      await tester.tap(find.byTooltip('Close'));
      await _settle(tester);

      expect(find.byType(FullScreenGalleryViewer), findsNothing);
    });
  });

  group('loading', () {
    testWidgets('shows a 44px ring named Loading picture', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);

      final ring = find.descendant(
        of: find.byType(PageView),
        matching: find.byType(CircularProgressIndicator),
      );
      final scheme = Theme.of(tester.element(ring)).colorScheme;
      final indicator = tester.widget<CircularProgressIndicator>(ring);

      expect(tester.getSize(ring), const Size.square(44));
      expect(indicator.color, AppColors.primaryOnBarrier(scheme));
      expect(indicator.backgroundColor, AppColors.scrimTrack);
      expect(indicator.semanticsLabel, 'Loading picture');
      expect(find.bySemanticsLabel('Loading picture'), findsOneWidget);
      handle.dispose();
    });
  });

  group('a picture that fails', () {
    const phone = Size(392, 848);
    final broken = {_many[3], _small[4]};

    testWidgets('says so, with a Retry button', (tester) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      expect(find.text("Couldn't load this picture"), findsOneWidget);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(FilledButton, 'Retry')).height,
        48,
      );
    });

    testWidgets('draws a 76px tile with an image icon above the text', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      final tile = find
          .ancestor(
            of: find.byIcon(Icons.image_outlined).first,
            matching: find.byType(Container),
          )
          .first;
      final decoration =
          tester.widget<Container>(tile).decoration! as BoxDecoration;

      expect(tester.getSize(tile), const Size.square(76));
      expect(decoration.color, AppColors.scrimTile);
      expect(decoration.borderRadius, BorderRadius.circular(26));
      expect(
        tester.widget<Icon>(find.byIcon(Icons.image_outlined).first).size,
        34,
      );
      expect(
        tester.getCenter(tile).dx,
        tester.getCenter(find.text("Couldn't load this picture")).dx,
      );
      expect(
        tester.getBottomLeft(tile).dy,
        lessThan(tester.getTopLeft(find.text("Couldn't load this picture")).dy),
      );
    });

    testWidgets('writes the title in white and the line in muted white', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      final title = tester.widget<Text>(
        find.text("Couldn't load this picture"),
      );
      final line = tester.widget<Text>(
        find.text('Check your connection and try again.'),
      );

      expect(title.style!.color, AppColors.iconLight);
      expect(title.style!.fontWeight, FontWeight.w800);
      expect(line.style!.color, AppColors.iconMuted);
    });

    testWidgets('keeps the counter, Close and the strip', (tester) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      expect(find.text('4 / 12'), findsOneWidget);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(_thumb(_small[3]), findsOneWidget);
      expect(_fadeOf(tester, _thumb(_small[3])).opacity, 1);
    });

    testWidgets('changes the hint to the one for other pictures', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      expect(find.text(_failedHint), findsOneWidget);
      expect(find.text(_hint), findsNothing);

      await _tapThumb(tester, _small[2]);
      await _settle(tester);

      expect(find.text(_hint), findsOneWidget);
      expect(find.text(_failedHint), findsNothing);
    });

    testWidgets('cannot be zoomed or panned', (tester) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      final viewer = tester.widget<InteractiveViewer>(
        find.descendant(
          of: find.byType(PageView),
          matching: find.byType(InteractiveViewer),
        ),
      );

      expect(viewer.scaleEnabled, isFalse);
      expect(viewer.panEnabled, isFalse);
    });

    testWidgets('a thumbnail that fails shows a dashed placeholder', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      final placeholder = find.descendant(
        of: _thumb(_small[4]),
        matching: find.byType(CustomPaint),
      );
      expect(placeholder, findsWidgets);
      expect(
        find.descendant(
          of: _thumb(_small[4]),
          matching: find.byIcon(Icons.image_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _thumb(_small[2]),
          matching: find.byIcon(Icons.image_outlined),
        ),
        findsNothing,
      );
      expect(tester.getSize(_thumb(_small[4])), const Size(52, 72));
      expect(_opacityOf(tester, _thumb(_small[4])), 0.9);
      expect(_opacityOf(tester, _thumb(_small[2])), 0.55);
    });

    testWidgets('a thumbnail that fails still opens its picture', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      await _tapThumb(tester, _small[4]);
      await _settle(tester);

      expect(find.text('5 / 12'), findsOneWidget);
    });

    testWidgets('Retry loads the picture again', (tester) async {
      final failing = {..._many};
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: failing,
      );
      expect(find.text("Couldn't load this picture"), findsOneWidget);

      failing.remove(_many[3]);
      await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await _settle(tester);

      expect(find.text("Couldn't load this picture"), findsNothing);
      expect(find.text(_hint), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PageView),
          matching: find.byType(RawImage),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<InteractiveViewer>(
              find.descendant(
                of: find.byType(PageView),
                matching: find.byType(InteractiveViewer),
              ),
            )
            .scaleEnabled,
        isTrue,
      );
    });

    testWidgets('Retry that fails again shows the message again', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        index: 3,
        size: phone,
        failing: broken,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
      await _settle(tester);
      await tester.pump();

      expect(find.text("Couldn't load this picture"), findsOneWidget);
    });
  });

  group('reduced motion', () {
    const phone = Size(392, 848);

    testWidgets('a tap goes to the picture and the strip follows at once', (
      tester,
    ) async {
      await open(
        tester,
        urls: _many,
        thumbnails: _small,
        size: phone,
        reduceMotion: true,
      );

      await _tapThumb(tester, _small[1]);
      await tester.pump();

      expect(find.text('2 / 12'), findsOneWidget);
      expect(tester.getCenter(_thumb(_small[1])).dx, closeTo(196, 0.5));
    });

    testWidgets('a tap animates the neighbour when motion is on', (
      tester,
    ) async {
      await open(tester, urls: _many, thumbnails: _small, size: phone);

      await _tapThumb(tester, _small[1]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(_page(tester), 0, reason: 'still on its way');
      expect(
        tester.widget<PageView>(find.byType(PageView)).controller!.page,
        greaterThan(0),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('2 / 12'), findsOneWidget);
    });
  });
}
