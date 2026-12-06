import 'package:animal/features/search/providers/search_history_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _key = SearchHistoryNotifier.storageKey;

void main() {
  late ProviderContainer container;

  ProviderContainer open() {
    final opened = ProviderContainer()..read(searchHistoryProvider);
    addTearDown(opened.dispose);
    return opened;
  }

  List<String> history() => container.read(searchHistoryProvider);

  SearchHistoryNotifier notifier() =>
      container.read(searchHistoryProvider.notifier);

  Future<void> loaded() => Future<void>.delayed(Duration.zero);

  Future<List<String>?> stored() async =>
      (await SharedPreferences.getInstance()).getStringList(_key);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    container = open();
  });

  test('starts empty when nothing was ever searched', () async {
    expect(history(), isEmpty);
    await loaded();

    expect(history(), isEmpty);
  });

  test('loads what an earlier session saved, newest first', () async {
    SharedPreferences.setMockInitialValues({
      _key: ['frieren', 'naruto', 'bleach'],
    });
    container = open();

    expect(history(), isEmpty);
    await loaded();

    expect(history(), ['frieren', 'naruto', 'bleach']);
  });

  test('puts the newest query first', () async {
    await notifier().add('naruto');
    await notifier().add('bleach');
    await notifier().add('frieren');

    expect(history(), ['frieren', 'bleach', 'naruto']);
  });

  test('keeps queries of at least two characters, trimmed', () async {
    await notifier().add('  frieren  ');
    await notifier().add('fx');
    await notifier().add('f');
    await notifier().add('  f ');
    await notifier().add('');
    await notifier().add('   ');

    expect(history(), ['fx', 'frieren']);
  });

  test('a repeated query moves to the front instead of twice', () async {
    await notifier().add('naruto');
    await notifier().add('bleach');
    await notifier().add('naruto');

    expect(history(), ['naruto', 'bleach']);
  });

  test(
    'repeats are found whatever the case, and the last spelling wins',
    () async {
      await notifier().add('Naruto');
      await notifier().add('bleach');
      await notifier().add('NARUTO');
      await notifier().add('  naruto ');

      expect(history(), ['naruto', 'bleach']);
    },
  );

  test('keeps at most ten, dropping the oldest', () async {
    for (var i = 1; i <= 12; i++) {
      await notifier().add('query $i');
    }

    expect(history(), hasLength(SearchHistoryNotifier.maxEntries));
    expect(history().first, 'query 12');
    expect(history().last, 'query 3');
    expect(history(), isNot(contains('query 2')));
  });

  test('a query repeated at the limit drops nothing', () async {
    for (var i = 1; i <= 10; i++) {
      await notifier().add('query $i');
    }
    await notifier().add('QUERY 1');

    expect(history(), hasLength(10));
    expect(history().first, 'QUERY 1');
    expect(history().last, 'query 2');
  });

  test('removes one query and leaves the others in place', () async {
    await notifier().add('naruto');
    await notifier().add('bleach');
    await notifier().add('frieren');

    await notifier().remove('bleach');

    expect(history(), ['frieren', 'naruto']);
    expect(await stored(), ['frieren', 'naruto']);
  });

  test('removing a query that is not there changes nothing', () async {
    await notifier().add('naruto');

    await notifier().remove('bleach');

    expect(history(), ['naruto']);
  });

  test('clear forgets everything', () async {
    await notifier().add('naruto');
    await notifier().add('bleach');

    await notifier().clear();

    expect(history(), isEmpty);
    expect(await stored(), isEmpty);
  });

  test('a clear survives a restart', () async {
    await notifier().add('naruto');
    await notifier().clear();

    container = open();
    await loaded();

    expect(history(), isEmpty);
  });

  test('every change is written to SharedPreferences', () async {
    await notifier().add('naruto');
    expect(await stored(), ['naruto']);

    await notifier().add('bleach');
    expect(await stored(), ['bleach', 'naruto']);
  });

  test('history survives a restart in the same order', () async {
    await notifier().add('naruto');
    await notifier().add('bleach');
    await notifier().add('frieren');

    container = open();
    await loaded();

    expect(history(), ['frieren', 'bleach', 'naruto']);
  });

  test('a search made before the stored history loaded keeps it', () async {
    SharedPreferences.setMockInitialValues({
      _key: ['frieren', 'naruto'],
    });
    container = open();

    await notifier().add('bleach');

    expect(history(), ['bleach', 'frieren', 'naruto']);
    expect(await stored(), ['bleach', 'frieren', 'naruto']);
  });

  test(
    'tidies a stored list that is too long, repeated or too short',
    () async {
      SharedPreferences.setMockInitialValues({
        _key: [
          'Naruto',
          'naruto',
          'f',
          ' ',
          for (var i = 1; i <= 12; i++) 'query $i',
        ],
      });
      container = open();
      await loaded();

      expect(history(), hasLength(10));
      expect(history().first, 'Naruto');
      expect(history().where((q) => q.toLowerCase() == 'naruto'), hasLength(1));
      expect(history(), isNot(contains('f')));
    },
  );
}
