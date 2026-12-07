import 'dart:async';

import 'package:animal/core/providers.dart';
import 'package:animal/features/airing/domain/usecases/get_next_up.dart';
import 'package:animal/features/airing/providers/airing_providers.dart';
import 'package:animal/shared/providers/clock_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 12, 7, 12);

AiringEntry _entry(
  int id,
  Duration airsIn, {
  int episode = 4,
  int? malId,
  DateTime? now,
}) {
  final at = (now ?? _now).add(airsIn);
  return AiringEntry(
    anilistId: id,
    malId: malId,
    title: 'Show $id',
    airingAt: at,
    episode: episode,
    timeUntilAiring: airsIn.inSeconds,
  );
}

void main() {
  group('GetNextUp', () {
    const getNextUp = GetNextUp();

    test('is none for an empty week', () {
      expect(getNextUp(const [], _now), isNull);
    });

    test('is the only entry that is still ahead', () {
      final only = _entry(1, const Duration(hours: 2));

      expect(getNextUp([only], _now), same(only));
    });

    test('is the earliest of several entries, whatever the order', () {
      final late = _entry(1, const Duration(hours: 9));
      final soon = _entry(2, const Duration(minutes: 20));
      final middle = _entry(3, const Duration(hours: 3));

      expect(getNextUp([late, soon, middle], _now), same(soon));
      expect(getNextUp([middle, late, soon], _now), same(soon));
    });

    test('breaks a tie on the time with the lowest anime id', () {
      final high = _entry(30, const Duration(hours: 1));
      final low = _entry(7, const Duration(hours: 1));
      final mid = _entry(12, const Duration(hours: 1));

      expect(getNextUp([high, low, mid], _now), same(low));
      expect(getNextUp([mid, high, low], _now), same(low));
    });

    test('breaks a tie of the id with the lowest episode', () {
      final second = _entry(7, const Duration(hours: 1), episode: 6);
      final first = _entry(7, const Duration(hours: 1), episode: 5);

      expect(getNextUp([second, first], _now), same(first));
    });

    test('an earlier time beats a lower id', () {
      final earlier = _entry(99, const Duration(minutes: 59));
      final lowerId = _entry(1, const Duration(hours: 1));

      expect(getNextUp([lowerId, earlier], _now), same(earlier));
    });

    test('skips entries that have already aired', () {
      final aired = _entry(1, const Duration(hours: -3));
      final justAired = _entry(2, const Duration(minutes: -1));
      final ahead = _entry(3, const Duration(days: 2));

      expect(getNextUp([aired, justAired, ahead], _now), same(ahead));
    });

    test('is none once every entry has aired', () {
      final entries = [
        _entry(1, const Duration(hours: -3)),
        _entry(2, const Duration(minutes: -1)),
      ];

      expect(getNextUp(entries, _now), isNull);
    });

    test('an entry airing this very second counts as aired', () {
      final now = _entry(1, Duration.zero);
      final half = _entry(2, const Duration(milliseconds: 500));

      expect(getNextUp([now, half], _now), isNull);
    });

    test('can be an entry without a MAL id', () {
      final noMal = _entry(5, const Duration(hours: 1));
      final mal = _entry(6, const Duration(hours: 2), malId: 6);

      expect(noMal.malId, isNull);
      expect(getNextUp([mal, noMal], _now), same(noMal));
    });

    test('moves on to the next entry as time passes', () {
      final first = _entry(1, const Duration(hours: 1));
      final second = _entry(2, const Duration(hours: 3));
      final third = _entry(3, const Duration(days: 1));
      final week = [third, second, first];

      expect(getNextUp(week, _now), same(first));
      expect(
        getNextUp(week, _now.add(const Duration(minutes: 59))),
        same(first),
      );
      expect(getNextUp(week, _now.add(const Duration(hours: 1))), same(second));
      expect(getNextUp(week, _now.add(const Duration(hours: 4))), same(third));
      expect(getNextUp(week, _now.add(const Duration(days: 2))), isNull);
    });

    test('reads the clock as an instant, in any zone', () {
      final entry = _entry(1, const Duration(hours: 1));

      expect(getNextUp([entry], _now.toLocal()), same(entry));
      expect(
        getNextUp([entry], _now.add(const Duration(hours: 2)).toLocal()),
        isNull,
      );
    });
  });

  group('nextUpAiringProvider', () {
    late StreamController<DateTime> clock;

    setUp(() => clock = StreamController<DateTime>());
    tearDown(() => unawaited(clock.close()));

    ProviderContainer open(Map<String, List<AiringEntry>> week) {
      final container = ProviderContainer(
        retry: noProviderRetry,
        overrides: [
          weeklyAiringProvider.overrideWith((ref) async => week),
          clockProvider.overrideWith((ref) => clock.stream),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('looks across all seven days of the week', () async {
      final now = DateTime.now().toUtc();
      final soon = _entry(2, const Duration(hours: 1), now: now);
      final container = open({
        'monday': [_entry(1, const Duration(days: 3), now: now)],
        'tuesday': const [],
        'sunday': [soon],
      })..listen(nextUpAiringProvider, (_, _) {});
      await container.read(weeklyAiringProvider.future);

      expect(container.read(nextUpAiringProvider), same(soon));
    });

    ProviderContainer openWith(
      Future<Map<String, List<AiringEntry>>> Function(Ref ref) week,
    ) {
      final container = ProviderContainer(
        retry: noProviderRetry,
        overrides: [
          weeklyAiringProvider.overrideWith(week),
          clockProvider.overrideWith((ref) => clock.stream),
        ],
      );
      addTearDown(container.dispose);
      container.listen(nextUpAiringProvider, (_, _) {});
      return container;
    }

    test('is none while the week is loading', () {
      final container = openWith(
        (ref) => Completer<Map<String, List<AiringEntry>>>().future,
      );

      expect(container.read(nextUpAiringProvider), isNull);
    });

    test('is none when the week failed to load', () async {
      final container = openWith((ref) async => throw Exception('offline'));
      await expectLater(
        container.read(weeklyAiringProvider.future),
        throwsException,
      );

      expect(container.read(nextUpAiringProvider), isNull);
    });

    test('moves on when the shared clock ticks past an airing time', () async {
      final now = DateTime.now().toUtc();
      final first = _entry(1, const Duration(hours: 1), now: now);
      final second = _entry(2, const Duration(hours: 3), now: now);
      final container = open({
        'monday': [second],
        'tuesday': [first],
      });
      final seen = <AiringEntry?>[];
      container.listen(
        nextUpAiringProvider,
        (_, next) => seen.add(next),
        fireImmediately: true,
      );
      await container.read(weeklyAiringProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(nextUpAiringProvider), same(first));

      clock.add(now.add(const Duration(minutes: 30)));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(nextUpAiringProvider), same(first));

      clock.add(now.add(const Duration(hours: 2)));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(nextUpAiringProvider), same(second));

      clock.add(now.add(const Duration(hours: 4)));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(nextUpAiringProvider), isNull);

      expect(seen.last, isNull);
      expect(seen.whereType<AiringEntry>(), [first, second]);
    });

    test('stays quiet while the choice does not change', () async {
      final now = DateTime.now().toUtc();
      final first = _entry(1, const Duration(hours: 5), now: now);
      final container = open({
        'monday': [first],
      });
      var notified = 0;
      container.listen(nextUpAiringProvider, (_, _) => notified++);
      await container.read(weeklyAiringProvider.future);
      await Future<void>.delayed(Duration.zero);
      final afterLoad = notified;

      for (var minute = 1; minute <= 3; minute++) {
        clock.add(now.add(Duration(minutes: minute)));
        await Future<void>.delayed(Duration.zero);
      }

      expect(notified, afterLoad);
    });
  });
}
