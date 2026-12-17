import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:mamiro/core/alarm_plan.dart';
import 'package:mamiro/core/app_settings.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/services/alarm_background.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/services/local_alarm_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const access = MethodChannel('mamiro/alarm_access');
  const notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final scheduled = <Map<Object?, Object?>>[];
  final cancelled = <Object?>[];
  final fireAt = DateTime(2099, 1, 2, 8, 5, 15);

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    scheduled.clear();
    cancelled.clear();
    messenger.setMockMethodCallHandler(notifications, (call) async {
      switch (call.method) {
        case 'initialize':
        case 'canScheduleExactNotifications':
          return true;
        case 'getNotificationAppLaunchDetails':
          return {
            'notificationLaunchedApp': true,
            'notificationResponse': {
              'notificationResponseType': 0,
              'payload': testAlarmSlotKey,
            },
          };
        case 'getActiveNotifications':
        case 'pendingNotificationRequests':
          return <Object?>[];
        case 'zonedSchedule':
          final args = call.arguments as Map<Object?, Object?>;
          scheduled.add(args['platformSpecifics']! as Map<Object?, Object?>);
        case 'cancel':
          cancelled.add(call.arguments);
        default:
          fail('Unexpected call ${call.method}');
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(notifications, null));

  test('calendar requests keep their identity, action and next repeat after dismissal', () async {
    final requests = <Map<Object?, Object?>>[];
    final dismissed = <int>[];
    final gateway = await LocalAlarmGateway.create(
      onResponse: (_) {},
      onBackgroundResponse: onAlarmBackgroundResponse,
      readZone: () async => tz.UTC,
    );
    messenger.setMockMethodCallHandler(access, (call) async {
      expect(call.method, 'dismissDelivered');
      dismissed.addAll((call.arguments! as List<Object?>).cast<int>());
      return null;
    });
    var active = false;
    messenger.setMockMethodCallHandler(notifications, (call) async {
      switch (call.method) {
        case 'canScheduleExactNotifications':
          return true;
        case 'getActiveNotifications':
          return <Object?>[
            if (active) {'id': requests.first['id']},
          ];
        case 'pendingNotificationRequests':
          return requests;
        case 'zonedSchedule':
          requests.add(call.arguments! as Map<Object?, Object?>);
        default:
          fail('Unexpected call ${call.method}');
      }
      return null;
    });
    AlarmPlan plan(DateTime now) => planAlarms(
      medications: [
        const Medication.sample().copyWith(timesMinutes: [480], daysOfWeek: []),
        const Medication.sample().copyWith(
          timesMinutes: [540],
          daysOfWeek: [DateTime.monday],
        ),
      ],
      events: const [],
      now: now,
    );
    await gateway.apply(plan(DateTime(2099, 1, 2, 7)), AppSettings.defaults);
    expect(requests, hasLength(2));
    expect(
      requests.first['matchDateTimeComponents'],
      DateTimeComponents.time.index,
    );
    expect(
      requests.last['matchDateTimeComponents'],
      DateTimeComponents.dayOfWeekAndTime.index,
    );
    expect(
      requests.first['platformSpecifics'],
      isNot(containsPair('when', isNotNull)),
    );
    final response = decodeAlarmResponse(
      NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotificationAction,
        payload: requests.first['payload']! as String,
        actionId: 'take',
      ),
    );
    expect(
      SlotRef.parse(
        response!.slotKey,
        now: DateTime(2099, 2, 17, 8, 5),
      )?.scheduledAt,
      DateTime(2099, 2, 17, 8),
    );
    active = true;
    await gateway.dismissDelivered();
    expect(dismissed, [requests.first['id']]);
    active = false;
    await gateway.apply(
      plan(DateTime(2099, 2, 17, 8, 5)),
      AppSettings.defaults,
    );
    expect(requests, hasLength(2));
  });

  test('iOS keeps daily requests in the device zone and dates the renewal only once', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    IOSFlutterLocalNotificationsPlugin.registerWith();
    final requests = <Map<Object?, Object?>>[];
    messenger
      ..setMockMethodCallHandler(
        const MethodChannel('flutter_timezone'),
        (call) async => 'America/Lima',
      )
      ..setMockMethodCallHandler(notifications, (call) async {
        switch (call.method) {
          case 'initialize':
            return true;
          case 'getActiveNotifications':
          case 'pendingNotificationRequests':
            return <Object?>[];
          case 'zonedSchedule':
            requests.add(call.arguments! as Map<Object?, Object?>);
          default:
            fail('Unexpected call ${call.method}');
        }
        return null;
      });
    final gateway = await LocalAlarmGateway.create(
      onResponse: (_) {},
      onBackgroundResponse: onAlarmBackgroundResponse,
    );
    final plan = planAlarms(
      medications: [
        const Medication.sample().copyWith(
          timesMinutes: [480, 540],
          daysOfWeek: [],
        ),
      ],
      events: const [],
      now: DateTime(2099, 1, 2, 7),
      limit: 1,
    );
    await gateway.apply(plan, AppSettings.defaults);
    expect(gateway.scheduleCapacity, 60);
    expect(requests, hasLength(2));
    expect(requests.first['timeZoneName'], 'America/Lima');
    expect(
      requests.first['matchDateTimeComponents'],
      DateTimeComponents.time.index,
    );
    expect(requests.last['matchDateTimeComponents'], isNull);
    expect(requests.last['id'], isNot(requests.first['id']));
    expect(
      decodeAlarmResponse(
        NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: requests.last['payload']! as String,
        ),
      ),
      isNull,
    );
  });

  test('an expired one-off cannot block a subsequent recurring reminder', () async {
    final gateway = await LocalAlarmGateway.create(
      onResponse: (_) {},
      onBackgroundResponse: onAlarmBackgroundResponse,
      readZone: () async => tz.UTC,
    );
    final expired = DateTime(2001);
    final stale = PlannedAlarm(
      slot: DoseSlot(
        medication: const Medication.sample(),
        scheduledAt: expired,
        status: SlotStatus.snoozed,
      ),
      fireAt: expired,
    );
    final future = planAlarms(
      medications: [
        const Medication.sample().copyWith(timesMinutes: [480], daysOfWeek: []),
      ],
      events: const [],
      now: DateTime(2099, 1, 2, 7),
    );
    await gateway.apply(
      AlarmPlan(
        upcoming: [stale, ...future.upcoming],
        ringingSlotKeys: const {},
      ),
      AppSettings.defaults,
    );
    expect(scheduled, hasLength(1));
    expect(
      scheduled.single['groupKey'],
      'mamiro.dose.${alarmNotificationId(future.upcoming.single.deliveryKey)}',
    );
  });

  test(
    'personal notes never reach the OS and visible edits still update alerts',
    () async {
      final requests = <Map<Object?, Object?>>[];
      messenger.setMockMethodCallHandler(notifications, (call) async {
        switch (call.method) {
          case 'initialize':
          case 'canScheduleExactNotifications':
            return true;
          case 'getActiveNotifications':
            return <Object?>[];
          case 'pendingNotificationRequests':
            return [if (requests.isNotEmpty) requests.last];
          case 'zonedSchedule':
            requests.add(call.arguments! as Map<Object?, Object?>);
          default:
            fail('Unexpected call ${call.method}');
        }
        return null;
      });
      final gateway = await LocalAlarmGateway.create(
        onResponse: (_) {},
        onBackgroundResponse: onAlarmBackgroundResponse,
      );
      Future<void> schedule(Medication medication) async {
        final slot = DoseSlot(
          medication: medication,
          scheduledAt: fireAt,
          status: SlotStatus.later,
        );
        await gateway.apply(
          AlarmPlan(
            upcoming: [PlannedAlarm(slot: slot, fireAt: fireAt)],
            ringingSlotKeys: const {},
          ),
          AppSettings.defaults,
        );
      }

      final med = const Medication.sample().copyWith(
        name: 'Example medicine',
        dosage: '2 units',
        notes: 'confidential note',
      );
      await schedule(med);
      final request = requests.single;
      expect(request.toString(), isNot(contains(med.notes)));
      expect(request['payload'], isNot(contains(med.name)));
      expect(request['payload'], isNot(contains(med.dosage)));
      expect(request['title'], contains(med.name));
      expect(request['body'], contains(med.dosage));
      expect(
        request['platformSpecifics'],
        containsPair('visibility', NotificationVisibility.private.index),
      );
      await schedule(med.copyWith(notes: 'other confidential note'));
      expect(requests, hasLength(1));
      await schedule(med.copyWith(name: 'Edited medicine'));
      expect(requests, hasLength(2));
      expect(requests.last['title'], contains('Edited medicine'));
    },
  );

  test(
    'test launch is buffered and test has no dose actions or looping sound',
    () async {
      final gateway = await LocalAlarmGateway.create(
        onResponse: (_) => fail('Test must not log a dose'),
        readLaunch: true,
        onBackgroundResponse: onAlarmBackgroundResponse,
      );
      await gateway.testAlarmOpens.first;
      expect(cancelled, hasLength(1));
      await gateway.scheduleTest(fireAt, AppSettings.defaults);
      final details = scheduled.single;
      expect(details['groupKey'], 'mamiro.test');
      expect(details['actions'], isNull);
      expect(details['additionalFlags'], isNull);
      expect(details['timeoutAfter'], testAlarmDuration.inMilliseconds);
      expect(details['fullScreenIntent'], isTrue);
    },
  );

  test(
    'a format or language change replaces an otherwise identical alert',
    () async {
      var formats = Formats(
        lookupAppLocalizations(const Locale('en')),
        use24h: false,
      );
      final gateway = await LocalAlarmGateway.create(
        readFormats: () => formats,
        onResponse: (_) {},
        onBackgroundResponse: onAlarmBackgroundResponse,
      );
      final slot = DoseSlot(
        medication: const Medication.sample(),
        scheduledAt: fireAt,
        status: SlotStatus.later,
      );
      final plan = AlarmPlan(
        upcoming: [PlannedAlarm(slot: slot, fireAt: fireAt)],
        ringingSlotKeys: const {},
      );
      final requests = <Map<Object?, Object?>>[];
      messenger.setMockMethodCallHandler(notifications, (call) async {
        switch (call.method) {
          case 'canScheduleExactNotifications':
            return true;
          case 'getActiveNotifications':
            return <Object?>[];
          case 'pendingNotificationRequests':
            return [if (requests.isNotEmpty) requests.last];
          case 'zonedSchedule':
            requests.add(call.arguments! as Map<Object?, Object?>);
          default:
            fail('Unexpected call ${call.method}');
        }
        return null;
      });
      await gateway.apply(plan, AppSettings.defaults);
      expect(requests.single['body'], contains(formats.clock(fireAt)));
      await gateway.apply(plan, AppSettings.defaults);
      expect(requests, hasLength(1));

      formats = Formats(formats.l10n, use24h: true);
      await gateway.apply(plan, AppSettings.defaults);
      expect(requests, hasLength(2));
      expect(requests.last['body'], contains('08:05'));
      formats = Formats(
        lookupAppLocalizations(const Locale('es')),
        use24h: true,
      );
      await gateway.apply(plan, AppSettings.defaults);
      expect(requests, hasLength(3));
      expect(
        requests.last['title'],
        formats.l10n.alarmNotificationTitle(slot.medication.name),
      );
    },
  );

  test(
    'a snooze alerts at its new instant with the original deadline',
    () async {
      final gateway = await LocalAlarmGateway.create(
        onResponse: (_) {},
        onBackgroundResponse: onAlarmBackgroundResponse,
      );
      final alarm = PlannedAlarm(
        slot: DoseSlot(
          medication: const Medication.sample(),
          scheduledAt: DateTime(2099, 1, 2, 8),
          status: SlotStatus.snoozed,
          snoozeUntil: fireAt,
        ),
        fireAt: fireAt,
      );
      await gateway.apply(
        AlarmPlan(upcoming: [alarm], ringingSlotKeys: const {}),
        AppSettings.defaults,
      );
      final details = scheduled.single;
      expect(details['when'], fireAt.millisecondsSinceEpoch);
      expect(
        details['groupKey'],
        'mamiro.dose.${alarmNotificationId(alarm.slotKey)}',
      );
      expect(details['actions'], hasLength(3));
      expect(details['fullScreenIntent'], isTrue);
      expect(
        details['timeoutAfter'],
        alarm.silenceAt.difference(fireAt).inMilliseconds,
      );
    },
  );
  test(
    'a dismissal never cancels an alarm that a later sync rescheduled',
    () async {
      final gateway = await LocalAlarmGateway.create(
        onResponse: (_) {},
        onBackgroundResponse: onAlarmBackgroundResponse,
      );
      final alarm = PlannedAlarm(
        slot: DoseSlot(
          medication: const Medication.sample(),
          scheduledAt: DateTime(2099, 1, 2, 8),
          status: SlotStatus.snoozed,
          snoozeUntil: fireAt,
        ),
        fireAt: fireAt,
      );
      final id = alarmNotificationId(alarm.slotKey);
      // The first ring is still on screen when the dose is snoozed.
      final active = {id};
      final pending = <int>{};
      final slowCancel = Completer<void>();
      messenger.setMockMethodCallHandler(access, (call) async {
        expect(call.method, 'dismissDelivered');
        await slowCancel.future;
        active.removeAll(call.arguments! as List<Object?>);
        return null;
      });
      messenger.setMockMethodCallHandler(notifications, (call) async {
        final args = call.arguments;
        switch (call.method) {
          case 'canScheduleExactNotifications':
            return true;
          case 'getActiveNotifications':
            return [
              for (final id in active) {'id': id},
            ];
          case 'pendingNotificationRequests':
            return [
              for (final id in pending) {'id': id, 'payload': null},
            ];
          case 'zonedSchedule':
            pending.add((args as Map<Object?, Object?>)['id']! as int);
          case 'cancel':
            final id = (args as Map<Object?, Object?>)['id'];
            active.remove(id);
            pending.remove(id);
          default:
            fail('Unexpected call ${call.method}');
        }
        return null;
      });

      final dismissal = gateway.dismissDelivered();
      final sync = gateway.apply(
        AlarmPlan(upcoming: [alarm], ringingSlotKeys: const {}),
        AppSettings.defaults,
      );
      await pumpEventQueue();
      slowCancel.complete();
      await Future.wait([dismissal, sync]);

      expect(active, isEmpty);
      expect(pending, {id});
    },
  );
}
