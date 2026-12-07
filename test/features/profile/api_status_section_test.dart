import 'package:animal/core/network/api_health_tracker.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/data/anilist/anilist_client.dart';
import 'package:animal/data/local/anilist_cache.dart';
import 'package:animal/features/profile/presentation/widgets/api_status_section.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_adapter.dart';
import '../../support/theme_fonts.dart';

class _NoCache extends Fake implements AniListCache;

/// A tracker whose MyAnimeList side last answered [lastHit].
class _Seeded extends ApiHealthTracker {
  new(this.lastHit);

  final DateTime lastHit;

  @override
  Map<ApiSource, ApiHealth> build() => {
    ...super.build(),
    ApiSource.mal: ApiHealth(
      source: ApiSource.mal,
      status: ApiStatus.healthy,
      totalHits: 4,
      totalErrors: 0,
      totalRateLimited: 0,
      lastHit: lastHit,
    ),
  };
}

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  late ProviderContainer container;
  late FakeAdapter mal;
  late FakeAdapter anilist;

  Future<void> open(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    mal = FakeAdapter((_) => const FakeResponse.json({'id': 1}));
    anilist = FakeAdapter(
      (_) => const FakeResponse.json(<String, Object?>{
        'data': <String, Object?>{},
      }),
    );
    final anilistClient = AniListClient(cache: _NoCache())
      ..dio.httpClientAdapter = anilist;
    container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(fakeDio(mal)),
        anilistApiProvider.overrideWithValue(anilistClient),
        ...overrides,
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ApiStatusSection()),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  ApiHealthTracker tracker() =>
      container.read(apiHealthTrackerProvider.notifier);

  testWidgets('lists both sources, untouched at first', (tester) async {
    await open(tester);

    expect(find.text('API Status'), findsOneWidget);
    expect(find.text('MyAnimeList'), findsOneWidget);
    expect(find.text('AniList'), findsOneWidget);
    expect(find.text('No requests yet'), findsNWidgets(2));
    expect(find.byIcon(Icons.help_outline), findsNWidgets(2));
  });

  group('error details', () {
    final longMessage =
        'This exception was thrown because the response has a status code of '
            '400 and RequestOptions.validateStatus was configured to throw for '
            'this status code. ' *
        4;

    Future<void> failMal(
      WidgetTester tester, {
      int code = 400,
      String? message,
    }) async {
      await open(tester);
      tracker()
        ..recordSuccess(ApiSource.anilist)
        ..recordError(ApiSource.mal, statusCode: code, message: message);
      await tester.pump();
    }

    testWidgets('a long message never grows the row', (tester) async {
      await failMal(tester, message: longMessage);

      final errorRow = find.ancestor(
        of: find.text('Error (400) · tap for details'),
        matching: find.byType(ListTile),
      );
      final healthyRow = find.ancestor(
        of: find.textContaining('OK · 1 hits'),
        matching: find.byType(ListTile),
      );
      expect(
        tester.getSize(errorRow).height,
        tester.getSize(healthyRow).height,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping an error opens its details', (tester) async {
      await failMal(tester, message: 'Boom happened');

      await tester.tap(find.text('Error (400) · tap for details'));
      await tester.pumpAndSettle();

      expect(find.text('MyAnimeList error'), findsOneWidget);
      expect(find.textContaining('Status code: 400'), findsOneWidget);
      expect(find.textContaining('Message: Boom happened'), findsOneWidget);
      expect(
        find.textContaining('MyAnimeList did not accept that request.'),
        findsOneWidget,
      );
      expect(find.textContaining('Last error:'), findsOneWidget);
      expect(find.textContaining('Requests: 0, errors: 1'), findsOneWidget);
    });

    testWidgets('the full long message is in the details', (tester) async {
      await failMal(tester, message: longMessage);

      await tester.tap(find.text('Error (400) · tap for details'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Message: This exception'), findsOneWidget);
      expect(find.byType(SelectableText), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an error without a message says unknown', (tester) async {
      await failMal(tester, code: 0);

      await tester.tap(find.text('Error · tap for details'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Message: Unknown error'), findsOneWidget);
      expect(find.textContaining('Status code'), findsNothing);
    });

    testWidgets('Close dismisses them', (tester) async {
      await failMal(tester, message: 'Boom');
      await tester.tap(find.text('Error (400) · tap for details'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(find.text('MyAnimeList error'), findsNothing);
    });

    testWidgets('Copy puts the details on the clipboard', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await failMal(tester, message: 'Boom');
      await tester.tap(find.text('Error (400) · tap for details'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();

      expect(copied, contains('Message: Boom'));
      expect(copied, contains('Status code: 400'));
      expect(find.text('MyAnimeList error'), findsNothing);
      expect(find.text('Details copied'), findsOneWidget);
    });

    testWidgets('a rate limit has details too', (tester) async {
      await open(tester);
      tracker().recordError(
        ApiSource.anilist,
        statusCode: 429,
        headers: {
          'retry-after': ['120'],
        },
      );
      await tester.pump();

      await tester.tap(find.textContaining('Rate limited (HTTP 429)'));
      await tester.pumpAndSettle();

      expect(find.text('AniList rate limit'), findsOneWidget);
      expect(
        find.textContaining('Too many requests. Wait a moment'),
        findsOneWidget,
      );
      expect(find.textContaining('1 time(s)'), findsWidgets);
    });

    testWidgets('a healthy or untouched source has nothing to open', (
      tester,
    ) async {
      await open(tester);
      tracker().recordSuccess(ApiSource.mal);
      await tester.pump();

      await tester.tap(find.textContaining('OK · 1 hits'));
      await tester.tap(find.text('No requests yet'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('subtitles', () {
    testWidgets('a healthy source shows hits and when it was last used', (
      tester,
    ) async {
      await open(tester);

      tracker()
        ..recordSuccess(ApiSource.mal)
        ..recordSuccess(ApiSource.mal)
        ..recordSuccess(ApiSource.mal);
      await tester.pump();

      expect(find.textContaining('OK · 3 hits · last'), findsOneWidget);
      expect(find.textContaining('s ago'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('an error shows its code and points to the details', (
      tester,
    ) async {
      await open(tester);

      tracker().recordError(
        ApiSource.anilist,
        statusCode: 500,
        message: 'Boom',
      );
      await tester.pump();

      expect(find.text('Error (500) · tap for details'), findsOneWidget);
      expect(find.textContaining('Boom'), findsNothing);
      expect(find.byIcon(Icons.error), findsOneWidget);
    });

    testWidgets('a connection error without a code omits it', (tester) async {
      await open(tester);

      tracker().recordError(
        ApiSource.mal,
        statusCode: 0,
        message: 'Connection failed',
      );
      await tester.pump();

      expect(find.text('Error · tap for details'), findsOneWidget);
      expect(find.textContaining('Connection failed'), findsNothing);
    });

    testWidgets('an error without a message still points to the details', (
      tester,
    ) async {
      await open(tester);

      tracker().recordError(ApiSource.mal, statusCode: 503);
      await tester.pump();

      expect(find.text('Error (503) · tap for details'), findsOneWidget);
    });

    testWidgets('rate limiting shows the count and the wait', (tester) async {
      await open(tester);

      tracker()
        ..recordError(
          ApiSource.anilist,
          statusCode: 429,
          headers: {
            'retry-after': ['90'],
          },
        )
        ..recordError(
          ApiSource.anilist,
          statusCode: 429,
          headers: {
            'retry-after': ['90'],
          },
        );
      await tester.pump();

      expect(find.text('Rate limited (HTTP 429) · 2 time(s)'), findsOneWidget);
      expect(find.byIcon(Icons.hourglass_top), findsOneWidget);
      expect(find.text('1m'), findsOneWidget);
    });

    testWidgets('a short wait is shown in seconds, a long one in hours', (
      tester,
    ) async {
      await open(tester);

      tracker().recordError(
        ApiSource.mal,
        statusCode: 429,
        headers: {
          'retry-after': ['45'],
        },
      );
      tracker().recordError(
        ApiSource.anilist,
        statusCode: 429,
        headers: {
          'retry-after': ['7500'],
        },
      );
      await tester.pump();

      expect(find.textContaining(RegExp(r'^4[3-5]s$')), findsOneWidget);
      expect(find.text('2h 4m'), findsOneWidget);
    });

    testWidgets('a success after rate limiting shows healthy again', (
      tester,
    ) async {
      await open(tester);
      tracker().recordError(
        ApiSource.mal,
        statusCode: 429,
        headers: {
          'retry-after': ['60'],
        },
      );
      await tester.pump();

      tracker().recordSuccess(ApiSource.mal);
      await tester.pump();

      expect(find.textContaining('OK · 1 hits'), findsOneWidget);
      expect(find.textContaining('Rate limited'), findsNothing);
    });
  });

  group('how long ago', () {
    final ago = {
      'seconds': (const Duration(seconds: 30), '30s ago'),
      'minutes': (const Duration(minutes: 5, seconds: 10), '5m ago'),
      'hours': (const Duration(hours: 3, minutes: 20), '3h ago'),
      'days': (const Duration(days: 2, hours: 5), '2d ago'),
    };

    for (final entry in ago.entries) {
      testWidgets('is counted in ${entry.key}', (tester) async {
        await open(
          tester,
          overrides: [
            apiHealthTrackerProvider.overrideWith(
              () => _Seeded(DateTime.now().subtract(entry.value.$1)),
            ),
          ],
        );

        expect(
          find.textContaining('OK · 4 hits · last ${entry.value.$2}'),
          findsOneWidget,
        );
      });
    }
  });

  group('testing connections', () {
    testWidgets('Test All pings both services', (tester) async {
      await open(tester);

      await tester.tap(find.text('Test All'));
      await tester.pumpAndSettle();

      expect(mal.requests.single.path, '/anime/1');
      expect(mal.requests.single.queryParameters, {'fields': 'id'});
      expect(anilist.requests.single.method, 'POST');
    });

    testWidgets('a row pings only its own service', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Test connection').first);
      await tester.pumpAndSettle();

      expect(mal.requests, hasLength(1));
      expect(anilist.requests, isEmpty);

      await tester.tap(find.byTooltip('Test connection').last);
      await tester.pumpAndSettle();
      expect(anilist.requests, hasLength(1));
    });

    testWidgets('a failing AniList ping does not crash the page', (
      tester,
    ) async {
      await open(tester);
      anilist = FakeAdapter((_) => const FakeResponse.json({}, status: 500));
      container.read(anilistApiProvider).dio.httpClientAdapter = anilist;

      await tester.tap(find.text('Test All'));
      await tester.pumpAndSettle();

      expect(anilist.requests, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failing row ping does not crash the page', (tester) async {
      await open(tester);
      mal = FakeAdapter((_) => const FakeResponse.json({}, status: 500));
      container.read(dioProvider).httpClientAdapter = mal;
      anilist = FakeAdapter((_) => const FakeResponse.json({}, status: 500));
      container.read(anilistApiProvider).dio.httpClientAdapter = anilist;

      await tester.tap(find.byTooltip('Test connection').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Test connection').last);
      await tester.pumpAndSettle();

      expect(mal.requests, hasLength(1));
      expect(anilist.requests, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failing ping does not crash the page', (tester) async {
      await open(tester);
      mal = FakeAdapter((_) => const FakeResponse.json({}, status: 500));
      container.read(dioProvider).httpClientAdapter = mal;

      await tester.tap(find.text('Test All'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Reset stats clears one source only', (tester) async {
    await open(tester);
    tracker()
      ..recordSuccess(ApiSource.mal)
      ..recordSuccess(ApiSource.anilist);
    await tester.pump();

    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset stats'));
    await tester.pumpAndSettle();

    expect(find.text('No requests yet'), findsOneWidget);
    expect(find.textContaining('OK · 1 hits'), findsOneWidget);
  });
}
