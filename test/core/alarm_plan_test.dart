import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/core/alarm_plan.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';

Medication _medication({
  String id = 'morning',
  List<int> times = const [8 * 60],
  List<int> days = const [],
}) {
  return Medication(
    id: id,
    name: id,
    dosage: '1 tablet',
    notes: '',
    shape: PillShape.tablet,
    color: PillColor.sage,
    timesMinutes: times,
    daysOfWeek: days,
  );
}

DoseEvent _event(
  DateTime scheduledAt,
  DoseAction action, {
  String medicationId = 'morning',
  DateTime? snoozeUntil,
}) {
  return DoseEvent(
    id: '$medicationId-${action.name}-$scheduledAt',
    medicationId: medicationId,
    medicationName: medicationId,
    scheduledAt: scheduledAt,
    at: scheduledAt,
    action: action,
    snoozeUntil: snoozeUntil,
  );
}

void main() {
  final now = DateTime(2026, 8, 26, 7);

  test('two daily times use two permanent requests in firing order', () {
    final plan = planAlarms(
      medications: [
        _medication(times: const [20 * 60, 8 * 60]),
      ],
      events: const [],
      now: now,
    );

    expect(plan.ringingSlotKeys, isEmpty);
    expect(plan.upcoming.first.fireAt, DateTime(2026, 8, 26, 8));
    expect(plan.upcoming[1].fireAt, DateTime(2026, 8, 26, 20));
    expect(plan.upcoming, hasLength(2));
    expect(plan.upcoming.map((a) => a.repeat), everyElement(AlarmRepeat.daily));
    expect(plan.renewAt, isNull);
  });

  test('simultaneous doses use one scheduled notification before the cap', () {
    final plan = planAlarms(
      medications: [
        _medication(id: 'b'),
        _medication(id: 'a'),
        _medication(id: 'c', times: [485]),
      ],
      events: const [],
      now: now,
      limit: 2,
    );
    expect(plan.upcoming.first.grouped, isTrue);
    expect(plan.upcoming.first.slot.medication.id, 'a');
    expect(plan.upcoming.first.others.single.medication.id, 'b');
    expect(plan.upcoming.last.fireAt, DateTime(2026, 8, 26, 8, 5));
  });

  test(
    'a snoozed dose cannot join another original schedule at the same instant',
    () {
      final at = DateTime(2026, 8, 26, 8, 10);
      final plan = planAlarms(
        medications: [
          _medication(),
          _medication(id: 'b', times: [490]),
        ],
        events: [
          _event(DateTime(2026, 8, 26, 8), DoseAction.snoozed, snoozeUntil: at),
        ],
        now: DateTime(2026, 8, 26, 8, 2),
      );
      expect(plan.upcoming.where((a) => a.fireAt == at).map((a) => a.grouped), [
        false,
        false,
      ]);
    },
  );

  test('a due dose rings instead of being rescheduled', () {
    final plan = planAlarms(
      medications: [_medication()],
      events: const [],
      now: DateTime(2026, 8, 26, 8, 30),
    );

    expect(plan.ringingSlotKeys, {'morning@2026-08-26T08:00'});
    expect(plan.upcoming.first.fireAt, DateTime(2026, 8, 27, 8));
  });

  test('taken and skipped doses never ring', () {
    final plan = planAlarms(
      medications: [
        _medication(times: const [8 * 60, 9 * 60]),
      ],
      events: [
        _event(DateTime(2026, 8, 26, 8), DoseAction.taken),
        _event(DateTime(2026, 8, 26, 9), DoseAction.skipped),
      ],
      now: now,
    );

    expect(plan.upcoming.first.fireAt, DateTime(2026, 8, 27, 8));
  });

  test('a snoozed dose fires again when the snooze ends', () {
    final scheduledAt = DateTime(2026, 8, 26, 8);
    final plan = planAlarms(
      medications: [_medication()],
      events: [
        _event(
          scheduledAt,
          DoseAction.snoozed,
          snoozeUntil: DateTime(2026, 8, 26, 8, 10),
        ),
      ],
      now: DateTime(2026, 8, 26, 8, 2),
    );

    final first = plan.upcoming.first;
    expect(first.fireAt, DateTime(2026, 8, 26, 8, 10));
    expect(first.slotKey, 'morning@2026-08-26T08:00');
    expect(first.silenceAt, DateTime(2026, 8, 26, 10));
    expect(plan.ringingSlotKeys, isEmpty);
  });

  test('a dose still ringing after midnight belongs to yesterday', () {
    final plan = planAlarms(
      medications: [
        _medication(times: const [23 * 60 + 30]),
      ],
      events: const [],
      now: DateTime(2026, 8, 27, 0, 15),
    );

    expect(plan.ringingSlotKeys, {'morning@2026-08-26T23:30'});
  });

  test('respects weekdays and the scheduling limit', () {
    final weekly = planAlarms(
      medications: [
        _medication(days: const [DateTime.monday]),
      ],
      events: const [],
      now: now,
    );
    expect(weekly.upcoming.map((alarm) => alarm.fireAt), [
      DateTime(2026, 8, 31, 8),
    ]);

    final capped = planAlarms(
      medications: [
        _medication(times: [for (var hour = 0; hour < 24; hour++) hour * 60]),
      ],
      events: const [],
      now: now,
    );
    expect(capped.upcoming, hasLength(24));
    expect(capped.renewAt, isNull);
    expect(capped.upcoming.first.fireAt, DateTime(2026, 8, 26, 8));
  });

  test('mixed groups repeat by weekday and never include the wrong dose', () {
    final meds = [
      _medication(),
      _medication(id: 'extra', days: [DateTime.monday]),
    ];
    final plan = planAlarms(medications: meds, events: const [], now: now);
    expect(plan.upcoming, hasLength(7));
    expect(plan.renewAt, isNull);
    for (final alarm in plan.upcoming) {
      expect(alarm.repeat, AlarmRepeat.weekly);
      expect(alarm.grouped, alarm.fireAt.weekday == DateTime.monday);
    }
    final later = planAlarms(
      medications: meds,
      events: const [],
      now: DateTime(2027, 9),
    );
    expect(
      later.upcoming.map((a) => a.deliveryKey),
      unorderedEquals(plan.upcoming.map((a) => a.deliveryKey)),
    );
  });

  test('early take removes only this occurrence from a shared schedule', () {
    final meds = [_medication(), _medication(id: 'other')];
    final at = DateTime(2026, 8, 26, 8);
    final events = [_event(at, DoseAction.taken)];
    final plan = planAlarms(medications: meds, events: events, now: now);
    expect(plan.upcoming.first.slot.medication.id, 'other');
    expect(plan.upcoming.first.grouped, isFalse);
    expect(plan.upcoming.first.repeat, AlarmRepeat.once);
    final nextWeek = plan.upcoming.singleWhere(
      (a) => a.fireAt == DateTime(2026, 9, 2, 8),
    );
    expect(nextWeek.grouped, isTrue);
    expect(
      plan.upcoming.where((a) => a.repeat == AlarmRepeat.weekly),
      hasLength(6),
    );
    expect(plan.recheckAt, at);
    expect(plan.renewAt, isNotNull);
    final after = planAlarms(medications: meds, events: events, now: at);
    expect(after.upcoming.single.repeat, AlarmRepeat.daily);
    expect(after.renewAt, isNull);
  });

  test('a snooze is one-off, with a distinct id from the daily reminder', () {
    final at = DateTime(2026, 8, 26, 8);
    final plan = planAlarms(
      medications: [_medication()],
      events: [
        _event(
          at,
          DoseAction.snoozed,
          snoozeUntil: DateTime(2026, 8, 26, 8, 10),
        ),
      ],
      now: DateTime(2026, 8, 26, 8, 1),
    );
    expect(plan.upcoming.map((a) => a.repeat), [
      AlarmRepeat.once,
      AlarmRepeat.daily,
    ]);
    expect(plan.upcoming.map((a) => a.deliveryKey).toSet(), hasLength(2));
    expect(plan.upcoming.last.fireAt, DateTime(2026, 8, 27, 8));
  });

  test(
    'more than 48 distinct times are covered and exhaustion is explicit',
    () {
      final med = _medication(times: List.generate(61, (i) => 480 + i));
      final ios = planAlarms(medications: [med], events: const [], now: now);
      expect(ios.upcoming, hasLength(60));
      expect(ios.renewAt, isNotNull);
      expect(ios.renewAt!.isBefore(DateTime(2026, 8, 26, 9)), isTrue);
      expect(ios.recheckAt, ios.upcoming.first.fireAt);
      final android = planAlarms(
        medications: [med],
        events: const [],
        now: now,
        limit: 450,
      );
      expect(android.upcoming, hasLength(61));
      expect(android.renewAt, isNull);
    },
  );

  test(
    'a weekly action after midnight resolves to the latest matching day',
    () {
      final alarm = planAlarms(
        medications: [
          _medication(
            id: 'test:midnight',
            days: [DateTime.wednesday],
            times: [1410],
          ),
        ],
        events: const [],
        now: now,
      ).upcoming.single;
      final key = alarm.deliveryKey;
      final target = SlotRef.parse(key, now: DateTime(2026, 9, 24, 0, 15));
      expect(target?.medicationId, 'test:midnight');
      expect(target?.scheduledAt, DateTime(2026, 9, 23, 23, 30));
      expect(SlotRef.parse(key, now: DateTime(2026, 9, 24, 1, 30)), isNull);
      expect(SlotRef.parse(key, now: DateTime(2026, 9, 25, 0, 15)), isNull);
    },
  );

  test('ten weeks of mixed schedules stay complete without another sync', () {
    for (var seed = 0; seed < 12; seed++) {
      final random = Random(seed);
      final meds = List.generate(
        8,
        (i) => _medication(
          id: 'med-$i',
          times: [480 + 15 * random.nextInt(4), 1200],
          days: [
            for (var d = 1; d <= 7; d++)
              if (random.nextBool()) d,
          ],
        ),
      );
      final plan = planAlarms(medications: meds, events: const [], now: now);
      expect(plan.renewAt, isNull, reason: 'seed $seed');
      for (var day = 0; day < 70; day++) {
        final weekday = DateTime(now.year, now.month, now.day + day).weekday;
        final expected = [
          for (final med in meds)
            if (med.daysOfWeek.isEmpty || med.daysOfWeek.contains(weekday))
              for (final minute in med.timesMinutes) (med.id, minute),
        ];
        final actual = [
          for (final alarm in plan.upcoming)
            if (alarm.repeat == AlarmRepeat.daily ||
                alarm.repeat == AlarmRepeat.weekly &&
                    alarm.fireAt.weekday == weekday)
              for (final slot in [alarm.slot, ...alarm.others])
                (
                  slot.medication.id,
                  alarm.fireAt.hour * 60 + alarm.fireAt.minute,
                ),
        ];
        expect(
          actual,
          unorderedEquals(expected),
          reason: 'seed $seed, day $day',
        );
      }
    }
  });

  test('notification ids are stable, positive, and distinct per slot', () {
    final id = alarmNotificationId('morning@2026-08-26T08:00');
    expect(id, alarmNotificationId('morning@2026-08-26T08:00'));
    expect(id, isPositive);
    expect(id, lessThanOrEqualTo(0x7fffffff));
    expect(id, isNot(alarmNotificationId('morning@2026-08-26T20:00')));
  });

  test('slot keys parse back into a medication and local time', () {
    final key = doseSlotKey(
      medicationId: 'demo@home',
      scheduledAt: DateTime(2026, 8, 26, 8),
    );
    final parsed = SlotRef.parse(key);

    expect(parsed?.medicationId, 'demo@home');
    expect(parsed?.scheduledAt, DateTime(2026, 8, 26, 8));
    expect(SlotRef.parse('test-alarm'), isNull);
    expect(SlotRef.parse('med@not-a-time'), isNull);
  });
}
