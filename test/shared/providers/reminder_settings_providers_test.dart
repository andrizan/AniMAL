import 'package:animal/shared/providers/reminder_settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  Future<ReminderSettings> load([Map<String, Object> stored = const {}]) async {
    SharedPreferences.setMockInitialValues(stored);
    container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(reminderSettingsProvider.notifier).ready;
    final settings = container.read(reminderSettingsProvider);
    return settings;
  }

  ReminderSettingsNotifier notifier() =>
      container.read(reminderSettingsProvider.notifier);

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  group('lead time', () {
    test('is fifteen minutes by default', () async {
      expect((await load()).leadMinutes, 15);
    });

    test('offers five, fifteen, thirty and sixty minutes', () {
      expect(ReminderSettings.leadOptions, [5, 15, 30, 60]);
    });

    test('restores each stored choice', () async {
      for (final minutes in ReminderSettings.leadOptions) {
        expect(
          (await load({'reminder_lead_minutes': minutes})).leadMinutes,
          minutes,
        );
      }
    });

    test('falls back to fifteen for a value that is not offered', () async {
      expect((await load({'reminder_lead_minutes': 20})).leadMinutes, 15);
      expect((await load({'reminder_lead_minutes': 0})).leadMinutes, 15);
      expect((await load({'reminder_lead_minutes': -5})).leadMinutes, 15);
    });

    test('falls back to fifteen for a value of the wrong type', () async {
      expect((await load({'reminder_lead_minutes': '30'})).leadMinutes, 15);
      expect((await load({'reminder_lead_minutes': true})).leadMinutes, 15);
    });

    test('a bad lead time does not lose the other setting', () async {
      final settings = await load({
        'reminder_lead_minutes': 'soon',
        'reminders_follow_watching': true,
      });

      expect(settings.leadMinutes, 15);
      expect(settings.followWatching, isTrue);
    });

    test('a choice is kept in SharedPreferences', () async {
      await load();

      await notifier().setLeadMinutes(30);

      expect(container.read(reminderSettingsProvider).leadMinutes, 30);
      expect((await prefs()).getInt('reminder_lead_minutes'), 30);
    });

    test('a value that is not offered is ignored', () async {
      await load({'reminder_lead_minutes': 60});

      await notifier().setLeadMinutes(20);

      expect(container.read(reminderSettingsProvider).leadMinutes, 60);
      expect((await prefs()).getInt('reminder_lead_minutes'), 60);
    });

    test('a choice survives a restart', () async {
      await load();
      await notifier().setLeadMinutes(5);
      container.dispose();

      container = ProviderContainer();
      addTearDown(container.dispose);
      await notifier().ready;

      expect(container.read(reminderSettingsProvider).leadMinutes, 5);
    });
  });

  group('follow what I am watching', () {
    test('is off by default', () async {
      expect((await load()).followWatching, isFalse);
    });

    test('restores the stored choice', () async {
      expect(
        (await load({'reminders_follow_watching': true})).followWatching,
        isTrue,
      );
      expect(
        (await load({'reminders_follow_watching': false})).followWatching,
        isFalse,
      );
    });

    test('a value of the wrong type counts as off', () async {
      expect(
        (await load({'reminders_follow_watching': 'yes'})).followWatching,
        isFalse,
      );
    });

    test('a choice is kept in SharedPreferences', () async {
      await load();

      await notifier().setFollowWatching(value: true);

      expect(container.read(reminderSettingsProvider).followWatching, isTrue);
      expect((await prefs()).getBool('reminders_follow_watching'), isTrue);

      await notifier().setFollowWatching(value: false);

      expect(container.read(reminderSettingsProvider).followWatching, isFalse);
      expect((await prefs()).getBool('reminders_follow_watching'), isFalse);
    });

    test('turning it on leaves the lead time alone', () async {
      await load({'reminder_lead_minutes': 30});

      await notifier().setFollowWatching(value: true);

      expect(container.read(reminderSettingsProvider).leadMinutes, 30);
    });
  });
}
