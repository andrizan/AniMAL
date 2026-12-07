import 'dart:async';

import 'package:animal/core/theme/app_theme.dart';
import 'package:animal/features/home/presentation/screens/home_page.dart';
import 'package:animal/features/home/presentation/widgets/home_nav_bar.dart';
import 'package:animal/shared/providers/airing_entry.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

class _Counter extends StatefulWidget {
  const new();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _count = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => _count++),
    child: Text('count $_count'),
  );
}

class _Airing extends Fake implements AiringRepository {
  int refreshes = 0;
  Exception? failure;
  Map<String, List<AiringEntry>> result = {};
  Completer<void>? gate;

  @override
  Future<Map<String, List<AiringEntry>>> refreshWeeklySchedule() async {
    refreshes++;
    await gate?.future;
    final error = failure;
    if (error != null) throw error;
    return result;
  }
}

int _selectedIndex(WidgetTester tester) =>
    tester.widget<HomeNavBar>(find.byType(HomeNavBar)).selectedIndex;

bool _barHasFocus(int index) {
  var inside = false;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
    if (e.widget.key == HomeNavBar.cellKey(index)) inside = true;
    return !inside;
  });
  return inside;
}

Future<void> _tabTo(WidgetTester tester, int index) async {
  for (var i = 0; i < 12; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    if (_barHasFocus(index)) return;
  }
  fail('Tab never reached destination $index');
}

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  late GoRouter router;
  late _Airing airing;
  var searchOpened = false;

  Future<void> open(WidgetTester tester, {String initial = 'home'}) async {
    searchOpened = false;
    airing = _Airing();
    router = GoRouter(
      initialLocation: '/$initial',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => HomePage(navigationShell: shell),
          branches: [
            for (final name in ['home', 'airing', 'calendar', 'profile'])
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/$name',
                    name: name,
                    builder: (context, _) => Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [Text('PAGE $name'), const _Counter()],
                    ),
                  ),
                ],
              ),
          ],
        ),
        GoRoute(
          path: '/search',
          name: 'search',
          builder: (context, _) {
            searchOpened = true;
            return const Scaffold(body: Text('SEARCH PAGE'));
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [airingRepositoryProvider.overrideWithValue(airing)],
        child: MaterialApp.router(
          routerConfig: router,
          theme: buildLightTheme(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the title and the four destinations', (tester) async {
    await open(tester);

    expect(find.text('Library'), findsOneWidget);
    for (final label in ['Home', 'Airing', 'Calendar', 'Profile']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('starts on the first destination', (tester) async {
    await open(tester);

    expect(find.text('PAGE home'), findsOneWidget);
    expect(_selectedIndex(tester), 0);
  });

  testWidgets('the bar floats 16px from the side edges and the bottom', (
    tester,
  ) async {
    await open(tester);

    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final bar = tester.getRect(find.byKey(HomeNavBar.cardKey));
    expect(bar.left, 16);
    expect(screen.width - bar.right, 16);
    expect(screen.height - bar.bottom, 16);
    expect(
      tester.getRect(find.text('PAGE home')).bottom,
      lessThan(bar.top),
      reason: 'the page ends above the bar',
    );
  });

  testWidgets('tapping a destination switches the page, selection and title', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();

    expect(find.text('PAGE calendar'), findsOneWidget);
    expect(find.text('Calendar'), findsNWidgets(2));
    expect(_selectedIndex(tester), 2);

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(find.text('PAGE profile'), findsOneWidget);
  });

  testWidgets('switching destinations keeps every page alive', (tester) async {
    await open(tester);
    await tester.tap(find.text('count 0'));
    await tester.pump();
    expect(find.text('count 1'), findsOneWidget);

    await tester.tap(find.text('Airing'));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/airing');
    expect(find.text('PAGE airing'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/home');
    expect(find.text('count 1'), findsOneWidget);

    await tester.tap(find.text('count 1'));
    await tester.pump();
    expect(find.text('count 2'), findsOneWidget);
  });

  testWidgets('tapping the selected destination stays on its page', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('count 0'));
    await tester.pump();

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    expect(_selectedIndex(tester), 0);
    expect(find.text('count 1'), findsOneWidget);
  });

  testWidgets('the keyboard reaches a destination and Enter opens it', (
    tester,
  ) async {
    await open(tester);

    await _tabTo(tester, 2);
    expect(_barHasFocus(2), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text('PAGE calendar'), findsOneWidget);
    expect(_selectedIndex(tester), 2);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/calendar');
  });

  testWidgets('the search button opens the search page', (tester) async {
    await open(tester);

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    expect(searchOpened, isTrue);
    expect(find.text('SEARCH PAGE'), findsOneWidget);
  });

  group('airing refresh button', () {
    testWidgets('is only shown on the Airing tab', (tester) async {
      await open(tester);
      expect(find.byTooltip('Refresh'), findsNothing);

      await tester.tap(find.text('Airing'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Refresh'), findsOneWidget);
    });

    testWidgets('refreshes the schedule', (tester) async {
      await open(tester, initial: 'airing');
      airing.result = {
        'monday': [
          AiringEntry(
            anilistId: 1,
            title: 'Show',
            airingAt: DateTime.now().toUtc(),
            episode: 1,
            timeUntilAiring: 0,
          ),
        ],
      };

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(airing.refreshes, 1);
      expect(find.textContaining('empty'), findsNothing);
    });

    testWidgets('warns when the refreshed schedule is empty', (tester) async {
      await open(tester, initial: 'airing');

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Airing schedule is empty, try again later'),
        findsOneWidget,
      );
    });

    testWidgets('reports a failure', (tester) async {
      await open(tester, initial: 'airing');
      airing.failure = Exception('offline');

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Refresh failed, showing cached schedule'),
        findsOneWidget,
      );
    });

    testWidgets('shows a spinner and ignores taps while refreshing', (
      tester,
    ) async {
      await open(tester, initial: 'airing');
      airing.gate = Completer<void>();

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump(const Duration(milliseconds: 50));

      final button = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'Refresh',
      );
      expect(find.byIcon(Icons.refresh), findsNothing);
      expect(tester.widget<IconButton>(button).onPressed, isNull);

      airing.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.refresh), findsOneWidget);
      expect(airing.refreshes, 1);
    });
  });
}
