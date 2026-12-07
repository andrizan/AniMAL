import 'dart:async';

import 'package:animal/app.dart';
import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/router/app_router.dart';
import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/providers/theme_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_repository.dart';
import 'support/theme_fonts.dart';

const _method = MethodChannel('com.llfbandit.app_links/messages');
const _events = EventChannel('com.llfbandit.app_links/events');
const _launcher = MethodChannel('plugins.flutter.io/url_launcher');

class _Notifications extends Fake implements AnimeNotificationService {
  new({this.launchId});

  int? launchId;
  final followed = <int, String>{};
  final taps = StreamController<int>.broadcast();

  @override
  bool get permissionGranted => true;

  @override
  Map<int, String> get followedAnime => Map.unmodifiable(followed);

  @override
  Set<int> get notificationIds => followed.keys.toSet();

  @override
  int? consumeLaunchAnimeId() {
    final id = launchId;
    launchId = null;
    return id;
  }

  @override
  Stream<int> get onNotificationTapped => taps.stream;
}

class _AniList extends Fake implements AniListClient {
  final asked = <List<int>>[];

  @override
  Future<Map<int, ({String? status, List<AniListNextAiring> episodes})>>
  getUpcomingEpisodes(List<int> malIds) async {
    asked.add(malIds);
    return {};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  String? initialLink;
  late _AniList anilist;
  MockStreamHandlerEventSink? linkSink;
  late List<String> visited;
  late List<MethodCall> launched;
  Future<Map<String, dynamic>?> Function() latestRelease = () async => null;
  var releaseLookups = 0;

  setUp(() {
    launched = [];
    releaseLookups = 0;
    latestRelease = () async => null;
    initialLink = null;
    anilist = _AniList();
    linkSink = null;
    visited = [];
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(
        _method,
        (call) async => call.method == 'getInitialLink' ? initialLink : null,
      )
      ..setMockStreamHandler(
        _events,
        MockStreamHandler.inline(
          onListen: (_, sink) {
            linkSink = sink;
          },
        ),
      )
      ..setMockMethodCallHandler(_launcher, (call) async {
        launched.add(call);
        return true;
      });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(_method, null)
      ..setMockMethodCallHandler(_launcher, null)
      ..setMockStreamHandler(_events, null);
  });

  GoRouter fakeRouter() => GoRouter(
    initialLocation: '/start',
    routes: [
      GoRoute(
        path: '/start',
        builder: (context, _) => const Scaffold(body: Text('START')),
      ),
      GoRoute(
        path: AppRoutes.animeDetail,
        name: 'animeDetail',
        builder: (context, state) {
          visited.add('anime/${state.pathParameters['id']}');
          return Scaffold(body: Text('DETAIL ${state.pathParameters['id']}'));
        },
      ),
      GoRoute(
        path: AppRoutes.oauthCallback,
        builder: (context, state) {
          visited.add('callback?${state.uri.query}');
          return const Scaffold(body: Text('CALLBACK'));
        },
      ),
    ],
  );

  Future<_Notifications> open(
    WidgetTester tester, {
    int? launchId,
    String version = '2.10.0',
    Map<int, String> followed = const {},
  }) async {
    final notifications = _Notifications(launchId: launchId)
      ..followed.addAll(followed);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          malAuthRepositoryProvider.overrideWithValue(
            FakeAuthRepository()..authenticated = true,
          ),
          notificationServiceProvider.overrideWithValue(notifications),
          anilistApiProvider.overrideWithValue(anilist),
          routerProvider.overrideWithValue(fakeRouter()),
          latestReleaseProvider.overrideWithValue(() {
            releaseLookups++;
            return latestRelease();
          }),
          appVersionProvider.overrideWithValue(() async => version),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    return notifications;
  }

  testWidgets('shows the router content with the app title', (tester) async {
    await open(tester);

    expect(find.text('START'), findsOneWidget);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      'AniMAL',
    );
  });

  testWidgets('follows the saved theme, dark by default', (tester) async {
    await open(tester);

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
  });

  testWidgets('uses a saved light theme', (tester) async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'light'});
    await open(tester);
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
  });

  group('accent', () {
    MaterialApp app(WidgetTester tester) =>
        tester.widget<MaterialApp>(find.byType(MaterialApp));

    testWidgets('is Sky in both themes by default', (tester) async {
      await open(tester);

      expect(
        app(tester).theme!.colorScheme.primary,
        AccentPreset.sky.light.primary,
      );
      expect(
        app(tester).darkTheme!.colorScheme.primary,
        AccentPreset.sky.dark.primary,
      );
    });

    testWidgets('uses a saved accent in both themes', (tester) async {
      SharedPreferences.setMockInitialValues({'accent': 'sage'});
      await open(tester);
      await tester.pumpAndSettle();

      expect(
        app(tester).theme!.colorScheme.primary,
        AccentPreset.sage.light.primary,
      );
      expect(
        app(tester).darkTheme!.colorScheme.primary,
        AccentPreset.sage.dark.primary,
      );
    });

    testWidgets('rebuilds the theme when the accent changes', (tester) async {
      await open(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(App)),
      );

      container.read(accentProvider.notifier).setAccent(AccentPreset.rose);
      await tester.pumpAndSettle();

      expect(
        app(tester).theme!.colorScheme.primary,
        AccentPreset.rose.light.primary,
      );
      expect(
        app(tester).darkTheme!.colorScheme.primary,
        AccentPreset.rose.dark.primary,
      );
      expect(
        Theme.of(tester.element(find.text('START'))).colorScheme.primary,
        AccentPreset.rose.dark.primary,
      );
      expect(find.text('START'), findsOneWidget);
    });
  });

  group('pure black', () {
    MaterialApp app(WidgetTester tester) =>
        tester.widget<MaterialApp>(find.byType(MaterialApp));

    testWidgets('is off by default: the dark theme keeps its midnight', (
      tester,
    ) async {
      await open(tester);

      expect(app(tester).darkTheme!.colorScheme, AppColors.dark);
      expect(app(tester).theme!.colorScheme, AppColors.light);
    });

    testWidgets('a saved choice puts the dark theme on black, not the light', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'amoled': true});
      await open(tester);
      await tester.pumpAndSettle();

      expect(app(tester).darkTheme!.colorScheme, AppColors.darkAmoled);
      expect(
        app(tester).darkTheme!.scaffoldBackgroundColor,
        const Color(0xFF000000),
      );
      expect(app(tester).theme!.colorScheme, AppColors.light);
      expect(
        Theme.of(tester.element(find.text('START'))).colorScheme.surface,
        const Color(0xFF000000),
      );
    });

    testWidgets('rebuilds the theme when it is switched, keeping the accent', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'accent': 'rose'});
      await open(tester);
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(App)),
      );
      expect(
        Theme.of(tester.element(find.text('START'))).colorScheme.surface,
        AppColors.dark.surface,
      );

      container.read(amoledProvider.notifier).setAmoled(value: true);
      await tester.pumpAndSettle();

      final scheme = Theme.of(tester.element(find.text('START'))).colorScheme;
      expect(scheme.surface, const Color(0xFF000000));
      expect(scheme.surfaceContainerLow, AppColors.amoledCard);
      expect(scheme.primary, AccentPreset.rose.dark.primary);
      expect(find.text('START'), findsOneWidget);

      container.read(amoledProvider.notifier).setAmoled(value: false);
      await tester.pumpAndSettle();

      expect(
        Theme.of(tester.element(find.text('START'))).colorScheme.surface,
        AppColors.dark.surface,
      );
    });
  });

  group('update notice', () {
    Map<String, dynamic> release(String tag) => {
      'tag_name': tag,
      'html_url': 'https://github.com/andrizan/AniMAL/releases/tag/$tag',
      'body': 'notes',
    };

    testWidgets('appears when a newer version is published', (tester) async {
      latestRelease = () async => release('v2.11.0');

      await open(tester);

      expect(find.text('AniMAL v2.11.0 is available'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
    });

    testWidgets('Download opens the release page in the browser', (
      tester,
    ) async {
      latestRelease = () async => release('v2.11.0');
      await open(tester);

      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();

      final call = launched.single;
      final args = call.arguments as Map;
      expect(call.method, 'launch');
      expect(
        args['url'],
        'https://github.com/andrizan/AniMAL/releases/tag/v2.11.0',
      );
      expect(args['useWebView'], isFalse);
    });

    testWidgets('does not appear on the latest version', (tester) async {
      latestRelease = () async => release('v2.10.0');

      await open(tester);

      expect(find.textContaining('is available'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('does not appear when the installed version is newer', (
      tester,
    ) async {
      latestRelease = () async => release('v2.9.0');

      await open(tester);

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('stays quiet when the check fails', (tester) async {
      latestRelease = () async => throw Exception('offline');

      await open(tester);

      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('START'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('stays quiet when GitHub has no answer', (tester) async {
      await open(tester);

      expect(find.byType(SnackBar), findsNothing);
      expect(releaseLookups, 1);
    });

    testWidgets('is checked once per launch, not on every rebuild', (
      tester,
    ) async {
      latestRelease = () async => release('v2.11.0');
      await open(tester);

      await tester.pump(const Duration(seconds: 20));
      await tester.pumpAndSettle();

      expect(releaseLookups, 1);
    });

    testWidgets('never holds up the first screen', (tester) async {
      final gate = Completer<Map<String, dynamic>?>();
      latestRelease = () => gate.future;

      await open(tester);

      expect(find.text('START'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      gate.complete(release('v2.11.0'));
      await tester.pump();
      await tester.pump();

      expect(find.text('AniMAL v2.11.0 is available'), findsOneWidget);
    });

    testWidgets('shows over the page that is open', (tester) async {
      latestRelease = () async => release('v2.11.0');

      await open(tester, launchId: 7);

      expect(find.text('DETAIL 7'), findsOneWidget);
      expect(find.text('AniMAL v2.11.0 is available'), findsOneWidget);
    });

    testWidgets('can be closed right away', (tester) async {
      latestRelease = () async => release('v2.11.0');
      await open(tester);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('AniMAL v2.11.0 is available'), findsNothing);
      expect(launched, isEmpty);
    });

    testWidgets('names the version without a leading v', (tester) async {
      latestRelease = () async => release('v3.0.0');

      await open(tester);

      expect(find.text('AniMAL v3.0.0 is available'), findsOneWidget);
      expect(find.textContaining('vv'), findsNothing);
    });

    testWidgets('stays up long enough to read and goes away by itself', (
      tester,
    ) async {
      latestRelease = () async => release('v2.11.0');
      await open(tester);

      await tester.pump(const Duration(seconds: 6));
      expect(find.text('AniMAL v2.11.0 is available'), findsOneWidget);

      await tester.pump(const Duration(seconds: 13));
      await tester.pumpAndSettle();
      expect(find.text('AniMAL v2.11.0 is available'), findsNothing);
    });
  });

  group('reminders', () {
    testWidgets('are synced once the first screen is up', (tester) async {
      await open(tester, followed: {1: 'One', 2: 'Two'});

      expect(anilist.asked, [
        [1, 2],
      ]);
    });

    testWidgets('are not looked up when nobody is followed', (tester) async {
      await open(tester);

      expect(anilist.asked, isEmpty);
    });

    testWidgets('are synced again when the app comes back', (tester) async {
      final notifications = await open(tester);
      expect(anilist.asked, isEmpty);

      notifications.followed[1] = 'One';
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(anilist.asked, [
        [1],
      ]);
    });

    testWidgets('are not asked about again right after coming back', (
      tester,
    ) async {
      await open(tester, followed: {1: 'One'});

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(anilist.asked, hasLength(1));
    });
  });

  group('notifications', () {
    testWidgets('tapping one opens that anime', (tester) async {
      final notifications = await open(tester);

      notifications.taps.add(42);
      await tester.pumpAndSettle();

      expect(find.text('DETAIL 42'), findsOneWidget);
    });

    testWidgets(
      'an app launched from a notification opens that anime at once',
      (tester) async {
        await open(tester, launchId: 7);

        expect(find.text('DETAIL 7'), findsOneWidget);
      },
    );

    testWidgets('a normal launch stays on the start page', (tester) async {
      await open(tester);

      expect(find.text('START'), findsOneWidget);
      expect(visited, isEmpty);
    });
  });

  group('deep links', () {
    testWidgets(
      'the OAuth redirect that opened the app goes to the callback page',
      (tester) async {
        initialLink = 'animal://oauth/callback?code=abc%2B1&state=xyz';
        await open(tester);

        expect(find.text('CALLBACK'), findsOneWidget);
        expect(
          Uri.splitQueryString(visited.single.substring('callback?'.length)),
          {'code': 'abc+1', 'state': 'xyz'},
        );
      },
    );

    testWidgets('a redirect that arrives while running is handled too', (
      tester,
    ) async {
      await open(tester);

      linkSink!.success('animal://oauth/callback?code=live&state=s1');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('CALLBACK'), findsOneWidget);
    });

    testWidgets('a denied authorization still reaches the callback page', (
      tester,
    ) async {
      initialLink = 'animal://oauth/callback?error=access_denied&state=s1';
      await open(tester);

      expect(find.text('CALLBACK'), findsOneWidget);
    });

    testWidgets('a MyAnimeList anime link that opened the app shows it', (
      tester,
    ) async {
      initialLink = 'https://myanimelist.net/anime/5114/Fullmetal_Alchemist';
      await open(tester);

      expect(find.text('DETAIL 5114'), findsOneWidget);
    });

    testWidgets('a MyAnimeList anime link opened while running shows it', (
      tester,
    ) async {
      await open(tester);

      linkSink!.success('https://myanimelist.net/anime/21');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('DETAIL 21'), findsOneWidget);
    });

    testWidgets('the launching link arriving twice opens one page', (
      tester,
    ) async {
      initialLink = 'https://myanimelist.net/anime/5114';
      await open(tester);

      linkSink!.success('https://myanimelist.net/anime/5114');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      expect(find.text('START'), findsOneWidget);
    });

    testWidgets('another anime link, even right after, still opens', (
      tester,
    ) async {
      initialLink = 'https://myanimelist.net/anime/5114';
      await open(tester);

      linkSink!.success('https://myanimelist.net/anime/21');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('DETAIL 21'), findsOneWidget);
    });

    testWidgets('a MyAnimeList page that is not an anime is ignored', (
      tester,
    ) async {
      await open(tester);

      linkSink!.success('https://myanimelist.net/anime/season/2026/fall');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('START'), findsOneWidget);
      expect(visited, isEmpty);
    });

    testWidgets('unrelated links are ignored', (tester) async {
      await open(tester);

      linkSink!.success('https://example.com/whatever');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('START'), findsOneWidget);
    });
  });
}
