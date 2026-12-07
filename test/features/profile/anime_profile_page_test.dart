import 'dart:async';

import 'package:animal/core/config/env.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/mal_user.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/profile/domain/entities/profile_insights.dart';
import 'package:animal/features/profile/presentation/screens/anime_profile_page.dart';
import 'package:animal/features/profile/presentation/widgets/accent_swatches.dart';
import 'package:animal/features/profile/presentation/widgets/profile_header.dart';
import 'package:animal/features/profile/presentation/widgets/profile_icon_tile.dart';
import 'package:animal/features/profile/presentation/widgets/profile_sections.dart';
import 'package:animal/features/profile/providers/profile_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:animal/shared/providers/theme_providers.dart';
import 'package:animal/shared/widgets/markdown_body.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_auth_repository.dart';
import '../../support/theme_fonts.dart';

const _stats = AnimeStatistics(
  numDaysWatched: 30.76,
  numDaysWatching: 2,
  numDaysCompleted: 27.5,
  numDaysDropped: 1.26,
  meanScore: 7.9,
  numItems: 166,
  numEpisodes: 2500,
  numItemsWatching: 3,
  numItemsCompleted: 120,
  numItemsOnHold: 1,
  numItemsDropped: 2,
  numItemsPlanToWatch: 40,
);

const _noInsights = ProfileInsights(
  totalCount: 0,
  scoreCounts: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  genres: [],
  formats: [],
  activity: [],
);

class _Repo extends Fake implements AnimeRepository;

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  late FakeAuthRepository auth;
  late _Repo repo;
  String? openedRoute;

  Future<void> open(
    WidgetTester tester, {
    bool signedIn = true,
    FutureOr<MalUser?> Function()? user,
    Future<Map<String, dynamic>?> Function()? release,
    String version = '2.9.0',
    Map<String, Object> prefs = const {},
    ProfileInsights insights = _noInsights,
    List<Anime> lists = const [],
    ThemeData? theme,
    Brightness? followAccent,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    PackageInfo.setMockInitialValues(
      appName: 'AniMAL',
      packageName: 'com.andrizan.animal',
      version: version,
      buildNumber: '1',
      buildSignature: '',
    );
    auth = FakeAuthRepository()..authenticated = signedIn;
    repo = _Repo();
    openedRoute = null;
    final overrides = <Override>[
      malAuthRepositoryProvider.overrideWithValue(auth),
      animeRepositoryProvider.overrideWithValue(repo),
      userInfoProvider.overrideWith(
        (ref) async =>
            await (user ??
                () => const MalUser(
                  id: 1,
                  name: 'andrizan',
                  animeStatistics: _stats,
                ))(),
      ),
      profileInsightsProvider.overrideWith((ref) async => insights),
      profileListsProvider.overrideWith((ref) async => lists),
      if (release != null) latestReleaseProvider.overrideWithValue(release),
    ];
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => const Scaffold(body: AnimeProfilePage()),
        ),
        GoRoute(
          path: '/login',
          name: 'login',
          builder: (context, _) {
            openedRoute = '/login';
            return const Scaffold(body: Text('LOGIN PAGE'));
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: overrides,
        child: Consumer(
          builder: (context, ref, _) {
            final accent = ref.watch(accentProvider);
            final amoled = ref.watch(amoledProvider);
            return MaterialApp.router(
              theme: switch (followAccent) {
                Brightness.light => buildLightTheme(accent: accent),
                Brightness.dark => buildDarkTheme(
                  accent: accent,
                  amoled: amoled,
                ),
                null => theme,
              },
              routerConfig: router,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
    await tester.tap(f.first);
    await tester.pumpAndSettle();
  }

  group('profile header', () {
    testWidgets('shows the user and their location', (tester) async {
      await open(
        tester,
        user: () =>
            const MalUser(id: 1, name: 'andrizan', location: 'Indonesia'),
      );

      expect(find.text('andrizan'), findsOneWidget);
      expect(find.textContaining('Indonesia'), findsOneWidget);
    });

    testWidgets('shows a placeholder while loading', (tester) async {
      final gate = Completer<MalUser?>();
      SharedPreferences.setMockInitialValues({});
      auth = FakeAuthRepository()..authenticated = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            malAuthRepositoryProvider.overrideWithValue(auth),
            userInfoProvider.overrideWith((ref) => gate.future),
            profileInsightsProvider.overrideWith((ref) async => _noInsights),
          ],
          child: const MaterialApp(home: Scaffold(body: AnimeProfilePage())),
        ),
      );
      await tester.pump();

      expect(find.byType(ProfileHeaderPlaceholder), findsOneWidget);
      gate.complete(const MalUser(id: 1, name: 'late'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileHeaderPlaceholder), findsNothing);
      expect(find.text('late'), findsOneWidget);
    });

    testWidgets('shows the error and reloads on Retry', (tester) async {
      var fail = true;
      await open(
        tester,
        user: () {
          if (fail) throw Exception('offline');
          return const MalUser(id: 1, name: 'andrizan');
        },
      );
      expect(find.text('Failed to load profile'), findsOneWidget);

      fail = false;
      await tester.tap(find.byTooltip('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('andrizan'), findsOneWidget);
    });

    testWidgets('has no refresh button', (tester) async {
      await open(tester);

      expect(find.byType(ProfileHeader), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsNothing);
      expect(find.byIcon(Icons.refresh), findsNothing);
    });

    testWidgets('an anonymous profile (null user) shows no header', (
      tester,
    ) async {
      await open(tester, user: () => null);

      expect(find.byType(ProfileHeader), findsNothing);
      expect(find.text('Failed to load profile'), findsNothing);
    });
  });

  group('header details', () {
    testWidgets('shows when the user joined and the three headline numbers', (
      tester,
    ) async {
      await open(
        tester,
        user: () => const MalUser(
          id: 1,
          name: 'andrizan',
          joinedAt: '2019-03-12T09:41:05+00:00',
          animeStatistics: _stats,
        ),
      );

      expect(find.textContaining('Member since '), findsOneWidget);
      expect(find.textContaining('2019'), findsOneWidget);
      expect(find.text('30.8'), findsOneWidget);
      expect(find.text('Days watched'), findsOneWidget);
      expect(find.text('2,500'), findsOneWidget);
      expect(find.text('Episodes'), findsOneWidget);
      expect(find.text('7.90'), findsOneWidget);
      expect(find.text('Mean score'), findsOneWidget);
    });

    testWidgets('a user without a join date or location has no caption', (
      tester,
    ) async {
      await open(tester, user: () => const MalUser(id: 1, name: 'andrizan'));

      expect(find.textContaining('Member since'), findsNothing);
      expect(find.text('andrizan'), findsOneWidget);
    });

    testWidgets('the caption joins the join date and the location', (
      tester,
    ) async {
      await open(
        tester,
        user: () => const MalUser(
          id: 1,
          name: 'andrizan',
          joinedAt: '2019-03-12T09:41:05+00:00',
          location: 'Indonesia',
        ),
      );

      expect(find.textContaining('Member since '), findsOneWidget);
      expect(find.textContaining(' · Indonesia'), findsOneWidget);
    });

    testWidgets('missing headline numbers fall back to zero or a dash', (
      tester,
    ) async {
      await open(
        tester,
        user: () =>
            const MalUser(id: 1, name: 'u', animeStatistics: AnimeStatistics()),
      );

      expect(find.text('-'), findsOneWidget);
      expect(find.text('0'), findsWidgets);
    });

    testWidgets('a user without statistics has no headline numbers', (
      tester,
    ) async {
      await open(tester, user: () => const MalUser(id: 1, name: 'u'));

      expect(find.text('Days watched'), findsNothing);
      expect(find.byType(LibrarySection), findsNothing);
      expect(find.byType(TimeInvestedSection), findsNothing);
    });
  });

  group('statistics and charts', () {
    testWidgets('are shown for a signed in user', (tester) async {
      await open(tester);

      expect(find.byType(LibrarySection), findsOneWidget);
      expect(find.byType(TimeInvestedSection), findsOneWidget);
      expect(find.byType(InsightsSection), findsOneWidget);
      expect(find.text('166 anime'), findsOneWidget);
      expect(find.text('738 hours'), findsOneWidget);
    });

    testWidgets('the insight charts appear once the lists are analysed', (
      tester,
    ) async {
      await open(
        tester,
        insights: ProfileInsights(
          totalCount: 4,
          scoreCounts: const [0, 0, 0, 0, 0, 0, 1, 2, 0, 0],
          genres: const [CountEntry('Action', 3)],
          formats: const [CountEntry('TV', 4)],
          activity: [
            MonthActivity(month: DateTime(2026, 9), count: 2),
            MonthActivity(month: DateTime(2026, 10), count: 1),
          ],
        ),
      );

      expect(find.text('Score distribution'), findsOneWidget);
      expect(find.text('Top genres'), findsOneWidget);
      expect(find.text('Formats'), findsOneWidget);
      expect(find.text('Activity'), findsOneWidget);
    });

    testWidgets('the year in review sits between Activity and API Status', (
      tester,
    ) async {
      await open(
        tester,
        insights: ProfileInsights(
          totalCount: 1,
          scoreCounts: const [0, 0, 0, 0, 0, 0, 0, 1, 0, 0],
          genres: const [CountEntry('Action', 1)],
          formats: const [CountEntry('TV', 1)],
          activity: [MonthActivity(month: DateTime(2026, 10), count: 1)],
        ),
        lists: [
          Anime(
            id: 1,
            title: 'Frieren',
            myListStatus: MyListStatus(
              status: WatchStatus.completed,
              score: 8,
              updatedAt: DateTime(2026, 10, 3, 12).toIso8601String(),
            ),
          ),
        ],
      );

      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(find.text('Year in review'), findsOneWidget);
      expect(top('Year in review'), greaterThan(top('Activity')));
      expect(top('Year in review'), lessThan(top('API Status')));
    });

    testWidgets('no year in review for a library without update dates', (
      tester,
    ) async {
      await open(
        tester,
        insights: const ProfileInsights(
          totalCount: 1,
          scoreCounts: [0, 0, 0, 0, 0, 0, 0, 1, 0, 0],
          genres: [CountEntry('Action', 1)],
          formats: [CountEntry('TV', 1)],
          activity: [],
        ),
        lists: const [Anime(id: 1, title: 'Frieren')],
      );

      expect(find.text('Score distribution'), findsOneWidget);
      expect(find.text('Year in review'), findsNothing);
    });

    testWidgets('are replaced by a login prompt when signed out', (
      tester,
    ) async {
      await open(tester, signedIn: false);

      expect(find.byType(LibrarySection), findsNothing);
      expect(find.byType(InsightsSection), findsNothing);
      expect(find.byType(ProfileHeader), findsNothing);
      expect(find.text('Connect MyAnimeList'), findsOneWidget);
    });

    testWidgets('the login prompt opens the login page', (tester) async {
      await open(tester, signedIn: false);

      await tapVisible(tester, find.text('Log in'));

      expect(openedRoute, '/login');
    });

    testWidgets('a user MAL returned nothing for shows no charts', (
      tester,
    ) async {
      await open(tester, user: () => null);

      expect(find.byType(LibrarySection), findsNothing);
      expect(find.byType(InsightsSection), findsNothing);
    });
  });

  group('settings', () {
    testWidgets('the account tile reflects the session', (tester) async {
      await open(tester);

      expect(find.text('Connected'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsWidgets);
    });

    testWidgets('signed out, the account tile opens login', (tester) async {
      await open(tester, signedIn: false);

      expect(find.text('Tap to login'), findsOneWidget);
      await tapVisible(tester, find.text('MyAnimeList Account'));

      expect(openedRoute, '/login');
    });

    testWidgets('signed in, the account tile does nothing', (tester) async {
      await open(tester);

      await tapVisible(tester, find.text('MyAnimeList Account'));

      expect(openedRoute, isNull);
    });

    Set<ThemeMode> selectedTheme(WidgetTester tester) => tester
        .widget<SegmentedButton<ThemeMode>>(
          find.byType(SegmentedButton<ThemeMode>),
        )
        .selected;

    testWidgets('the theme segments flip the theme and remember it', (
      tester,
    ) async {
      await open(tester);
      expect(selectedTheme(tester), {ThemeMode.dark});

      await tapVisible(tester, find.text('Light'));

      expect(selectedTheme(tester), {ThemeMode.light});
      expect(
        (await SharedPreferences.getInstance()).getString('theme_mode'),
        'light',
      );
    });

    testWidgets('the theme segments are a 48px target in the app theme', (
      tester,
    ) async {
      await open(tester, theme: buildLightTheme());

      expect(
        tester.getSize(find.byType(SegmentedButton<ThemeMode>)).height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('a saved light theme is shown', (tester) async {
      await open(tester, prefs: {'theme_mode': 'light'});

      expect(selectedTheme(tester), {ThemeMode.light});
    });

    Finder swatch(AccentPreset preset) => find.byWidgetPredicate(
      (widget) => widget is Tooltip && widget.message == preset.label,
    );

    Future<String?> savedAccent() async =>
        (await SharedPreferences.getInstance()).getString('accent');

    testWidgets('keeps every settings row and adds Accent under Theme', (
      tester,
    ) async {
      await open(tester);

      for (final title in [
        'MyAnimeList Account',
        'Theme',
        'Accent',
        'About',
        'GitHub',
        'Check for Update',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      final theme = tester.getTopLeft(find.text('Theme')).dy;
      final accent = tester.getTopLeft(find.text('Accent')).dy;
      final about = tester.getTopLeft(find.text('About')).dy;
      expect(accent, greaterThan(theme));
      expect(accent, lessThan(about));
      expect(find.text('Light or dark'), findsOneWidget);
    });

    testWidgets('the accent row has a palette tile and names Sky', (
      tester,
    ) async {
      await open(tester);

      final tile = find.ancestor(
        of: find.byIcon(Icons.palette_outlined),
        matching: find.byType(ProfileIconTile),
      );
      expect(tile, findsOneWidget);
      expect(tester.getSize(tile), const Size.square(40));
      expect(find.text('Sky'), findsOneWidget);
      expect(find.byType(AccentSwatches), findsOneWidget);
      for (final preset in AccentPreset.values) {
        expect(swatch(preset), findsOneWidget, reason: preset.label);
      }
      expect(
        find.descendant(
          of: find.byType(AccentSwatches),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a swatch picks the accent, names it and remembers it', (
      tester,
    ) async {
      await open(tester);
      expect(await savedAccent(), isNull);

      await tapVisible(tester, swatch(AccentPreset.rose));

      expect(find.text('Rose'), findsOneWidget);
      expect(find.text('Sky'), findsNothing);
      expect(await savedAccent(), 'rose');
      expect(
        find.descendant(
          of: swatch(AccentPreset.rose),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('the selected swatch is announced as selected', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, prefs: {'accent': 'apricot'});

      Finder button(AccentPreset preset) => find.descendant(
        of: swatch(preset),
        matching: find.byType(IconButton),
      );
      await tester.ensureVisible(swatch(AccentPreset.apricot));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(button(AccentPreset.apricot)),
        matchesSemantics(
          label: 'Apricot',
          isButton: true,
          isEnabled: true,
          isFocusable: true,
          isSelected: true,
          hasEnabledState: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester.getSemantics(button(AccentPreset.sky)),
        matchesSemantics(
          label: 'Sky',
          isButton: true,
          isEnabled: true,
          isFocusable: true,
          hasEnabledState: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('a saved accent is shown', (tester) async {
      await open(tester, prefs: {'accent': 'sage'});

      expect(find.text('Sage'), findsOneWidget);
      expect(find.text('Sky'), findsNothing);
    });

    testWidgets('an unknown saved accent shows Sky', (tester) async {
      await open(tester, prefs: {'accent': 'purple'});

      expect(find.text('Sky'), findsOneWidget);
    });

    for (final brightness in Brightness.values) {
      testWidgets('the page theme follows the accent in ${brightness.name}', (
        tester,
      ) async {
        await open(tester, followAccent: brightness);
        Color primary() =>
            Theme.of(tester.element(find.byType(AnimeProfilePage)))
                .colorScheme
                .primary;
        expect(primary(), AccentPreset.sky.colorsFor(brightness).primary);

        for (final preset in AccentPreset.values.skip(1)) {
          await tapVisible(tester, swatch(preset));

          expect(
            primary(),
            preset.colorsFor(brightness).primary,
            reason: preset.label,
          );
        }
        await tapVisible(tester, swatch(AccentPreset.sky));
        expect(primary(), AccentPreset.sky.colorsFor(brightness).primary);
      });
    }

    testWidgets('the accent does not move the theme mode', (tester) async {
      await open(tester);

      await tapVisible(tester, swatch(AccentPreset.apricot));

      expect(selectedTheme(tester), {ThemeMode.dark});
      expect(
        (await SharedPreferences.getInstance()).getString('theme_mode'),
        isNull,
      );
    });

    Finder pureBlack() => find.widgetWithText(SwitchListTile, 'Pure black');

    bool pureBlackOn(WidgetTester tester) =>
        tester.widget<SwitchListTile>(pureBlack()).value;

    Future<bool?> savedAmoled() async =>
        (await SharedPreferences.getInstance()).getBool('amoled');

    ColorScheme pageScheme(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(AnimeProfilePage))).colorScheme;

    testWidgets('adds Pure black under Theme and Accent, off by default', (
      tester,
    ) async {
      await open(tester);

      expect(pureBlack(), findsOneWidget);
      expect(find.text('Darker backgrounds for OLED screens'), findsOneWidget);
      expect(pureBlackOn(tester), isFalse);
      final theme = tester.getTopLeft(find.text('Theme')).dy;
      final accent = tester.getTopLeft(find.text('Accent')).dy;
      final black = tester.getTopLeft(find.text('Pure black')).dy;
      final about = tester.getTopLeft(find.text('About')).dy;
      expect(black, greaterThan(accent));
      expect(accent, greaterThan(theme));
      expect(black, lessThan(about));
      expect(await savedAmoled(), isNull);
    });

    testWidgets('the Pure black row has an icon tile like the other rows', (
      tester,
    ) async {
      await open(tester);

      final tile = find.ancestor(
        of: find.byIcon(Icons.contrast),
        matching: find.byType(ProfileIconTile),
      );
      expect(tile, findsOneWidget);
      expect(tester.getSize(tile), const Size.square(40));
      expect(
        tester.getSize(pureBlack()).height,
        tester.getSize(find.widgetWithText(ListTile, 'About')).height,
      );
    });

    testWidgets('the switch turns pure black on and off and remembers it', (
      tester,
    ) async {
      await open(tester);

      await tapVisible(tester, find.byType(Switch));
      expect(pureBlackOn(tester), isTrue);
      expect(await savedAmoled(), isTrue);

      await tapVisible(tester, find.text('Pure black'));
      expect(pureBlackOn(tester), isFalse);
      expect(await savedAmoled(), isFalse);
    });

    testWidgets('a saved on is shown', (tester) async {
      await open(tester, prefs: {'amoled': true});

      expect(pureBlackOn(tester), isTrue);
    });

    testWidgets('the switch does not move the theme mode or the accent', (
      tester,
    ) async {
      await open(tester, prefs: {'accent': 'sage'});

      await tapVisible(tester, find.text('Pure black'));

      expect(selectedTheme(tester), {ThemeMode.dark});
      expect(find.text('Sage'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), isNull);
      expect(prefs.getString('accent'), 'sage');
    });

    testWidgets('the switch is one labelled toggle for assistive tech', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      await tester.ensureVisible(pureBlack());
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(pureBlack()),
        matchesSemantics(
          label: 'Pure black\nDarker backgrounds for OLED screens',
          isEnabled: true,
          isFocusable: true,
          hasEnabledState: true,
          hasToggledState: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );

      await tester.tap(pureBlack());
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(pureBlack()),
        matchesSemantics(
          label: 'Pure black\nDarker backgrounds for OLED screens',
          isEnabled: true,
          isFocusable: true,
          hasEnabledState: true,
          hasToggledState: true,
          isToggled: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('turning it on repaints the dark page on pure black', (
      tester,
    ) async {
      await open(tester, followAccent: Brightness.dark);
      expect(pageScheme(tester).surface, AppColors.dark.surface);
      expect(
        pageScheme(tester).surfaceContainerLow,
        AppColors.dark.surfaceContainerLow,
      );

      await tapVisible(tester, find.text('Pure black'));

      expect(pageScheme(tester).surface, const Color(0xFF000000));
      expect(pageScheme(tester).surfaceContainerLow, AppColors.amoledCard);
      expect(pageScheme(tester).brightness, Brightness.dark);

      await tapVisible(tester, find.text('Pure black'));

      expect(pageScheme(tester), AppColors.dark);
    });

    testWidgets('pure black keeps the chosen accent', (tester) async {
      await open(tester, followAccent: Brightness.dark);

      await tapVisible(tester, swatch(AccentPreset.rose));
      await tapVisible(tester, find.text('Pure black'));

      expect(
        pageScheme(tester).primary,
        AccentPreset.rose.colorsFor(Brightness.dark).primary,
      );
      expect(pageScheme(tester).surface, const Color(0xFF000000));
    });

    testWidgets('a light page ignores the switch', (tester) async {
      await open(tester, followAccent: Brightness.light);

      await tapVisible(tester, find.text('Pure black'));

      expect(pureBlackOn(tester), isTrue);
      expect(pageScheme(tester), AppColors.light);
    });

    testWidgets('the Pure black row fits a 360px phone without overflow', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, theme: buildDarkTheme(amoled: true));
      await tester.ensureVisible(pureBlack());
      await tester.pumpAndSettle();

      expect(
        tester
            .getTopRight(
              find.descendant(of: pureBlack(), matching: find.byType(Switch)),
            )
            .dx,
        lessThanOrEqualTo(360 - 20 - 18),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('fits a 360px wide phone in one row without overflow', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, theme: buildLightTheme());
      await tester.ensureVisible(swatch(AccentPreset.sage));
      await tester.pumpAndSettle();

      final tops = {
        for (final preset in AccentPreset.values)
          tester.getTopLeft(swatch(preset)).dy,
      };
      expect(tops, hasLength(1));
      expect(
        tester.getTopRight(swatch(AccentPreset.sage)).dx,
        lessThanOrEqualTo(360 - 20 - 18),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('About shows the installed version', (tester) async {
      await open(tester);

      await tapVisible(tester, find.text('About'));

      expect(find.text('v2.9.0'), findsOneWidget);
      expect(find.text('Unofficial MyAnimeList client'), findsOneWidget);
    });
  });

  group('logout', () {
    testWidgets('signs out and confirms', (tester) async {
      await open(tester);

      await tapVisible(tester, find.text('Logout'));

      expect(auth.logouts, 1);
      expect(find.text('Logged out'), findsOneWidget);
      expect(find.text('Logout'), findsNothing);
    });

    testWidgets('is not offered when signed out', (tester) async {
      await open(tester, signedIn: false);

      expect(find.text('Logout'), findsNothing);
    });
  });

  group('link settings', () {
    const channel = MethodChannel('com.andrizan.animal/link_settings');
    late List<String> opened;
    var result = true;

    setUp(() {
      opened = [];
      result = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            opened.add(call.method);
            return result;
          });
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    testWidgets('the tile opens the system link settings', (tester) async {
      await open(tester);

      await tapVisible(tester, find.text('MyAnimeList links'));

      expect(opened, ['open']);
      expect(find.text('Could not open the link settings'), findsNothing);
    });

    testWidgets('says so when the settings cannot be opened', (tester) async {
      result = false;
      await open(tester);

      await tapVisible(tester, find.text('MyAnimeList links'));
      await tester.pump();

      expect(find.text('Could not open the link settings'), findsOneWidget);
    });

    testWidgets('is shown when signed out too', (tester) async {
      await open(tester, signedIn: false);

      expect(find.text('MyAnimeList links'), findsOneWidget);
    });

    testWidgets('is left out where the OS has no such page', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(tester);

      expect(find.text('MyAnimeList links'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('source code link', () {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    late List<MethodCall> launched;

    setUp(() {
      launched = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(launcher, (call) async {
            launched.add(call);
            return true;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(launcher, null);
    });

    testWidgets('GitHub opens the repository in the browser', (tester) async {
      await open(tester);

      await tapVisible(tester, find.text('GitHub'));

      final call = launched.single;
      expect(call.method, 'launch');
      final args = call.arguments as Map;
      expect(args['url'], Env.githubRepoUrl);
      expect(args['useWebView'], isFalse);
    });
  });

  group('check for update', () {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    late List<MethodCall> launched;

    setUp(() {
      launched = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(launcher, (call) async {
            launched.add(call);
            return true;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(launcher, null);
    });

    Map<String, dynamic> release(String tag) => {
      'tag_name': tag,
      'html_url': 'https://github.com/andrizan/AniMAL/releases/tag/$tag',
      'body': 'What changed',
    };

    testWidgets('offers the new version with its notes', (tester) async {
      await open(tester, release: () async => release('v2.10.0'));

      await tapVisible(tester, find.text('Check for Update'));

      expect(find.text('Update Available'), findsOneWidget);
      expect(find.text('v2.9.0 → v2.10.0'), findsOneWidget);
      expect(find.text('What changed'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
    });

    Map<String, dynamic> releaseWith(String body) => {
      ...release('v2.10.0'),
      'body': body,
    };

    const notes = '''
## [2.10.0] - 2026-12-07

### Features

- Find in the list and sort by your **score**
  - Works on every tab
- Read the [release page](https://example.com/notes) or `flutter test`

1. First step
2. Second step

> Be careful with the first sync.

```sh
flutter build apk --release --split-per-abi --dart-define=MAL_CLIENT_ID=abc123
```

**Full Changelog**: https://github.com/andrizan/AniMAL/compare/v2.9.0...v2.10.0
''';

    testWidgets('draws the notes as markdown', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, release: () async => releaseWith(notes));

      await tapVisible(tester, find.text('Check for Update'));

      expect(find.text('Update Available'), findsOneWidget);
      expect(find.text('v2.9.0 → v2.10.0'), findsOneWidget);
      expect(find.text('[2.10.0] - 2026-12-07'), findsOneWidget);
      expect(find.text('Features'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Features')).flagsCollection.isHeader,
        isTrue,
      );
      expect(find.text('Works on every tab'), findsOneWidget);
      expect(find.text('First step'), findsOneWidget);
      expect(find.text('1.'), findsOneWidget);
      expect(find.textContaining('##'), findsNothing);
      expect(find.textContaining('**'), findsNothing);
      expect(find.text('Be careful with the first sync.'), findsOneWidget);
      expect(find.textContaining('flutter build apk'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a link in the notes opens in the browser', (tester) async {
      await open(tester, release: () async => releaseWith(notes));
      await tapVisible(tester, find.text('Check for Update'));

      await tester.tapOnText(find.textRange.ofSubstring('release page'));
      await tester.pump();

      expect(find.text('Update Available'), findsOneWidget);
      final call = launched.single;
      expect(call.method, 'launch');
      final args = call.arguments as Map;
      expect(args['url'], 'https://example.com/notes');
      expect(args['useWebView'], isFalse);
    });

    testWidgets('a javascript link in the notes does not open', (tester) async {
      await open(
        tester,
        release: () async => releaseWith('[run it](javascript:alert(1))'),
      );
      await tapVisible(tester, find.text('Check for Update'));

      await tester.tapOnText(find.textRange.ofSubstring('run it'));
      await tester.pump();

      expect(find.text('run it'), findsOneWidget);
      expect(launched, isEmpty);
    });

    testWidgets('long notes scroll inside about 60% of the screen', (
      tester,
    ) async {
      final lines = [
        for (var i = 1; i <= 120; i++) '- change number $i',
        '- the very last change',
      ];
      await open(
        tester,
        release: () async => releaseWith('### Many\n\n${lines.join('\n')}'),
      );
      await tapVisible(tester, find.text('Check for Update'));

      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final scroll = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(SingleChildScrollView),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(scroll).height,
        lessThanOrEqualTo(screen.height * 0.6 + 0.01),
      );
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      expect(find.text('v2.9.0 → v2.10.0'), findsOneWidget);
      expect(find.text('the very last change'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text('the very last change')).dy,
        greaterThan(tester.getBottomLeft(find.text('Download')).dy),
      );

      await tester.drag(scroll, const Offset(0, -20000));
      await tester.pumpAndSettle();

      expect(
        tester.getBottomLeft(find.text('the very last change')).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('Download')).dy),
      );
      expect(find.text('Download'), findsOneWidget);
    });

    testWidgets('keeps its buttons on a compact phone', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, release: () async => releaseWith(notes));

      await tapVisible(tester, find.text('Check for Update'));

      expect(tester.takeException(), isNull);
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      final dialog = tester.getRect(find.byType(AlertDialog));
      expect(dialog.bottom, lessThanOrEqualTo(800));
      expect(
        tester.getRect(find.text('Download')).bottom,
        lessThanOrEqualTo(dialog.bottom),
      );
    });

    testWidgets('the notes can be selected', (tester) async {
      await open(tester, release: () async => releaseWith(notes));
      await tapVisible(tester, find.text('Check for Update'));

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(SelectionArea),
        ),
        findsOneWidget,
      );
    });

    for (final (name, body) in [('empty', ''), ('blank', '  \n\t ')]) {
      testWidgets('$name notes leave no notes area', (tester) async {
        await open(tester, release: () async => releaseWith(body));

        await tapVisible(tester, find.text('Check for Update'));

        expect(find.text('Update Available'), findsOneWidget);
        expect(find.text('v2.9.0 → v2.10.0'), findsOneWidget);
        expect(find.byType(MarkdownBody), findsNothing);
        expect(find.text('Download'), findsOneWidget);
      });
    }

    testWidgets('notes with unfinished markdown do not break the dialog', (
      tester,
    ) async {
      await open(
        tester,
        release: () async => releaseWith('**open\n```\n[a](b\n<!--\n| x |'),
      );

      await tapVisible(tester, find.text('Check for Update'));

      expect(tester.takeException(), isNull);
      expect(find.text('Update Available'), findsOneWidget);
    });

    testWidgets('Later dismisses the offer', (tester) async {
      await open(tester, release: () async => release('v2.10.0'));
      await tapVisible(tester, find.text('Check for Update'));

      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();

      expect(find.text('Update Available'), findsNothing);
      expect(launched, isEmpty);
    });

    testWidgets('Download opens the release page in the browser', (
      tester,
    ) async {
      await open(tester, release: () async => release('v2.10.0'));
      await tapVisible(tester, find.text('Check for Update'));

      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();

      expect(find.text('Update Available'), findsNothing);
      final call = launched.single;
      expect(call.method, 'launch');
      final args = call.arguments as Map;
      expect(
        args['url'],
        'https://github.com/andrizan/AniMAL/releases/tag/v2.10.0',
      );
      expect(args['useWebView'], isFalse);
    });

    testWidgets('says up to date on the latest version', (tester) async {
      await open(tester, release: () async => release('v2.9.0'));

      await tapVisible(tester, find.text('Check for Update'));

      expect(find.text('Up to Date'), findsOneWidget);
      expect(
        find.text('You are running the latest version (v2.9.0).'),
        findsOneWidget,
      );
    });

    testWidgets('OK closes the up to date notice', (tester) async {
      await open(tester, release: () async => release('v2.9.0'));
      await tapVisible(tester, find.text('Check for Update'));

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('Up to Date'), findsNothing);
    });

    testWidgets('never offers a downgrade to an older release', (tester) async {
      await open(
        tester,
        version: '2.10.0',
        release: () async => release('v2.9.0'),
      );

      await tapVisible(tester, find.text('Check for Update'));

      expect(find.text('Up to Date'), findsOneWidget);
      expect(find.text('Update Available'), findsNothing);
    });

    testWidgets('tells the user when the check could not be made', (
      tester,
    ) async {
      await open(tester, release: () async => null);

      await tapVisible(tester, find.text('Check for Update'));

      expect(find.text('Could not check for updates'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('reports an unexpected failure', (tester) async {
      await open(tester, release: () async => throw Exception('boom'));

      await tapVisible(tester, find.text('Check for Update'));

      expect(find.textContaining('Failed to check update'), findsOneWidget);
    });
  });
}
