import 'package:mamiro/core/adherence.dart';
import 'package:mamiro/core/day_summary.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';

const missAfter = Duration(hours: 2);

/// Taking a dose later than this asks when it was really taken, so the log
/// keeps the true time instead of the moment of the tap.
const lateTakeThreshold = Duration(minutes: 30);

bool isLateTake({required DateTime scheduledAt, required DateTime now}) {
  return now.difference(scheduledAt) > lateTakeThreshold;
}

/// Keeps a reported take time between the scheduled time and now.
DateTime clampTakenAt(
  DateTime chosen, {
  required DateTime scheduledAt,
  required DateTime now,
}) {
  if (chosen.isBefore(scheduledAt)) return scheduledAt;
  if (chosen.isAfter(now)) return now;
  return chosen;
}

const doseEventLookback = Duration(days: 400);

DateTime dateOnly(DateTime day) => DateTime(day.year, day.month, day.day);

bool sameMinute(DateTime a, DateTime b) {
  return a.year == b.year &&
      a.month == b.month &&
      a.day == b.day &&
      a.hour == b.hour &&
      a.minute == b.minute;
}

bool _beforeStart(Medication medication, DateTime at) {
  final start = medication.startsOn;
  return start != null && at.isBefore(start) && !sameMinute(at, start);
}

bool runsOn(Medication medication, DateTime day) {
  final startsOn = medication.startsOn;
  if (startsOn != null && dateOnly(day).isBefore(dateOnly(startsOn))) {
    return false;
  }
  if (medication.daysOfWeek.isEmpty) return true;
  return medication.daysOfWeek.contains(day.weekday);
}

DateTime combine(DateTime day, int minutes) {
  final d = dateOnly(day);
  return DateTime(d.year, d.month, d.day, minutes ~/ 60, minutes % 60);
}

Map<String, List<DoseEvent>> indexEventsBySlot(List<DoseEvent> events) {
  final index = <String, List<DoseEvent>>{};
  for (final event in events) {
    final key = doseSlotKey(
      medicationId: event.medicationId,
      scheduledAt: event.scheduledAt,
    );
    (index[key] ??= []).add(event);
  }
  for (final slotEvents in index.values) {
    slotEvents.sort((a, b) => a.at.compareTo(b.at));
  }
  return index;
}

List<DoseEvent> eventsForSlot(
  Map<String, List<DoseEvent>> eventsBySlot,
  String medicationId,
  DateTime scheduledAt,
) {
  return eventsBySlot[doseSlotKey(
        medicationId: medicationId,
        scheduledAt: scheduledAt,
      )] ??
      const [];
}

SlotStatus statusFor({
  required DateTime scheduledAt,
  required DateTime now,
  required List<DoseEvent> events,
}) {
  if (events.any((event) => event.action == DoseAction.taken)) {
    return SlotStatus.taken;
  }
  if (events.any((event) => event.action == DoseAction.skipped)) {
    return SlotStatus.skipped;
  }
  final missedAt = scheduledAt.add(missAfter);
  if (!now.isBefore(missedAt)) {
    return SlotStatus.missed;
  }
  final snoozes = events.where((event) => event.action == DoseAction.snoozed);
  if (snoozes.isNotEmpty) {
    final until = snoozes.last.snoozeUntil;
    if (until != null && now.isBefore(until)) {
      return SlotStatus.snoozed;
    }
  }
  if (now.isBefore(scheduledAt)) {
    return SlotStatus.later;
  }
  return SlotStatus.due;
}

List<DoseSlot> slotsForDay({
  required List<Medication> medications,
  required List<DoseEvent> events,
  required DateTime day,
  required DateTime now,
  Map<String, List<DoseEvent>>? eventsBySlot,
}) {
  return _slotsForDay(
    medications: medications,
    eventsBySlot: eventsBySlot ?? indexEventsBySlot(events),
    day: day,
    now: now,
  );
}

/// Walk backwards from the current rule to the rule in force at this
/// minute. An edit that cancels a still-open dose cannot create a future
/// miss. Times retained on the same weekday keep their original window.
bool _expectedAt(Medication med, int minute, DateTime at) {
  if (_beforeStart(med, at)) return false;
  var active = med.timesMinutes.contains(minute) && _runsOnWeekday(med, at);
  final changes = med.scheduleChanges[minute];
  if (changes == null) return active;
  for (final change in changes) {
    if (!change.at.isAfter(at) || sameMinute(at, change.at)) break;
    final previous = change.included(at.weekday);
    if (!active && previous && change.at.isBefore(at.add(missAfter))) {
      return false;
    }
    active = previous;
  }
  return active;
}

/// A pre-migration edit may have removed a logged time entirely. Recover
/// explicit outcomes, without inferring any unlogged doses from them.
Map<(String, DateTime), Set<int>> _loggedTimes(List<DoseEvent> events) {
  final result = <(String, DateTime), Set<int>>{};
  for (final event in events) {
    if (event.action == DoseAction.snoozed) continue;
    final at = event.scheduledAt;
    (result[(event.medicationId, dateOnly(at))] ??= {}).add(
      at.hour * 60 + at.minute,
    );
  }
  return result;
}

List<DoseSlot> _slotsForDay({
  required List<Medication> medications,
  required Map<String, List<DoseEvent>> eventsBySlot,
  Map<(String, DateTime), Set<int>> loggedTimes = const {},
  required DateTime day,
  required DateTime now,
}) {
  final slots = <DoseSlot>[];
  for (final medication in medications) {
    final times = {
      ...medication.timesMinutes,
      ...medication.scheduleChanges.keys,
      ...?loggedTimes[(medication.id, day)],
    };
    for (final minutes in times) {
      final scheduledAt = combine(day, minutes);
      final slotEvents = eventsForSlot(
        eventsBySlot,
        medication.id,
        scheduledAt,
      );
      final snoozes = slotEvents.where(
        (event) => event.action == DoseAction.snoozed,
      );
      final resolution = slotEvents
          .where(
            (event) =>
                event.action == DoseAction.taken ||
                event.action == DoseAction.skipped,
          )
          .firstOrNull;
      if (resolution == null &&
          !_expectedAt(medication, minutes, scheduledAt)) {
        continue;
      }
      // Freeze the outcome at deletion. An unresolved reminder must not turn
      // into a miss later. Explicit takes and skips remain in the log.
      final retired = medication.retiredAt;
      if (retired != null &&
          resolution == null &&
          scheduledAt.add(missAfter).isAfter(retired)) {
        continue;
      }
      slots.add(
        DoseSlot(
          medication:
              resolution != null && resolution.medicationName != medication.name
              ? medication.copyWith(name: resolution.medicationName)
              : medication,
          scheduledAt: scheduledAt,
          status: statusFor(
            scheduledAt: scheduledAt,
            now: now,
            events: slotEvents,
          ),
          snoozeUntil: snoozes.isEmpty ? null : snoozes.last.snoozeUntil,
          resolvedAt: resolution?.at,
        ),
      );
    }
  }
  slots.sort((a, b) {
    final byTime = a.scheduledAt.compareTo(b.scheduledAt);
    if (byTime != 0) return byTime;
    return a.medication.name.compareTo(b.medication.name);
  });
  return slots;
}

bool _runsOnWeekday(Medication medication, DateTime day) {
  return medication.daysOfWeek.isEmpty ||
      medication.daysOfWeek.contains(day.weekday);
}

DateTime nextAlarmChange({
  required List<Medication> medications,
  required List<DoseEvent> events,
  required DateTime now,
}) {
  var next = DateTime(now.year, now.month, now.day + 1);
  final eventsBySlot = indexEventsBySlot(events);

  void consider(DateTime candidate) {
    if (candidate.isAfter(now) && candidate.isBefore(next)) {
      next = candidate;
    }
  }

  for (var dayOffset = -1; dayOffset <= 7; dayOffset++) {
    final day = DateTime(now.year, now.month, now.day + dayOffset);
    for (final medication in medications) {
      if (!runsOn(medication, day)) continue;
      for (final minutes in medication.timesMinutes) {
        final scheduledAt = combine(day, minutes);
        final slotEvents = eventsForSlot(
          eventsBySlot,
          medication.id,
          scheduledAt,
        );
        if (_beforeStart(medication, scheduledAt) && slotEvents.isEmpty) {
          continue;
        }
        final resolved = slotEvents.any(
          (event) =>
              event.action == DoseAction.taken ||
              event.action == DoseAction.skipped,
        );
        if (resolved) continue;
        consider(scheduledAt);
        consider(scheduledAt.add(missAfter));
        for (final event in slotEvents) {
          final snoozeUntil = event.snoozeUntil;
          if (snoozeUntil != null) consider(snoozeUntil);
        }
      }
    }
  }
  return next;
}

Adherence adherenceForSlots(Iterable<DoseSlot> slots) {
  var taken = 0;
  var skipped = 0;
  var missed = 0;
  for (final slot in slots) {
    switch (slot.status) {
      case SlotStatus.taken:
        taken += 1;
      case SlotStatus.skipped:
        skipped += 1;
      case SlotStatus.missed:
        missed += 1;
      case SlotStatus.later:
      case SlotStatus.due:
      case SlotStatus.snoozed:
        break;
    }
  }
  return Adherence(taken: taken, skipped: skipped, missed: missed);
}

int cleanStreak({
  required List<Medication> medications,
  required List<DoseEvent> events,
  required DateTime now,
}) {
  var streak = 0;
  final eventsBySlot = indexEventsBySlot(events);
  final loggedTimes = _loggedTimes(events);
  for (var i = 0; i < 365; i++) {
    final slots = _slotsForDay(
      medications: medications,
      eventsBySlot: eventsBySlot,
      loggedTimes: loggedTimes,
      day: DateTime(now.year, now.month, now.day - i),
      now: now,
    );
    switch (markFor(slots)) {
      case DayMark.empty:
        continue;
      case DayMark.pending:
        if (i == 0) continue;
        return streak;
      case DayMark.mixed:
        return streak;
      case DayMark.complete:
        streak += 1;
    }
  }
  return streak;
}

DayMark markFor(List<DoseSlot> slots) {
  if (slots.isEmpty) return DayMark.empty;
  final failed = slots.any(
    (slot) =>
        slot.status == SlotStatus.skipped || slot.status == SlotStatus.missed,
  );
  if (failed) return DayMark.mixed;
  final unresolved = slots.any(
    (slot) =>
        slot.status == SlotStatus.later ||
        slot.status == SlotStatus.due ||
        slot.status == SlotStatus.snoozed,
  );
  if (unresolved) return DayMark.pending;
  return DayMark.complete;
}

List<DaySummary> lastSevenDays({
  required List<Medication> medications,
  required List<DoseEvent> events,
  required DateTime now,
}) {
  final today = dateOnly(now);
  final eventsBySlot = indexEventsBySlot(events);
  final loggedTimes = _loggedTimes(events);
  return List.generate(7, (index) {
    // Local calendar days can be 23 or 25 hours long.
    final day = DateTime(today.year, today.month, today.day - 6 + index);
    final slots = _slotsForDay(
      medications: medications,
      eventsBySlot: eventsBySlot,
      loggedTimes: loggedTimes,
      day: day,
      now: now,
    );
    return DaySummary(day: day, mark: markFor(slots), slots: slots);
  });
}

/// How far ahead of its time a dose can be taken without asking first.
const earlyTakeWindow = Duration(hours: 1);

/// Whether taking a dose scheduled at [scheduledAt] now would be more than
/// [earlyTakeWindow] early, which is likely a mis-tap.
bool isEarlyTake({required DateTime scheduledAt, required DateTime now}) {
  return scheduledAt.difference(now) > earlyTakeWindow;
}
