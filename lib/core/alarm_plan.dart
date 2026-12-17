import 'package:meta/meta.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/schedule.dart';

/// Reserve room below the iOS limit for a test and a coverage reminder.
const maxScheduledAlarms = 60;

enum AlarmRepeat { once, daily, weekly }

@immutable
final class PlannedAlarm {
  const PlannedAlarm({
    required this.slot,
    required this.fireAt,
    this.others = const [],
    this.repeat = AlarmRepeat.once,
  });

  final List<DoseSlot> others;
  bool get grouped => others.isNotEmpty;
  final DoseSlot slot;
  final DateTime fireAt;
  final AlarmRepeat repeat;

  String get slotKey => slot.id;

  // A recurring request must keep its identity when its next date moves.
  String get deliveryKey => switch (repeat) {
    AlarmRepeat.once => slotKey,
    AlarmRepeat.daily => _repeatKey(slot, 0),
    AlarmRepeat.weekly => _repeatKey(slot, fireAt.weekday),
  };

  DateTime get silenceAt => slot.scheduledAt.add(missAfter);
}

String _repeatKey(DoseSlot slot, int weekday) {
  final at = slot.scheduledAt;
  return 'repeat:$weekday:${at.hour * 60 + at.minute}:${slot.medication.id}';
}

@immutable
final class AlarmPlan {
  const AlarmPlan({
    required this.upcoming,
    required this.ringingSlotKeys,
    this.ringingRepeatKeys = const {},
    this.renewAt,
    this.recheckAt,
  });

  static const empty = AlarmPlan(upcoming: [], ringingSlotKeys: {});

  /// One request per rule, plus dated exceptions, ordered by first fire.
  final List<PlannedAlarm> upcoming;
  final Set<String> ringingSlotKeys;
  final Set<String> ringingRepeatKeys;

  /// Only finite schedules need a prompt to reopen before coverage runs out.
  final DateTime? renewAt;
  final DateTime? recheckAt;
}

AlarmPlan planAlarms({
  required List<Medication> medications,
  required List<DoseEvent> events,
  required DateTime now,
  int limit = maxScheduledAlarms,
}) {
  final indexed = indexEventsBySlot(events);
  final ringing = <String>{};
  final repeats = <String>{};
  final snoozes = <(DateTime, DateTime), List<DoseSlot>>{};
  for (final offset in [-1, 0]) {
    for (final slot in slotsForDay(
      medications: medications,
      events: const [],
      eventsBySlot: indexed,
      day: DateTime(now.year, now.month, now.day + offset),
      now: now,
    )) {
      if (slot.status == SlotStatus.due) {
        ringing.add(slot.id);
        repeats
          ..add(_repeatKey(slot, 0))
          ..add(_repeatKey(slot, slot.scheduledAt.weekday));
      } else if (slot.status == SlotStatus.snoozed) {
        final until = slot.snoozeUntil;
        if (until != null && until.isBefore(slot.scheduledAt.add(missAfter))) {
          (snoozes[(slot.scheduledAt, until)] ??= []).add(slot);
        }
      }
    }
  }
  final alarms = [
    for (final entry in snoozes.entries)
      _batch(entry.value, entry.key.$2, AlarmRepeat.once),
  ];
  final byMinute = <int, List<Medication>>{};
  for (final med in medications) {
    if (med.retiredAt != null) continue;
    for (final minute in med.timesMinutes.toSet()) {
      (byMinute[minute] ??= []).add(med);
    }
  }
  final calendar = _Calendar(now, indexed, alarms);
  for (final entry in byMinute.entries) {
    calendar.addTime(entry.key, entry.value);
  }
  alarms.sort((a, b) {
    final order = a.fireAt.compareTo(b.fireAt);
    return order != 0
        ? order
        : a.slot.scheduledAt.compareTo(b.slot.scheduledAt);
  });
  if (alarms.length > limit) {
    calendar.requireRefresh(
      after: alarms.first.fireAt,
      before: alarms[limit].fireAt,
    );
  }
  return AlarmPlan(
    upcoming: List.unmodifiable(alarms.take(limit)),
    ringingSlotKeys: Set.unmodifiable(ringing),
    ringingRepeatKeys: Set.unmodifiable(repeats),
    renewAt: calendar.renewAt,
    recheckAt: calendar.recheckAt,
  );
}

/// Build independent calendar rules for each wall time. If the group changes
/// during the week, every weekday needs its own notification text and actions.
final class _Calendar {
  _Calendar(this.now, this.events, this.alarms);

  final DateTime now;
  final Map<String, List<DoseEvent>> events;
  final List<PlannedAlarm> alarms;
  DateTime? recheckAt;
  DateTime? _uncovered;

  void requireRefresh({required DateTime after, required DateTime before}) {
    recheckAt = _earlier(recheckAt, after);
    _uncovered = _earlier(_uncovered, before);
  }

  DateTime? get renewAt {
    final end = _uncovered;
    if (end == null) return null;
    final previousMorning = DateTime(end.year, end.month, end.day - 1, 9);
    // Refreshing before the first exception passes would recreate the same
    // plan. Give the user time to act once a refresh can advance coverage.
    final start = recheckAt ?? now;
    if (previousMorning.isAfter(start)) return previousMorning;
    return start.add(end.difference(start) ~/ 2);
  }

  void addTime(int minute, List<Medication> meds) {
    meds.sort((a, b) {
      final order = a.name.compareTo(b.name);
      return order != 0 ? order : a.id.compareTo(b.id);
    });
    final first = combine(now, minute).isAfter(now) ? 0 : 1;
    final weekly = <PlannedAlarm>[];
    for (var offset = first; offset < first + 7; offset++) {
      final at = _at(offset, minute);
      final group = meds
          .where(
            (m) => m.daysOfWeek.isEmpty || m.daysOfWeek.contains(at.weekday),
          )
          .toList();
      if (group.isEmpty) continue;
      if (at.hour * 60 + at.minute != minute ||
          group.any(
            (m) =>
                (m.startsOn?.isAfter(at) ?? false) ||
                eventsForSlot(events, m.id, at).isNotEmpty,
          )) {
        _addException(group, minute, offset);
        continue;
      }
      final slots = [
        for (final med in group)
          DoseSlot(medication: med, scheduledAt: at, status: SlotStatus.later),
      ];
      weekly.add(_batch(slots, at, AlarmRepeat.weekly));
    }
    if (weekly.length == 7 &&
        weekly.every((a) => a.others.length + 1 == meds.length)) {
      final next = weekly.first;
      alarms.add(
        PlannedAlarm(
          slot: next.slot,
          fireAt: next.fireAt,
          others: next.others,
          repeat: AlarmRepeat.daily,
        ),
      );
    } else {
      alarms.addAll(weekly);
    }
  }

  DateTime _at(int offset, int minute) => DateTime(
    now.year,
    now.month,
    now.day + offset,
    minute ~/ 60,
    minute % 60,
  );

  // Calendar repeats cannot skip just today's early take. Give the affected
  // weekday dated alerts while the other days continue to repeat normally.
  void _addException(List<Medication> group, int minute, int offset) {
    const extraWeeks = 8;
    for (var week = 0; week <= extraWeeks; week++) {
      final at = _at(offset + week * 7, minute);
      final slots =
          slotsForDay(
                medications: group,
                events: const [],
                eventsBySlot: events,
                day: at,
                now: now,
              )
              .where((s) => s.scheduledAt == at && s.status == SlotStatus.later)
              .toList();
      if (slots.isNotEmpty) alarms.add(_batch(slots, at, AlarmRepeat.once));
    }
    requireRefresh(
      after: _at(offset, minute),
      before: _at(offset + (extraWeeks + 1) * 7, minute),
    );
  }
}

DateTime _earlier(DateTime? current, DateTime candidate) =>
    current == null || candidate.isBefore(current) ? candidate : current;

PlannedAlarm _batch(
  List<DoseSlot> slots,
  DateTime fireAt,
  AlarmRepeat repeat,
) => PlannedAlarm(
  slot: slots.first,
  others: List.unmodifiable(slots.skip(1)),
  fireAt: fireAt,
  repeat: repeat,
);

/// Stable, positive 31-bit notification id for a slot key (FNV-1a).
int alarmNotificationId(String slotKey) {
  var hash = 0x811c9dc5;
  for (final unit in slotKey.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

@immutable
final class SlotRef {
  const SlotRef({required this.medicationId, required this.scheduledAt});

  final String medicationId;
  final DateTime scheduledAt;

  static SlotRef? parse(String slotKey, {DateTime? now}) {
    if (slotKey.startsWith('repeat:')) {
      if (now == null) return null;
      final parts = slotKey.split(':');
      if (parts.length < 4) return null;
      final weekday = int.tryParse(parts[1]);
      final minute = int.tryParse(parts[2]);
      final id = parts.skip(3).join(':');
      if (id.isEmpty ||
          weekday == null ||
          minute == null ||
          minute < 0 ||
          minute >= 1440) {
        return null;
      }
      // A late action just after midnight can belong to yesterday's dose.
      for (final offset in [0, -1]) {
        final at = DateTime(
          now.year,
          now.month,
          now.day + offset,
          minute ~/ 60,
          minute % 60,
        );
        if ((weekday == 0 || weekday == at.weekday) &&
            !now.isBefore(at) &&
            now.isBefore(at.add(missAfter))) {
          return SlotRef(medicationId: id, scheduledAt: at);
        }
      }
      return null;
    }
    final separator = slotKey.lastIndexOf('@');
    if (separator <= 0) return null;
    final scheduledAt = DateTime.tryParse(slotKey.substring(separator + 1));
    if (scheduledAt == null) return null;
    return SlotRef(
      medicationId: slotKey.substring(0, separator),
      scheduledAt: scheduledAt,
    );
  }
}
