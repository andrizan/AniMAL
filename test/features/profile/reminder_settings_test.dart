import 'package:animal/core/constants/mal_endpoints.dart';
import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/local/anime_cache.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/features/profile/presentation/widgets/reminder_settings.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/theme_fonts.dart';

class _Notifications extends Fake implements AnimeNotificationService {
  bool granted = true;
  bool grantOnRequest = false;
  int requests = 0;
  final followed = <int, String>{};
  final automatic = <int>{};
  final leads = <int>[];
  int automaticCancelled = 0;

  @override
  bool get permissionGranted => granted;

  @override
  Map<int, String> get followedAnime => Map.unmodifiable(followed);

  @override
  Set<int> get automaticAnime => Set.unmodifiable(automatic);

  @override
  Set<int> get optedOutAnime => const {};

  @override
  Set<int> get notificationIds => {...followed.keys, ...automatic};

  @override
  Future<bool> requestPermission() async {
    requests++;
    if (grantOnRequest) granted = true;
    return granted;
  }

  @override
  Future<ScheduleResult> scheduleAnimeNotification({
    required int animeId,
    required String title,
    required int episode,
    required DateTime airingAt,
    bool follow = true,
    int leadMinutes = ApiConstants.notificationLeadMinutes,
  }) async {
    leads.add(leadMinutes);
    if (!followed.containsKey(animeId)) automatic.add(animeId);
    return ScheduleResult.scheduled;
  }

  @override
  Future<void> cancelOtherEpisodes(
    int animeId, {
    required Set<int> episodes,
  }) async {}

  @override
  Future<void> cancelAutomatic() async {
    automaticCancelled++;
    automatic.clear();
  }
}

class _AniList extends Fake implements AniListClient {
  final asked = <List<int>>[];

  @override
  Future<Map<int, ({String? status, List<AniListNextAiring> episodes})>>
  getUpcomingEpisodes(List<int> malIds) async {
    asked.add(malIds);
    return {
      for (final id in malIds)
        id: (
          status: 'RELEASING',
          episodes: [
            AniListNextAiring(
              airingAt: DateTime.now().toUtc().add(const Duration(days: 2)),
              episode: 4,
              timeUntilAiring: 172800,
            ),
          ],
        ),
    };
  }
}

class _Cache extends Fake implements AnimeCache {
  List<Anime>? watching = const [];

  @override
  Future<List<Anime>?> getUserAnimeList(
    String status,
    int limit,
    int offset,
  ) async => watching;
}

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  late _Notifications notifications;
  late _AniList anilist;
  late _Cache cache;

  setUp(() {
    notifications = _Notifications();
    anilist = _AniList();
    cache = _Cache();
  });

  Future<void> open(
    WidgetTester tester, {
    Map<String, Object> stored = const {},
    double textScale = 1,
  }) async {
    SharedPreferences.setMockInitialValues(stored);
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(notifications),
          anilistApiProvider.overrideWithValue(anilist),
          animeCacheProvider.overrideWithValue(cache),
        ],
        child: MaterialApp(
          theme: buildDarkTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.symmetric(horizontal: 38),
              child: ReminderSettingsRows(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Finder leadPill() => find.byTooltip('Choose lead time');

  bool switchOn(WidgetTester tester) =>
      tester.widget<Switch>(find.byType(Switch)).value;

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  group('lead time row', () {
    testWidgets('names the setting and the default value', (tester) async {
      await open(tester);

      expect(find.text('Reminder lead time'), findsOneWidget);
      expect(find.text('15 minutes'), findsOneWidget);
      expect(find.text('15 min'), findsOneWidget);
    });

    testWidgets('shows the stored value', (tester) async {
      await open(tester, stored: {'reminder_lead_minutes': 30});

      expect(find.text('30 minutes'), findsOneWidget);
      expect(find.text('30 min'), findsOneWidget);
    });

    testWidgets('an unknown stored value shows fifteen minutes', (
      tester,
    ) async {
      await open(tester, stored: {'reminder_lead_minutes': 20});

      expect(find.text('15 minutes'), findsOneWidget);
    });

    testWidgets('has a 48px hit area and a tooltip', (tester) async {
      await open(tester);

      expect(leadPill(), findsOneWidget);
      expect(tester.getSize(leadPill()).height, greaterThanOrEqualTo(48));
    });

    testWidgets('the menu offers 5, 15, 30 and 60 with a check on the current '
        'one', (tester) async {
      await open(tester, stored: {'reminder_lead_minutes': 30});

      await tester.tap(leadPill());
      await tester.pumpAndSettle();

      for (final minutes in [5, 15, 30, 60]) {
        expect(
          find.descendant(
            of: find.byType(PopupMenuItem<int>),
            matching: find.text('$minutes min'),
          ),
          findsOneWidget,
        );
      }
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(PopupMenuItem<int>, '30 min'),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('choosing a value shows it and keeps it', (tester) async {
      await open(tester);

      await tester.tap(leadPill());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PopupMenuItem<int>, '60 min'));
      await tester.pumpAndSettle();

      expect(find.text('60 minutes'), findsOneWidget);
      expect(find.text('15 minutes'), findsNothing);
      expect((await prefs()).getInt('reminder_lead_minutes'), 60);
    });

    testWidgets('choosing a value moves the reminders that are pending', (
      tester,
    ) async {
      notifications.followed[1] = 'One';
      await open(tester);

      await tester.tap(leadPill());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PopupMenuItem<int>, '5 min'));
      await tester.pumpAndSettle();

      expect(anilist.asked, [
        [1],
      ]);
      expect(notifications.leads, [5]);
    });
  });

  group('follow what I am watching row', () {
    testWidgets('names the setting and starts off', (tester) async {
      await open(tester);

      expect(find.text("Follow what I'm watching"), findsOneWidget);
      expect(
        find.text('Reminders for every airing anime in Watching'),
        findsOneWidget,
      );
      expect(switchOn(tester), isFalse);
      expect(notifications.requests, 0);
    });

    testWidgets('shows the stored choice', (tester) async {
      await open(tester, stored: {'reminders_follow_watching': true});

      expect(switchOn(tester), isTrue);
    });

    testWidgets('turning it on keeps it and schedules what is airing', (
      tester,
    ) async {
      cache.watching = [
        const Anime(id: 2, title: 'Two', status: 'currently_airing'),
      ];
      await open(tester);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(switchOn(tester), isTrue);
      expect((await prefs()).getBool('reminders_follow_watching'), isTrue);
      expect(anilist.asked, [
        [2],
      ]);
      expect(notifications.automatic, {2});
    });

    testWidgets('asks for the permission now and a grant turns it on', (
      tester,
    ) async {
      notifications
        ..granted = false
        ..grantOnRequest = true;
      await open(tester);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(notifications.requests, 1);
      expect(switchOn(tester), isTrue);
      expect(find.text('Notification permission denied'), findsNothing);
    });

    testWidgets('a refused permission puts the switch back off', (
      tester,
    ) async {
      notifications.granted = false;
      await open(tester);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(notifications.requests, 1);
      expect(switchOn(tester), isFalse);
      expect(find.text('Notification permission denied'), findsOneWidget);
      expect((await prefs()).getBool('reminders_follow_watching'), isNull);
      expect(anilist.asked, isEmpty);
    });

    testWidgets('turning it off cancels only the automatic reminders', (
      tester,
    ) async {
      notifications
        ..followed[1] = 'One'
        ..automatic.add(2);
      await open(tester, stored: {'reminders_follow_watching': true});

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(switchOn(tester), isFalse);
      expect(notifications.automaticCancelled, 1);
      expect(notifications.automatic, isEmpty);
      expect(notifications.followed, {1: 'One'});
      expect((await prefs()).getBool('reminders_follow_watching'), isFalse);
      expect(find.text('Notification permission denied'), findsNothing);
    });
  });

  testWidgets('both rows fit a compact phone at a large text size', (
    tester,
  ) async {
    await open(tester, textScale: 1.3);

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(Switch)).height,
      greaterThanOrEqualTo(32),
    );
    expect(
      tester.getSize(find.byType(SwitchListTile)).height,
      greaterThanOrEqualTo(48),
    );
  });
}
