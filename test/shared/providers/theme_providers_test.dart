import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/shared/providers/theme_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ProviderContainer> start([
    Map<String, Object> stored = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(stored);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(themeModeProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return container;
  }

  Future<String?> saved() async =>
      (await SharedPreferences.getInstance()).getString('theme_mode');

  ThemeMode mode(ProviderContainer c) => c.read(themeModeProvider);
  ThemeModeNotifier notifier(ProviderContainer c) =>
      c.read(themeModeProvider.notifier);

  test('starts dark on a fresh install', () async {
    final c = await start();

    expect(mode(c), ThemeMode.dark);
    expect(await saved(), isNull);
  });

  test('restores a saved light theme', () async {
    final c = await start({'theme_mode': 'light'});

    expect(mode(c), ThemeMode.light);
  });

  test('restores a saved dark theme', () async {
    final c = await start({'theme_mode': 'dark'});

    expect(mode(c), ThemeMode.dark);
  });

  test('ignores a corrupted saved value', () async {
    final c = await start({'theme_mode': 'purple'});

    expect(mode(c), ThemeMode.dark);
  });

  test(
    'toggle flips between dark and light and persists each choice',
    () async {
      final c = await start();

      notifier(c).toggle();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(mode(c), ThemeMode.light);
      expect(await saved(), 'light');

      notifier(c).toggle();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(mode(c), ThemeMode.dark);
      expect(await saved(), 'dark');
    },
  );

  test('setThemeMode applies immediately and persists the name', () async {
    final c = await start();

    notifier(c).setThemeMode(ThemeMode.light);
    expect(mode(c), ThemeMode.light);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(await saved(), 'light');
  });

  group('accent', () {
    Future<ProviderContainer> startAccent([
      Map<String, Object> stored = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(stored);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(accentProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return container;
    }

    Future<String?> savedAccent() async =>
        (await SharedPreferences.getInstance()).getString('accent');

    AccentPreset accent(ProviderContainer c) => c.read(accentProvider);

    test('starts on Sky on a fresh install and stores nothing', () async {
      final c = await startAccent();

      expect(accent(c), AccentPreset.sky);
      expect(await savedAccent(), isNull);
    });

    test('restores every saved accent', () async {
      for (final preset in AccentPreset.values) {
        final c = await startAccent({'accent': preset.name});

        expect(accent(c), preset, reason: preset.name);
      }
    });

    test('falls back to Sky for a value it does not know', () async {
      for (final unknown in ['purple', '', 'Rose', 'ROSE', '2']) {
        final c = await startAccent({'accent': unknown});

        expect(accent(c), AccentPreset.sky, reason: '"$unknown"');
      }
    });

    test('falls back to Sky when the stored value is not a string', () async {
      final c = await startAccent({'accent': 3});

      expect(accent(c), AccentPreset.sky);
    });

    test('setAccent applies immediately and persists the name', () async {
      final c = await startAccent();

      c.read(accentProvider.notifier).setAccent(AccentPreset.apricot);
      expect(accent(c), AccentPreset.apricot);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(await savedAccent(), 'apricot');
    });

    test('a choice survives a restart', () async {
      final first = await startAccent();
      first.read(accentProvider.notifier).setAccent(AccentPreset.sage);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final second = ProviderContainer();
      addTearDown(second.dispose);
      second.listen(accentProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(accent(second), AccentPreset.sage);
    });

    test(
      'choosing Sky again stores it and leaves the theme mode alone',
      () async {
        final c = await startAccent({'theme_mode': 'light', 'accent': 'rose'});
        c.listen(themeModeProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 20));

        c.read(accentProvider.notifier).setAccent(AccentPreset.sky);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(accent(c), AccentPreset.sky);
        expect(await savedAccent(), 'sky');
        expect(mode(c), ThemeMode.light);
        expect(await saved(), 'light');
      },
    );
  });

  group('pure black', () {
    Future<ProviderContainer> startAmoled([
      Map<String, Object> stored = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(stored);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(amoledProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return container;
    }

    Future<bool?> savedAmoled() async =>
        (await SharedPreferences.getInstance()).getBool('amoled');

    bool amoled(ProviderContainer c) => c.read(amoledProvider);

    test('is off on a fresh install and stores nothing', () async {
      final c = await startAmoled();

      expect(amoled(c), isFalse);
      expect(await savedAmoled(), isNull);
    });

    test('restores a saved on and a saved off', () async {
      expect(amoled(await startAmoled({'amoled': true})), isTrue);
      expect(amoled(await startAmoled({'amoled': false})), isFalse);
    });

    test('stays off for a value that is not a boolean', () async {
      for (final unknown in <Object>['true', 'on', 1, '']) {
        final c = await startAmoled({'amoled': unknown});

        expect(amoled(c), isFalse, reason: '"$unknown"');
      }
    });

    test('setAmoled applies immediately and persists the value', () async {
      final c = await startAmoled();

      c.read(amoledProvider.notifier).setAmoled(value: true);
      expect(amoled(c), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await savedAmoled(), isTrue);

      c.read(amoledProvider.notifier).setAmoled(value: false);
      expect(amoled(c), isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await savedAmoled(), isFalse);
    });

    test('a choice survives a restart', () async {
      final first = await startAmoled();
      first.read(amoledProvider.notifier).setAmoled(value: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final second = ProviderContainer();
      addTearDown(second.dispose);
      second.listen(amoledProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(amoled(second), isTrue);
    });

    test('leaves the theme mode and the accent alone', () async {
      final c = await startAmoled({'theme_mode': 'light', 'accent': 'rose'});
      c
        ..listen(themeModeProvider, (_, _) {})
        ..listen(accentProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      c.read(amoledProvider.notifier).setAmoled(value: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(amoled(c), isTrue);
      expect(mode(c), ThemeMode.light);
      expect(c.read(accentProvider), AccentPreset.rose);
      expect(await saved(), 'light');
      expect(
        (await SharedPreferences.getInstance()).getString('accent'),
        'rose',
      );
    });
  });
}
