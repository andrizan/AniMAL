import 'package:animal/core/providers.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/features/search/providers/search_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repo extends Fake implements AnimeRepository {
  final searches = <String>[];

  @override
  Future<List<Anime>> searchAnime(String query, {int limit = 20}) async {
    searches.add(query);
    return [Anime(id: 1, title: query)];
  }
}

void main() {
  late _Repo repo;
  late ProviderContainer container;

  setUp(() {
    repo = _Repo();
    container = ProviderContainer(
      retry: noProviderRetry,
      overrides: [animeRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
  });

  test('a query under two letters is answered without asking anyone', () async {
    expect(await container.read(animeSearchProvider('f').future), isEmpty);
    expect(await container.read(animeSearchProvider('  f ').future), isEmpty);
    expect(await container.read(animeSearchProvider('').future), isEmpty);

    expect(repo.searches, isEmpty);
  });

  test('a query of two letters is searched', () async {
    final result = await container.read(animeSearchProvider('fx').future);

    expect(repo.searches, ['fx']);
    expect(result.single.title, 'fx');
  });

  test('a query of three letters is searched', () async {
    final result = await container.read(animeSearchProvider('fxx').future);

    expect(repo.searches, ['fxx']);
    expect(result.single.title, 'fxx');
  });
}
