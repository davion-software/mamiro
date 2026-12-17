import 'dart:async';
import 'dart:typed_data';

import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:mamiro/core/alarm_plan.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/app_settings.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/services/alarm_time_zone.dart';
import 'package:mamiro/services/serial_queue.dart';

typedef AlarmResponseHandler = void Function(AlarmResponse response);

const _alarmAccess = MethodChannel('mamiro/alarm_access');
const _takeAction = 'take';
const _snoozeAction = 'snooze';
const _skipAction = 'skip';
const _iosCategory = 'dose_alarm';
const _payloadSeparator = '|';
const _renewalKey = 'renew-alarms';
final int _renewalId = alarmNotificationId(_renewalKey);
final int _testNotificationId = alarmNotificationId(testAlarmSlotKey);

// Notification.FLAG_INSISTENT: repeat the sound until the alarm is handled.
const _flagInsistent = 4;
final _vibrationPattern = Int64List.fromList([0, 900, 500, 900, 500, 900]);
const _alarmTone = UriAndroidNotificationSound(
  'content://settings/system/alarm_alert',
);

/// Schedules dose alarms with the OS so they ring while Mamiro is closed.
///
/// Android gets an insistent full-screen alarm notification scheduled with
/// `setAlarmClock` when exact alarms are allowed. iOS gets a time-sensitive
/// notification. Grouped alerts open Mamiro to choose the dose.
final class LocalAlarmGateway implements AlarmGateway {
  LocalAlarmGateway._(this._plugin, this._readFormats, this._readZone);

  final Future<tz.Location> Function() _readZone;

  // Leave headroom on Android devices with a 500-alarm limit.
  @override
  int get scheduleCapacity => _android == null ? maxScheduledAlarms : 450;

  final FlutterLocalNotificationsPlugin _plugin;
  final Formats Function() _readFormats;

  static Formats _systemFormats() => Formats(
    platformLocalizations(),
    use24h: PlatformDispatcher.instance.alwaysUse24HourFormat,
  );

  // Every call that cancels or schedules goes through here. A dismissal that
  // listed a delivered alarm must not cancel it after a sync has already
  // rescheduled that id, or a snooze would be lost.
  final _queue = SerialQueue('alarms.chain');

  // Buffer an initial open until the provider tree has subscribed.
  final _testOpens = StreamController<void>();

  @override
  Stream<void> get testAlarmOpens => _testOpens.stream;

  static Future<LocalAlarmGateway> create({
    required AlarmResponseHandler onResponse,
    bool readLaunch = false,
    Formats Function() readFormats = _systemFormats,
    Future<tz.Location> Function() readZone = deviceAlarmZone,
    required DidReceiveBackgroundNotificationResponseCallback
    onBackgroundResponse,
  }) async {
    final plugin = FlutterLocalNotificationsPlugin();
    final l10n = readFormats().l10n;
    final gateway = LocalAlarmGateway._(plugin, readFormats, readZone);
    void receive(NotificationResponse response) {
      final decoded = decodeAlarmResponse(response);
      if (decoded == null) return;
      if (decoded.slotKey == testAlarmSlotKey) {
        if (response.actionId == null || response.actionId!.isEmpty) {
          gateway._testOpens.add(null);
          unawaited(
            gateway._serial(
              'alarms.dismiss_test',
              () => plugin.cancel(id: _testNotificationId),
            ),
          );
        }
        return;
      }
      onResponse(decoded);
    }

    // Background isolates have no localization delegates to load these.
    await initializeDateFormatting();
    try {
      await plugin.initialize(
        settings: _initializationSettings(l10n),
        onDidReceiveNotificationResponse: receive,
        onDidReceiveBackgroundNotificationResponse: onBackgroundResponse,
      );
      if (readLaunch) {
        final launch = await plugin.getNotificationAppLaunchDetails();
        final response = launch?.notificationResponse;
        if (launch?.didNotificationLaunchApp == true && response != null) {
          receive(response);
        }
      }
    } on PlatformException catch (error, stack) {
      logUnexpected('mamiro.alarms', 'alarms.initialize', error, stack);
    }
    return gateway;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> apply(AlarmPlan plan, AppSettings settings) {
    return _serial('alarms.apply', () => _apply(plan, settings));
  }

  Future<void> _serial(String operation, Future<void> Function() body) {
    return _queue.run(() => _guard(operation, body));
  }

  Future<void> _apply(AlarmPlan plan, AppSettings settings) async {
    final upcomingIds = {
      if (plan.renewAt != null) _renewalId,
      for (final alarm in plan.upcoming) alarmNotificationId(alarm.deliveryKey),
    };
    final ringingIds = {
      for (final key in plan.ringingRepeatKeys) alarmNotificationId(key),
      for (final slotKey in plan.ringingSlotKeys) alarmNotificationId(slotKey),
    };
    final cancelled = <int>{};
    for (final active in await _plugin.getActiveNotifications()) {
      final id = active.id;
      if (id == null || id == _testNotificationId) continue;
      if (ringingIds.contains(id)) continue;
      await _plugin.cancel(id: id);
      cancelled.add(id);
    }
    final pendingPayloads = <int, String?>{};
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (pending.id == _testNotificationId) continue;
      if (upcomingIds.contains(pending.id)) {
        pendingPayloads[pending.id] = pending.payload;
      } else {
        await _plugin.cancel(id: pending.id);
      }
    }
    if (upcomingIds.isEmpty) return;
    // System preferences can change without restarting the process.
    final formats = _readFormats();
    final l10n = formats.l10n;
    final mode = await _scheduleMode();
    final zone = plan.upcoming.any((a) => a.repeat != AlarmRepeat.once)
        ? await _readZone()
        : tz.UTC;
    for (final alarm in plan.upcoming) {
      final id = alarmNotificationId(alarm.deliveryKey);
      final location = alarm.repeat == AlarmRepeat.once ? tz.UTC : zone;
      final payload = _payloadFor(alarm, settings, mode, formats, location);
      if (!cancelled.contains(id) && pendingPayloads[id] == payload) continue;
      final medication = alarm.slot.medication;
      // A snooze can expire while old requests are being removed. A single
      // expired or rejected request must not prevent the remaining repeats.
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: alarm.grouped
              ? l10n.alarmGroupTitle(
                  alarm.others.length + 1,
                  formats.clock(alarm.slot.scheduledAt),
                )
              : l10n.alarmNotificationTitle(medication.name),
          body: alarm.grouped
              ? [
                  medication.name,
                  for (final slot in alarm.others) slot.medication.name,
                ].join(', ')
              : [
                  if (medication.dosage.isNotEmpty) medication.dosage,
                  formats.clock(alarm.slot.scheduledAt),
                  if (medication.notes.isNotEmpty) medication.notes,
                ].join(' · '),
          payload: payload,
          scheduledDate: tz.TZDateTime.from(alarm.fireAt, location),
          matchDateTimeComponents: switch (alarm.repeat) {
            AlarmRepeat.once => null,
            AlarmRepeat.daily => DateTimeComponents.time,
            AlarmRepeat.weekly => DateTimeComponents.dayOfWeekAndTime,
          },
          notificationDetails: _details(alarm, settings, l10n),
          androidScheduleMode: mode,
        );
      } on Object catch (error, stack) {
        // flutter_local_notifications validates the date at dispatch time.
        if (error is! PlatformException &&
            !(error is ArgumentError && error.name == 'scheduledDate')) {
          rethrow;
        }
        logUnexpected('mamiro.alarms', 'alarms.schedule', error, stack);
      }
    }
    if (plan.renewAt case final at?) {
      final payload =
          '$_renewalKey|${at.millisecondsSinceEpoch}|${l10n.localeName}';
      if (pendingPayloads[_renewalId] == payload) return;
      await _plugin.zonedSchedule(
        id: _renewalId,
        title: l10n.appTitle,
        body: l10n.alarmRenewalBody,
        payload: payload,
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        androidScheduleMode: mode == AndroidScheduleMode.alarmClock
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'alarm_renewal',
            l10n.alarmRenewalChannel,
            icon: 'ic_stat_mamiro',
            playSound: false,
            enableVibration: false,
          ),
          iOS: const DarwinNotificationDetails(presentSound: false),
        ),
      );
    }
  }

  @override
  Future<void> scheduleTest(DateTime at, AppSettings settings) {
    return _serial('alarms.test', () async {
      final l10n = _readFormats().l10n;
      final alarm = PlannedAlarm(
        slot: DoseSlot(
          medication: const Medication.sample(),
          scheduledAt: at,
          status: SlotStatus.later,
          isTest: true,
        ),
        fireAt: at,
      );
      await _plugin.zonedSchedule(
        id: _testNotificationId,
        title: l10n.alarmTestLabel,
        body: l10n.testNotificationBody,
        payload: testAlarmSlotKey,
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: _details(alarm, settings, l10n),
        androidScheduleMode: await _scheduleMode(),
      );
    });
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    final android = _android;
    if (android == null) return AndroidScheduleMode.alarmClock;
    final exact = await android.canScheduleExactNotifications() ?? false;
    return exact
        ? AndroidScheduleMode.alarmClock
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  @override
  Future<void> dismissDelivered() {
    return _serial('alarms.dismiss', () async {
      final ids = [
        for (final active in await _plugin.getActiveNotifications())
          if (active.id case final id? when id != _renewalId) id,
      ];
      if (ids.isNotEmpty) {
        // Plugin.cancel also deletes the NEXT occurrence of repeating alarms.
        await _alarmAccess.invokeMethod<void>('dismissDelivered', ids);
      }
    });
  }

  @override
  Future<void> setAlarmVisible(bool visible) async {
    if (_android == null) return;
    await _guard(
      'alarms.lock_screen',
      () => _alarmAccess.invokeMethod<void>('setAlarmVisible', visible),
    );
  }

  @override
  Future<AlarmAccess> access() async {
    var access = AlarmAccess.unknown;
    await _guard('alarms.access', () async {
      final android = _android;
      final ios = _ios;
      if (android != null) {
        access = AlarmAccess(
          notifications: await android.areNotificationsEnabled() ?? false,
          exactTiming: await android.canScheduleExactNotifications() ?? false,
          fullScreen: await _alarmAccess.invokeMethod<bool>(
            'canUseFullScreenIntent',
          ),
        );
      } else if (ios != null) {
        final options = await ios.checkPermissions();
        access = AlarmAccess(notifications: options?.isEnabled ?? false);
      }
    });
    return access;
  }

  @override
  Future<void> requestNotifications() {
    return _guard('alarms.request_notifications', () async {
      await _android?.requestNotificationsPermission();
      await _ios?.requestPermissions(alert: true, sound: true);
    });
  }

  @override
  Future<void> openNotificationSettings() {
    return _guard('alarms.open_settings', () async {
      await _plugin.openAppNotificationSettings();
    });
  }

  @override
  Future<void> requestExactTiming() {
    return _guard('alarms.request_exact', () async {
      await _android?.requestExactAlarmsPermission();
    });
  }

  @override
  Future<void> requestFullScreen() {
    return _guard('alarms.request_full_screen', () async {
      await _android?.requestFullScreenIntentPermission();
    });
  }

  NotificationDetails _details(
    PlannedAlarm alarm,
    AppSettings settings,
    AppLocalizations l10n,
  ) {
    final channel = _channelFor(settings, l10n);
    final test = alarm.slot.isTest;
    final actionable = !test && !alarm.grouped;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: l10n.channelDescription,
        icon: 'ic_stat_mamiro',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        // Let each alarm alert independently, even when Android would
        // otherwise put a demo and an actual dose in one silent group.
        groupKey: test
            ? 'mamiro.test'
            : 'mamiro.dose.${alarmNotificationId(alarm.deliveryKey)}',
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        autoCancel: test,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        playSound: settings.sound,
        sound: settings.sound ? _alarmTone : null,
        enableVibration: settings.vibration,
        vibrationPattern: settings.vibration ? _vibrationPattern : null,
        additionalFlags: settings.sound && !test
            ? Int32List.fromList(const [_flagInsistent])
            : null,
        // A snooze is a fresh alert. Keep the original dose time in the body.
        when: alarm.repeat == AlarmRepeat.once
            ? alarm.fireAt.millisecondsSinceEpoch
            : null,
        timeoutAfter: test
            ? testAlarmDuration.inMilliseconds
            : alarm.silenceAt.difference(alarm.fireAt).inMilliseconds,
        actions: !actionable
            ? null
            : [
                AndroidNotificationAction(_takeAction, l10n.takeAction),
                AndroidNotificationAction(
                  _snoozeAction,
                  l10n.alarmSnooze(settings.snoozeMinutes),
                ),
                AndroidNotificationAction(_skipAction, l10n.skipAction),
              ],
      ),
      iOS: DarwinNotificationDetails(
        categoryIdentifier: actionable ? _iosCategory : null,
        threadIdentifier: 'dose_alarms',
        interruptionLevel: InterruptionLevel.timeSensitive,
        // The plugin only attaches the default sound when this is set.
        presentSound: settings.sound,
      ),
    );
  }

  Future<void> _guard(String operation, Future<void> Function() body) async {
    try {
      await body();
    } on PlatformException catch (error, stack) {
      logUnexpected('mamiro.alarms', operation, error, stack);
    }
  }
}

AlarmResponse? decodeAlarmResponse(NotificationResponse response) {
  final payload = response.payload;
  if (payload == null ||
      payload.isEmpty ||
      payload.startsWith('$_renewalKey|')) {
    return null;
  }
  return AlarmResponse(
    slotKey: payload.split(_payloadSeparator).first,
    action: switch (response.actionId) {
      _takeAction => DoseAction.taken,
      _snoozeAction => DoseAction.snoozed,
      _skipAction => DoseAction.skipped,
      _ => null,
    },
  );
}

/// The slot key followed by everything that shapes the scheduled alarm, so
/// an unchanged pending alarm is left alone and a changed one is replaced.
String _payloadFor(
  PlannedAlarm alarm,
  AppSettings settings,
  AndroidScheduleMode mode,
  Formats formats,
  tz.Location zone,
) {
  final medication = alarm.slot.medication;
  return [
    alarm.deliveryKey,
    formats.l10n.localeName,
    formats.use24h,
    if (alarm.repeat == AlarmRepeat.once) alarm.fireAt.millisecondsSinceEpoch,
    zone.name,
    _channelFor(settings).id,
    settings.snoozeMinutes,
    mode.name,
    'v4', // Local calendar rules and date-independent repeat identities.
    medication.name,
    medication.dosage,
    medication.notes,
    for (final other in alarm.others) ...[
      other.medication.id,
      other.medication.name,
    ],
  ].join(_payloadSeparator);
}

typedef _Channel = ({String id, String name});

// Android fixes sound and vibration per channel when it is first created,
// so each combination of the two settings gets its own channel.
_Channel _channelFor(AppSettings settings, [AppLocalizations? l10n]) {
  return switch ((settings.sound, settings.vibration)) {
    (true, true) => (
      id: 'dose_alarm_ring_vibrate',
      name: l10n?.channelRingVibrate ?? '',
    ),
    (true, false) => (id: 'dose_alarm_ring', name: l10n?.channelRing ?? ''),
    (false, true) => (
      id: 'dose_alarm_vibrate',
      name: l10n?.channelVibrate ?? '',
    ),
    (false, false) => (id: 'dose_alarm_quiet', name: l10n?.channelQuiet ?? ''),
  };
}

InitializationSettings _initializationSettings(AppLocalizations l10n) {
  return InitializationSettings(
    android: const AndroidInitializationSettings('ic_stat_mamiro'),
    iOS: DarwinInitializationSettings(
      // Permission is requested explicitly once the first frame is up.
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
      // In the foreground the in-app alarm rings instead.
      defaultPresentAlert: false,
      defaultPresentSound: false,
      defaultPresentBadge: false,
      defaultPresentBanner: false,
      defaultPresentList: false,
      notificationCategories: [
        DarwinNotificationCategory(
          _iosCategory,
          actions: [
            DarwinNotificationAction.plain(_takeAction, l10n.takeAction),
            DarwinNotificationAction.plain(_snoozeAction, l10n.snoozeShort),
            DarwinNotificationAction.plain(
              _skipAction,
              l10n.skipAction,
              options: {DarwinNotificationActionOption.destructive},
            ),
          ],
        ),
      ],
    ),
  );
}
