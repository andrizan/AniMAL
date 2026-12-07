import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');
const _prefsKey = 'anime_notification_ids';

class _Native {
  bool permissionGranted = true;
  bool notificationsEnabled = true;
  bool failSchedule = false;
  bool? canScheduleExact = true;
  bool failPending = false;
  bool failCancel = false;
  Object? darwinPermission = true;
  Map<String, Object?>? launchDetails;
  List<int> pending = [];
  final payloads = <int, String>{};
  final bodies = <int, String>{};
  final calls = <MethodCall>[];

  Iterable<MethodCall> of(String method) =>
      calls.where((c) => c.method == method);

  Future<Object?> handle(MethodCall call) async {
    calls.add(call);
    switch (call.method) {
      case 'initialize':
        return true;
      case 'getNotificationAppLaunchDetails':
        return launchDetails;
      case 'requestNotificationsPermission':
        return permissionGranted;
      case 'areNotificationsEnabled':
        return notificationsEnabled;
      case 'requestPermissions':
        return darwinPermission;
      case 'canScheduleExactNotifications':
        return canScheduleExact;
      case 'zonedSchedule':
        if (failSchedule) {
          throw PlatformException(code: 'exact_alarms_not_permitted');
        }
        return null;
      case 'cancel':
        if (failCancel) throw PlatformException(code: 'cancel_failed');
        return null;
      case 'pendingNotificationRequests':
        if (failPending) throw PlatformException(code: 'pending_failed');
        return [
          for (final id in pending)
            {
              'id': id,
              'title': 't',
              'body': bodies[id] ?? 'b',
              'payload': payloads[id],
            },
        ];
      default:
        return null;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Native native;
  late AnimeNotificationService service;

  setUpAll(() {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  setUp(() {
    native = _Native();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, native.handle);
    service = AnimeNotificationService(logger: Logger(level: Level.off));
  });

  tearDown(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  Future<ScheduleResult> schedule({
    int animeId = 5,
    int episode = 3,
    bool follow = true,
    int leadMinutes = 15,
    Duration airsIn = const Duration(hours: 2),
  }) => service.scheduleAnimeNotification(
    animeId: animeId,
    title: 'Frieren',
    episode: episode,
    airingAt: DateTime.now().add(airsIn),
    follow: follow,
    leadMinutes: leadMinutes,
  );

  String? scheduleMode() {
    final args = native.of('zonedSchedule').single.arguments as Map;
    return (args['platformSpecifics'] as Map)['scheduleMode'] as String?;
  }

  Future<List<String>?> storedIds() async =>
      (await SharedPreferences.getInstance()).getStringList(_prefsKey);

  group('scheduleAnimeNotification', () {
    test('is exact so Doze cannot hold the reminder back', () async {
      await schedule();

      expect(scheduleMode(), 'exactAllowWhileIdle');
    });

    test(
      'falls back to an inexact alarm when exact alarms are not allowed',
      () async {
        native.canScheduleExact = false;

        expect(await schedule(), ScheduleResult.scheduled);

        expect(scheduleMode(), 'inexactAllowWhileIdle');
      },
    );

    test(
      'falls back to an inexact alarm when the platform cannot say',
      () async {
        native.canScheduleExact = null;

        expect(await schedule(), ScheduleResult.scheduled);

        expect(scheduleMode(), 'inexactAllowWhileIdle');
      },
    );

    test('schedules a reminder and remembers the anime', () async {
      expect(await schedule(), ScheduleResult.scheduled);

      final call = native.of('zonedSchedule').single;
      final args = call.arguments as Map<Object?, Object?>;
      expect(args['id'], AnimeNotificationService.reminderId(5, 3));
      expect(args['payload'], '5');
      expect(args['title'], 'Episode 3 Airing Soon');
      expect(args['body'], contains('Frieren'));
      expect(service.notificationIds, {5});
      expect(await storedIds(), ['5']);
    });

    test('reminds fifteen minutes before airing, in the device zone', () async {
      final airingAt = DateTime.utc(2035, 1, 1, 12);

      final result = await service.scheduleAnimeNotification(
        animeId: 5,
        title: 'Frieren',
        episode: 3,
        airingAt: airingAt,
      );

      expect(result, ScheduleResult.scheduled);
      final args = native.of('zonedSchedule').single.arguments as Map;
      expect(args['scheduledDateTime'], '2035-01-01T18:45:00');
      expect(args['timeZoneName'], 'Asia/Jakarta');
    });

    test('is too late when the reminder time has already passed', () async {
      expect(
        await schedule(airsIn: const Duration(minutes: 10)),
        ScheduleResult.tooLate,
      );
      expect(
        await schedule(airsIn: const Duration(hours: -1)),
        ScheduleResult.tooLate,
      );

      expect(native.of('zonedSchedule'), isEmpty);
      expect(service.notificationIds, isEmpty);
    });

    test('the lead time is exactly fifteen minutes', () async {
      expect(
        await schedule(airsIn: const Duration(minutes: 16)),
        ScheduleResult.scheduled,
      );
      expect(
        await schedule(airsIn: const Duration(minutes: 14), animeId: 6),
        ScheduleResult.tooLate,
      );
    });

    test('reminds a chosen number of minutes before airing', () async {
      final airingAt = DateTime.utc(2035, 1, 1, 12);

      for (final (lead, time) in [
        (5, '18:55:00'),
        (15, '18:45:00'),
        (30, '18:30:00'),
        (60, '18:00:00'),
      ]) {
        native.calls.clear();

        final result = await service.scheduleAnimeNotification(
          animeId: 5,
          title: 'Frieren',
          episode: 3,
          airingAt: airingAt,
          leadMinutes: lead,
        );

        expect(result, ScheduleResult.scheduled);
        final args = native.of('zonedSchedule').single.arguments as Map;
        expect(args['scheduledDateTime'], '2035-01-01T$time');
        expect(args['body'], 'Frieren - Episode 3 starts in $lead minutes!');
      }
    });

    test('names the lead time in the notification', () async {
      await schedule(leadMinutes: 30);
      await schedule(episode: 4);

      final bodies = [
        for (final call in native.of('zonedSchedule'))
          (call.arguments as Map)['body'],
      ];
      expect(bodies, [
        'Frieren - Episode 3 starts in 30 minutes!',
        'Frieren - Episode 4 starts in 15 minutes!',
      ]);
    });

    test('is too late once the chosen lead time has passed', () async {
      for (final lead in [5, 15, 30, 60]) {
        expect(
          await schedule(
            animeId: lead,
            leadMinutes: lead,
            airsIn: Duration(minutes: lead + 1),
          ),
          ScheduleResult.scheduled,
        );
        expect(
          await schedule(
            animeId: 100 + lead,
            leadMinutes: lead,
            airsIn: Duration(minutes: lead - 1),
          ),
          ScheduleResult.tooLate,
        );
      }

      expect(native.of('zonedSchedule'), hasLength(4));
      expect(service.notificationIds, {5, 15, 30, 60});
    });

    test('replaces the pending reminder when the lead time changes', () async {
      final airingAt = DateTime.now().add(const Duration(hours: 3));

      for (final lead in [15, 60]) {
        await service.scheduleAnimeNotification(
          animeId: 5,
          title: 'Frieren',
          episode: 3,
          airingAt: airingAt,
          leadMinutes: lead,
        );
      }

      final ids = {
        for (final call in native.of('zonedSchedule'))
          (call.arguments as Map)['id'],
      };
      expect(ids, {AnimeNotificationService.reminderId(5, 3)});
      expect(native.of('zonedSchedule'), hasLength(2));
    });

    test('asks for permission once and reports a refusal', () async {
      native.permissionGranted = false;

      expect(await schedule(), ScheduleResult.permissionDenied);

      expect(native.of('requestNotificationsPermission'), hasLength(1));
      expect(native.of('zonedSchedule'), isEmpty);
      expect(service.permissionGranted, isFalse);
    });

    test('does not ask again once permission is granted', () async {
      await schedule();
      await schedule(animeId: 6);

      expect(native.of('requestNotificationsPermission'), hasLength(1));
      expect(service.permissionGranted, isTrue);
    });

    test('reports a platform failure without remembering the anime', () async {
      native.failSchedule = true;

      expect(await schedule(), ScheduleResult.failed);

      expect(service.notificationIds, isEmpty);
      expect(await storedIds(), isNull);
    });
  });

  group('following an anime', () {
    int id(int animeId, int episode) =>
        AnimeNotificationService.reminderId(animeId, episode);

    test('every episode gets its own reminder id', () async {
      await schedule();
      await schedule(episode: 4);

      final ids = native
          .of('zonedSchedule')
          .map((c) => (c.arguments as Map)['id'])
          .toList();
      expect(ids, [id(5, 3), id(5, 4)]);
      expect(id(5, 3), isNot(id(6, 3)));
      expect(id(5, 3), isNot(id(5, 4)));
    });

    test('the user schedules and follows, a sync schedules without', () async {
      await schedule();
      await schedule(animeId: 6, follow: false);

      expect(service.followedAnime, {5: 'Frieren'});
      expect(service.notificationIds, {5, 6});
    });

    test('remembers who is followed across launches', () async {
      await schedule();
      final restarted = AnimeNotificationService(
        logger: Logger(level: Level.off),
      );

      await restarted.initialize();

      expect(restarted.followedAnime, {5: 'Frieren'});
      expect(restarted.notificationIds, {5});
    });

    test('ignores a corrupted follow list', () async {
      SharedPreferences.setMockInitialValues({
        'anime_reminder_follow': 'not json',
      });

      await service.initialize();

      expect(service.followedAnime, isEmpty);
    });

    test('is still scheduled with nothing pending while followed', () async {
      await schedule();
      native.pending = [];

      expect(await service.isNotificationScheduled(5), isTrue);
    });

    test('cancelling every episode stops following', () async {
      await schedule();
      await schedule(animeId: 6);
      native
        ..pending = [id(5, 3), id(5, 4), id(6, 3)]
        ..payloads.addAll({id(5, 3): '5', id(5, 4): '5', id(6, 3): '6'});

      await service.cancelNotification(5);

      final cancelled = native
          .of('cancel')
          .map((c) => (c.arguments as Map)['id'])
          .toSet();
      expect(cancelled, containsAll([id(5, 3), id(5, 4)]));
      expect(cancelled, isNot(contains(id(6, 3))));
      expect(service.followedAnime, {6: 'Frieren'});
      expect(service.notificationIds, {6});
    });

    test(
      'keeps the wanted episodes and drops the rest, old ones included',
      () async {
        await schedule();
        native
          ..pending = [5, id(5, 3), id(5, 4), id(5, 9), id(6, 1)]
          ..payloads.addAll({
            id(5, 3): '5',
            id(5, 4): '5',
            id(5, 9): '5',
            id(6, 1): '6',
          });

        await service.cancelOtherEpisodes(5, episodes: {3, 4});

        final cancelled = native
            .of('cancel')
            .map((c) => (c.arguments as Map)['id'])
            .toSet();
        expect(cancelled, {5, id(5, 9)});
        expect(service.followedAnime, {5: 'Frieren'});
      },
    );

    test(
      'with no episode left it keeps following but nothing is pending',
      () async {
        await schedule();
        native
          ..pending = [id(5, 3)]
          ..payloads[id(5, 3)] = '5';

        await service.cancelOtherEpisodes(5, episodes: {});

        expect(
          native.of('cancel').map((c) => (c.arguments as Map)['id']),
          contains(id(5, 3)),
        );
        expect(service.followedAnime, {5: 'Frieren'});
        expect(await storedIds(), isEmpty);
      },
    );
  });

  group('automatic reminders', () {
    int id(int animeId, int episode) =>
        AnimeNotificationService.reminderId(animeId, episode);

    Future<AnimeNotificationService> relaunch() async {
      final restarted = AnimeNotificationService(
        logger: Logger(level: Level.off),
      );
      await restarted.initialize();
      return restarted;
    }

    test('a reminder scheduled without following is automatic', () async {
      await schedule(animeId: 6, follow: false);

      expect(service.automaticAnime, {6});
      expect(service.followedAnime, isEmpty);
      expect(service.notificationIds, {6});
    });

    test('a followed anime is never automatic', () async {
      await schedule();
      await schedule(episode: 4, follow: false);

      expect(service.automaticAnime, isEmpty);
      expect(service.followedAnime, {5: 'Frieren'});
    });

    test('following an automatic anime makes it one of the followed', () async {
      await schedule(animeId: 6, follow: false);
      await service.optOutOfAutomatic(6);

      await schedule(animeId: 6);

      expect(service.automaticAnime, isEmpty);
      expect(service.optedOutAnime, isEmpty);
      expect(service.followedAnime, {6: 'Frieren'});
    });

    test('are remembered across launches', () async {
      await schedule(animeId: 6, follow: false);
      await service.optOutOfAutomatic(7);
      native
        ..pending = [id(6, 3)]
        ..payloads[id(6, 3)] = '6';

      final restarted = await relaunch();

      expect(restarted.automaticAnime, {6});
      expect(restarted.optedOutAnime, {7});
    });

    test('a launch forgets the ones whose reminders have all fired', () async {
      await schedule(animeId: 6, follow: false);
      await schedule(animeId: 7, follow: false);
      native
        ..pending = [id(7, 3)]
        ..payloads[id(7, 3)] = '7';

      final restarted = await relaunch();

      expect(restarted.automaticAnime, {7});
    });

    test('ignore corrupted stored lists', () async {
      SharedPreferences.setMockInitialValues({
        'anime_reminder_auto': ['6', 'abc'],
        'anime_reminder_opt_out': ['7'],
      });

      await service.initialize();

      expect(service.automaticAnime, isEmpty);
      expect(service.optedOutAnime, isEmpty);
    });

    test('cancelling an anime forgets that it was automatic', () async {
      await schedule(animeId: 6, follow: false);

      await service.cancelNotification(6);

      expect(service.automaticAnime, isEmpty);
      expect(service.optedOutAnime, isEmpty);
      expect(service.notificationIds, isEmpty);
    });

    test('cancelAutomatic keeps what the user asked for', () async {
      await schedule();
      await schedule(animeId: 6, follow: false);
      await schedule(animeId: 7, follow: false);
      await service.optOutOfAutomatic(8);
      native
        ..pending = [id(5, 3), id(6, 3), id(7, 3)]
        ..payloads.addAll({id(5, 3): '5', id(6, 3): '6', id(7, 3): '7'});

      await service.cancelAutomatic();

      final cancelled = native
          .of('cancel')
          .map((c) => (c.arguments as Map)['id'])
          .toSet();
      expect(cancelled, containsAll([id(6, 3), id(7, 3)]));
      expect(cancelled, isNot(contains(id(5, 3))));
      expect(service.automaticAnime, isEmpty);
      expect(service.optedOutAnime, isEmpty);
      expect(service.followedAnime, {5: 'Frieren'});
      expect(service.notificationIds, {5});
      final restarted = await relaunch();
      expect(restarted.automaticAnime, isEmpty);
      expect(restarted.optedOutAnime, isEmpty);
    });
  });

  group('reminders from before following existed', () {
    test('are followed so they carry on after their episode', () async {
      native
        ..pending = [7, 8, 9]
        ..bodies.addAll({
          7: 'Sousou no Frieren - Episode 3 starts in 15 minutes!',
          8: 'something else',
        })
        ..bodies[9] = 'Dandadan - Episode 2 starts in 15 minutes!'
        ..payloads[9] = '9';

      await service.initialize();

      expect(service.followedAnime, {7: 'Sousou no Frieren'});
      expect(service.notificationIds, {7});
    });
  });

  group('cancelNotification', () {
    test('cancels natively and forgets the anime', () async {
      await schedule();
      final id = AnimeNotificationService.reminderId(5, 3);
      native
        ..pending = [id]
        ..payloads[id] = '5';

      await service.cancelNotification(5);

      expect(
        native.of('cancel').map((c) => (c.arguments as Map)['id']),
        containsAll([5, id]),
      );
      expect(service.notificationIds, isEmpty);
      expect(await storedIds(), isEmpty);
    });

    test('forgets the anime even if the native cancel fails', () async {
      await schedule();
      native.failCancel = true;

      await service.cancelNotification(5);

      expect(service.notificationIds, isEmpty);
    });
  });

  group('isNotificationScheduled', () {
    test('reflects what the system still has pending', () async {
      native.pending = [5];

      expect(await service.isNotificationScheduled(5), isTrue);
      expect(await service.isNotificationScheduled(6), isFalse);
    });

    test(
      'falls back to the remembered ids when the system cannot be asked',
      () async {
        await schedule();
        native.failPending = true;

        expect(await service.isNotificationScheduled(5), isTrue);
        expect(await service.isNotificationScheduled(6), isFalse);
      },
    );
  });

  group('cleanupStaleNotifications', () {
    test('drops ids whose notification already fired', () async {
      await schedule(follow: false);
      await schedule(animeId: 6, follow: false);
      await schedule(animeId: 7, follow: false);
      native
        ..pending = [AnimeNotificationService.reminderId(6, 3)]
        ..payloads[AnimeNotificationService.reminderId(6, 3)] = '6';

      await service.cleanupStaleNotifications();

      expect(service.notificationIds, {6});
      expect(await storedIds(), ['6']);
    });

    test('keeps a followed anime whose notification already fired', () async {
      await schedule();
      native.pending = [];

      await service.cleanupStaleNotifications();

      expect(service.notificationIds, {5});
      expect(service.followedAnime, {5: 'Frieren'});
    });

    test('keeps the ids when pending notifications cannot be read', () async {
      await schedule();
      native.failPending = true;

      await service.cleanupStaleNotifications();

      expect(service.notificationIds, {5});
    });
  });

  group('initialize', () {
    test('restores remembered ids that are still pending', () async {
      SharedPreferences.setMockInitialValues({
        _prefsKey: ['5', '6'],
      });
      native.pending = [6];

      await service.initialize();

      expect(service.notificationIds, {6});
    });

    test('ignores corrupted stored ids', () async {
      SharedPreferences.setMockInitialValues({
        _prefsKey: ['5', 'abc'],
      });

      await service.initialize();

      expect(service.notificationIds, isEmpty);
    });

    test('reads the notification permission from the system', () async {
      native.notificationsEnabled = false;

      await service.initialize();

      expect(service.permissionGranted, isFalse);
    });

    test('remembers which anime launched the app, once', () async {
      native.launchDetails = {
        'notificationLaunchedApp': true,
        'notificationResponse': {
          'notificationId': 42,
          'actionId': null,
          'input': null,
          'payload': null,
          'notificationResponseType': 0,
        },
      };

      await service.initialize();

      expect(service.consumeLaunchAnimeId(), 42);
      expect(service.consumeLaunchAnimeId(), isNull);
    });

    test('a launch from an episode reminder names its anime', () async {
      native.launchDetails = {
        'notificationLaunchedApp': true,
        'notificationResponse': {
          'notificationId': 5003,
          'actionId': null,
          'input': null,
          'payload': '5',
          'notificationResponseType': 0,
        },
      };

      await service.initialize();

      expect(service.consumeLaunchAnimeId(), 5);
    });

    test('has no launch anime on a normal start', () async {
      await service.initialize();

      expect(service.consumeLaunchAnimeId(), isNull);
    });
  });

  group('notification taps', () {
    Future<void> tap(Object? id, {String? payload}) =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              _channel.name,
              _channel.codec.encodeMethodCall(
                MethodCall('didReceiveNotificationResponse', {
                  'notificationId': id,
                  'actionId': null,
                  'input': null,
                  'payload': payload,
                  'notificationResponseType': 0,
                }),
              ),
              (_) {},
            );

    test('a tap is announced with the anime id', () async {
      await service.initialize();
      final taps = <int>[];
      final sub = service.onNotificationTapped.listen(taps.add);
      addTearDown(sub.cancel);

      await tap(42);
      await tap(7);
      await Future<void>.delayed(Duration.zero);

      expect(taps, [42, 7]);
    });

    test('the payload says which anime a reminder was for', () async {
      await service.initialize();
      final taps = <int>[];
      final sub = service.onNotificationTapped.listen(taps.add);
      addTearDown(sub.cancel);

      await tap(5003, payload: '5');
      await tap(42);
      await Future<void>.delayed(Duration.zero);

      expect(taps, [5, 42]);
    });

    test('a tap without a usable id is ignored', () async {
      await service.initialize();
      final taps = <int>[];
      final sub = service.onNotificationTapped.listen(taps.add);
      addTearDown(sub.cancel);

      await tap(null);
      await tap(0);
      await tap(-3);
      await Future<void>.delayed(Duration.zero);

      expect(taps, isEmpty);
    });

    test('disposing ends the stream', () async {
      final done = expectLater(service.onNotificationTapped, emitsDone);

      service.dispose();

      await done;
    });
  });

  group('permission on other platforms', () {
    test('Android treats a missing answer as granted', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) async {
            native.calls.add(call);
            return null;
          });

      expect(await service.requestPermission(), isTrue);
      expect(service.permissionGranted, isTrue);
    });

    for (final platform in <String, (TargetPlatform, void Function())>{
      'iOS': (
        TargetPlatform.iOS,
        IOSFlutterLocalNotificationsPlugin.registerWith,
      ),
      'macOS': (
        TargetPlatform.macOS,
        MacOSFlutterLocalNotificationsPlugin.registerWith,
      ),
    }.entries) {
      group(platform.key, () {
        setUp(() {
          debugDefaultTargetPlatformOverride = platform.value.$1;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          platform.value.$2();
        });

        test('asks for alerts, badges and sounds', () async {
          expect(await service.requestPermission(), isTrue);

          final args =
              native.of('requestPermissions').single.arguments
                  as Map<Object?, Object?>;
          expect(args['alert'], isTrue);
          expect(args['badge'], isTrue);
          expect(args['sound'], isTrue);
          expect(service.permissionGranted, isTrue);
        });

        test('a refusal is remembered', () async {
          native.darwinPermission = false;

          expect(await service.requestPermission(), isFalse);

          expect(service.permissionGranted, isFalse);
        });

        test('no answer counts as refused', () async {
          native.darwinPermission = null;

          expect(await service.requestPermission(), isFalse);
        });

        test('checking keeps what was last answered', () async {
          expect(await service.checkPermission(), isFalse);

          await service.requestPermission();

          expect(await service.checkPermission(), isTrue);
          expect(native.of('areNotificationsEnabled'), isEmpty);
        });

        test('scheduling asks once, then schedules', () async {
          expect(await schedule(), ScheduleResult.scheduled);

          expect(native.of('requestPermissions'), hasLength(1));
          expect(native.of('zonedSchedule'), hasLength(1));
        });

        test('scheduling stops at a refusal', () async {
          native.darwinPermission = false;

          expect(await schedule(), ScheduleResult.permissionDenied);

          expect(native.of('zonedSchedule'), isEmpty);
        });
      });
    }

    test('an unknown platform is assumed to allow notifications', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      expect(await service.requestPermission(), isTrue);
      expect(service.permissionGranted, isTrue);
    });
  });

  test('checkPermission follows the system setting', () async {
    native.notificationsEnabled = false;
    expect(await service.checkPermission(), isFalse);

    native.notificationsEnabled = true;
    expect(await service.checkPermission(), isTrue);
  });
}
