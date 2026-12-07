import 'dart:async';

import 'package:animal/core/providers.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/anime_detail.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/profile/presentation/widgets/profile_header.dart';
import 'package:animal/features/profile/presentation/widgets/year_recap_card.dart';
import 'package:animal/features/profile/providers/profile_providers.dart';
import 'package:animal/shared/widgets/section_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

Anime _anime(
  int id,
  int year,
  int month, {
  String? title,
  WatchStatus status = WatchStatus.completed,
  int? score,
  int? episodes,
  double? mean,
  List<String> genres = const [],
}) => Anime(
  id: id,
  title: title ?? 'Anime $id',
  mean: mean,
  numEpisodes: episodes,
  genres: [
    for (var i = 0; i < genres.length; i++) Genre(id: i, name: genres[i]),
  ],
  myListStatus: MyListStatus(
    status: status,
    score: score,
    updatedAt: DateTime(year, month, 15, 12).toUtc().toIso8601String(),
  ),
);

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  final thisYear = DateTime.now().year;
  final lastYear = thisYear - 1;

  List<Anime> library() => [
    _anime(
      1,
      thisYear,
      10,
      title: 'Frieren',
      score: 10,
      mean: 8.4,
      episodes: 12,
      genres: ['Action', 'Drama'],
    ),
    _anime(
      2,
      thisYear,
      10,
      title: 'Mushishi',
      score: 8,
      mean: 7.9,
      episodes: 24,
      genres: ['Action'],
    ),
    _anime(3, thisYear, 3, status: WatchStatus.watching, genres: ['Comedy']),
    _anime(
      4,
      lastYear,
      5,
      title: 'Old favourite',
      score: 6,
      episodes: 50,
      genres: ['Mecha'],
    ),
  ];

  late String? opened;

  Future<ProviderContainer> show(
    WidgetTester tester,
    FutureOr<List<Anime>> Function() lists,
  ) async {
    opened = null;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 1800);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => const Scaffold(
            body: SingleChildScrollView(child: YearRecapCard()),
          ),
        ),
        GoRoute(
          path: '/anime/:id',
          name: 'animeDetail',
          builder: (context, state) {
            opened = state.pathParameters['id'];
            return Scaffold(body: Text('DETAIL ${state.pathParameters['id']}'));
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          profileListsProvider.overrideWith((ref) async => await lists()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
  }

  String tile(WidgetTester tester, String label) => tester
      .widget<ProfileStatTile>(find.widgetWithText(ProfileStatTile, label))
      .value;

  Future<void> chooseYear(WidgetTester tester, int year) async {
    await tester.tap(find.byTooltip('Choose year'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PopupMenuItem<int>),
        matching: find.text('$year'),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the figures of the latest year', (tester) async {
    await show(tester, library);

    expect(find.text('Year in review'), findsOneWidget);
    expect(find.text('$thisYear'), findsOneWidget);

    expect(tile(tester, 'Titles'), '3');
    expect(tile(tester, 'Completed'), '2');
    expect(tile(tester, 'Mean score'), '9.00');

    expect(find.text('Top genres'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('Comedy'), findsOneWidget);
    expect(find.text('Drama'), findsOneWidget);
    expect(find.text('Mecha'), findsNothing);

    expect(find.text('Busiest month: Oct (2 titles)'), findsOneWidget);
    expect(find.text('Episodes finished: 36'), findsOneWidget);

    expect(find.text('Top rated'), findsOneWidget);
    expect(find.text('Frieren'), findsOneWidget);
    expect(find.text('You 10'), findsOneWidget);
    expect(find.text('8.4'), findsOneWidget);
    expect(find.text('Mushishi'), findsOneWidget);
    expect(find.text('You 8'), findsOneWidget);
    expect(find.text('7.9'), findsOneWidget);
    expect(find.text('Old favourite'), findsNothing);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(2));

    expect(
      find.text("Counted from each title's last list update in $thisYear."),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the genre bars are named for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await show(tester, library);

    expect(find.bySemanticsLabel(RegExp('Action, 2 titles')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Drama, 1 title')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the year pill is a 40px pill in a 48px hit area', (
    tester,
  ) async {
    await show(tester, library);

    final menu = find.byType(PopupMenuButton<int>);
    expect(tester.getSize(menu).height, 48);
    final pill = find.ancestor(
      of: find.text('$thisYear'),
      matching: find.byType(Container),
    );
    expect(tester.getSize(pill.first).height, 40);
    expect(find.byTooltip('Choose year'), findsOneWidget);
  });

  testWidgets('the menu lists the years with a check on the current one', (
    tester,
  ) async {
    await show(tester, library);

    await tester.tap(find.byTooltip('Choose year'));
    await tester.pumpAndSettle();

    final items = find.byType(PopupMenuItem<int>);
    expect(items, findsNWidgets(2));
    expect(
      tester
          .widgetList<Text>(
            find.descendant(of: items, matching: find.byType(Text)),
          )
          .map((text) => text.data),
      ['$thisYear', '$lastYear'],
    );
    expect(
      find.descendant(
        of: find.widgetWithText(PopupMenuItem<int>, '$thisYear'),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(PopupMenuItem<int>, '$lastYear'),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsNothing,
    );
  });

  testWidgets('choosing another year updates every figure', (tester) async {
    await show(tester, library);

    await chooseYear(tester, lastYear);

    expect(find.text('$lastYear'), findsOneWidget);
    expect(find.text('$thisYear'), findsNothing);
    expect(tile(tester, 'Titles'), '1');
    expect(tile(tester, 'Completed'), '1');
    expect(tile(tester, 'Mean score'), '6.00');
    expect(find.text('Mecha'), findsOneWidget);
    expect(find.text('Action'), findsNothing);
    expect(find.text('Busiest month: May (1 title)'), findsOneWidget);
    expect(find.text('Episodes finished: 50'), findsOneWidget);
    expect(find.text('Old favourite'), findsOneWidget);
    expect(find.text('You 6'), findsOneWidget);
    expect(find.text('Frieren'), findsNothing);
    expect(
      find.text("Counted from each title's last list update in $lastYear."),
      findsOneWidget,
    );

    await chooseYear(tester, thisYear);

    expect(find.text('Frieren'), findsOneWidget);
    expect(tile(tester, 'Mean score'), '9.00');
  });

  testWidgets('keeps the chosen year when the lists change', (tester) async {
    var list = library();
    final container = await show(tester, () => list);
    await chooseYear(tester, lastYear);

    list = [...library(), _anime(5, lastYear, 7, score: 4)];
    container.invalidate(profileListsProvider);
    await tester.pumpAndSettle();

    expect(find.text('$lastYear'), findsOneWidget);
    expect(tile(tester, 'Titles'), '2');
    expect(tile(tester, 'Mean score'), '5.00');
  });

  testWidgets('a year without scores or completions shows dashes and omits '
      'what it has not got', (tester) async {
    await show(
      tester,
      () => [_anime(1, thisYear, 2, status: WatchStatus.watching)],
    );

    expect(tile(tester, 'Mean score'), '-');
    expect(tile(tester, 'Completed'), '0');
    expect(find.text('Top rated'), findsNothing);
    expect(find.textContaining('Episodes finished'), findsNothing);
    expect(find.text('Top genres'), findsNothing);
    expect(find.text('Busiest month: Feb (1 title)'), findsOneWidget);
    expect(find.text('Year in review'), findsOneWidget);
  });

  testWidgets('is left out when no year has activity', (tester) async {
    await show(tester, () => const [Anime(id: 1, title: 'No dates')]);

    expect(find.text('Year in review'), findsNothing);
    expect(find.byType(SectionCard), findsNothing);
    expect(find.byTooltip('Choose year'), findsNothing);
  });

  testWidgets('is left out for an empty library', (tester) async {
    await show(tester, () => const []);

    expect(find.byType(SectionCard), findsNothing);
  });

  testWidgets('shows nothing while the lists load, then the card', (
    tester,
  ) async {
    final gate = Completer<List<Anime>>();
    await show(tester, () => gate.future);

    expect(find.byType(SectionCard), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    gate.complete(library());
    await tester.pumpAndSettle();

    expect(find.text('Year in review'), findsOneWidget);
  });

  testWidgets('shows nothing when the lists fail to load', (tester) async {
    await show(tester, () => throw Exception('offline'));

    expect(find.byType(SectionCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a top rated row opens the anime detail', (tester) async {
    await show(tester, library);

    await tester.tap(find.text('Mushishi'));
    await tester.pumpAndSettle();

    expect(opened, '2');
    expect(find.text('DETAIL 2'), findsOneWidget);
  });
}
