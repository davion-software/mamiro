import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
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
      var cancels = 0;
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
            // The dismissal's cancel reaches the OS late.
            if (cancels++ == 0) await slowCancel.future;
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
