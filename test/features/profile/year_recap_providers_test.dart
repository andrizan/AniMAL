import 'dart:async';

import 'package:animal/core/providers.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/models/my_list_status.dart';
import 'package:animal/data/models/watch_status.dart';
import 'package:animal/features/profile/providers/profile_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repo extends Fake implements AnimeRepository {
  final lists = <WatchStatus, List<Anime>>{};
  Completer<void>? gate;
  int calls = 0;

  @override
  Future<List<Anime>> getUserAnimeList({
    WatchStatus status = WatchStatus.watching,
  }) async {
    calls++;
    await gate?.future;
    return lists[status] ?? const <Anime>[];
  }
}

Anime _anime(
  int id,
  int year, {
  WatchStatus status = WatchStatus.completed,
  int? score,
}) => Anime(
  id: id,
  title: 'Anime $id',
  myListStatus: MyListStatus(
    status: status,
    score: score,
    updatedAt: DateTime(year, 6, 15, 12).toUtc().toIso8601String(),
  ),
);

void main() {
  late _Repo repo;
  late ProviderContainer container;
  final thisYear = DateTime.now().year;

  setUp(() {
    repo = _Repo();
    container = ProviderContainer(
      retry: noProviderRetry,
      overrides: [animeRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
  });

  Future<void> load() async {
    container.listen(profileListsProvider, (_, _) {});
    await container.read(profileListsProvider.future);
  }

  test('nothing is offered until the lists are loaded', () {
    expect(container.read(recapYearsProvider), isEmpty);
    expect(container.read(selectedRecapYearProvider), isNull);
    expect(container.read(yearRecapProvider), isNull);
  });

  test('a library without any update date has no year to recap', () async {
    repo.lists[WatchStatus.completed] = const [Anime(id: 1, title: 'A')];

    await load();

    expect(container.read(recapYearsProvider), isEmpty);
    expect(container.read(selectedRecapYearProvider), isNull);
    expect(container.read(yearRecapProvider), isNull);
  });

  test('the years of every list are offered, latest first', () async {
    repo.lists[WatchStatus.completed] = [
      _anime(1, thisYear - 2),
      _anime(2, thisYear),
    ];
    repo.lists[WatchStatus.dropped] = [_anime(3, thisYear - 1)];
    repo.lists[WatchStatus.planToWatch] = [_anime(4, thisYear - 1)];

    await load();

    expect(container.read(recapYearsProvider), [
      thisYear,
      thisYear - 1,
      thisYear - 2,
    ]);
  });

  group('the selected year', () {
    test('defaults to the current year when it has activity', () async {
      repo.lists[WatchStatus.completed] = [
        _anime(1, thisYear - 1),
        _anime(2, thisYear),
        _anime(3, thisYear + 1),
      ];

      await load();

      expect(container.read(selectedRecapYearProvider), thisYear);
      expect(container.read(yearRecapProvider)?.year, thisYear);
    });

    test('defaults to the latest year when the current one is quiet', () async {
      repo.lists[WatchStatus.completed] = [
        _anime(1, thisYear - 3),
        _anime(2, thisYear - 1),
      ];

      await load();

      expect(container.read(selectedRecapYearProvider), thisYear - 1);
      expect(container.read(yearRecapProvider)?.year, thisYear - 1);
    });

    test('a pick replaces the default and the recap follows it', () async {
      repo.lists[WatchStatus.completed] = [
        _anime(1, thisYear - 1, score: 6),
        _anime(2, thisYear, score: 10),
        _anime(3, thisYear, score: 8),
      ];
      await load();
      expect(container.read(yearRecapProvider)?.titlesUpdated, 2);
      expect(container.read(yearRecapProvider)?.meanScore, 9);

      container.read(recapYearChoiceProvider.notifier).year = thisYear - 1;

      expect(container.read(selectedRecapYearProvider), thisYear - 1);
      expect(container.read(yearRecapProvider)?.titlesUpdated, 1);
      expect(container.read(yearRecapProvider)?.meanScore, 6);
    });

    test('a pick survives the lists being reloaded', () async {
      repo.lists[WatchStatus.completed] = [
        _anime(1, thisYear - 1),
        _anime(2, thisYear),
      ];
      await load();
      container.read(recapYearChoiceProvider.notifier).year = thisYear - 1;

      repo.lists[WatchStatus.completed] = [
        _anime(1, thisYear - 1),
        _anime(2, thisYear),
        _anime(3, thisYear),
      ];
      container.read(animeListVersionProvider.notifier).bump();
      await container.read(profileListsProvider.future);

      expect(container.read(selectedRecapYearProvider), thisYear - 1);
      expect(container.read(recapYearsProvider), [thisYear, thisYear - 1]);
    });

    test('keeps showing the last recap while the lists reload', () async {
      repo.lists[WatchStatus.completed] = [_anime(1, thisYear)];
      await load();

      repo.gate = Completer<void>();
      container.read(animeListVersionProvider.notifier).bump();
      await Future<void>.delayed(Duration.zero);

      expect(container.read(profileListsProvider).isLoading, isTrue);
      expect(container.read(yearRecapProvider)?.titlesUpdated, 1);
      expect(container.read(selectedRecapYearProvider), thisYear);

      repo.gate!.complete();
      await container.read(profileListsProvider.future);
    });

    test('a pick that lost its activity falls back to the default', () async {
      repo.lists[WatchStatus.completed] = [
        _anime(1, thisYear - 1),
        _anime(2, thisYear),
      ];
      await load();
      container.read(recapYearChoiceProvider.notifier).year = thisYear - 1;

      repo.lists[WatchStatus.completed] = [_anime(2, thisYear)];
      container.read(animeListVersionProvider.notifier).bump();
      await container.read(profileListsProvider.future);

      expect(container.read(selectedRecapYearProvider), thisYear);
      expect(
        container.read(recapYearChoiceProvider.notifier).year,
        thisYear - 1,
      );
    });

    test('a pick for a year that never had activity is ignored', () async {
      repo.lists[WatchStatus.completed] = [_anime(1, thisYear)];
      await load();

      container.read(recapYearChoiceProvider.notifier).year = 1999;

      expect(container.read(selectedRecapYearProvider), thisYear);
    });
  });

  test('the recap and the insights read the five lists once', () async {
    repo.lists[WatchStatus.completed] = [_anime(1, thisYear, score: 7)];

    container
      ..listen(profileInsightsProvider, (_, _) {})
      ..listen(profileListsProvider, (_, _) {});
    await container.read(profileInsightsProvider.future);
    container.read(yearRecapProvider);

    expect(repo.calls, WatchStatus.values.length);
    expect(container.read(yearRecapProvider)?.titlesUpdated, 1);
  });

  test('a failure to load leaves the recap empty', () async {
    final failing = ProviderContainer(
      retry: noProviderRetry,
      overrides: [
        profileListsProvider.overrideWith((ref) => throw Exception('offline')),
      ],
    );
    addTearDown(failing.dispose);
    failing.listen(profileListsProvider, (_, _) {});
    await failing
        .read(profileListsProvider.future)
        .then<void>((_) {}, onError: (_) {});

    expect(failing.read(recapYearsProvider), isEmpty);
    expect(failing.read(yearRecapProvider), isNull);
  });
}
