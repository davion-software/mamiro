import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/app_settings.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/schedule.dart';
import 'package:mamiro/core/slot_group.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/features/undo/undo_notice.dart';
import 'package:mamiro/services/app_providers.dart';
import 'package:mamiro/services/async_combine.dart';

@immutable
final class AlarmState {
  const AlarmState({
    required this.slot,
    required this.settings,
    required this.now,
    this.slots = const [],
    this.dueSlots = const [],
    this.usesSample = false,
    this.actionFailure,
  });

  /// The dose on screen.
  final DoseSlot slot;

  /// All doses at the active scheduled time, including completed and snoozed.
  final List<DoseSlot> slots;

  /// Only doses eligible for confirmation in this group.
  final List<DoseSlot> dueSlots;
  final AppSettings settings;
  final DateTime now;
  final bool usesSample;
  final StorageFailure? actionFailure;

  String get sessionId =>
      slot.isTest ? testAlarmSlotKey : minuteStamp(slot.scheduledAt);
  bool get grouped => slots.length > 1;
  DateTime get alertTime => slot.snoozeUntil ?? slot.scheduledAt;
  int get lateMinutes => now.difference(alertTime).inMinutes;

  bool sameReview(AlarmState other) => listEquals(_review, other._review);

  List<(String, String, String)> get _review => [
    for (final dose in dueSlots)
      (dose.id, dose.medication.name, dose.medication.dosage),
  ];

  AlarmState copyWith({DoseSlot? selected, StorageFailure? actionFailure}) {
    return AlarmState(
      slot: selected ?? slot,
      slots: slots,
      dueSlots: dueSlots,
      settings: settings,
      now: now,
      actionFailure: actionFailure,
    );
  }
}

final class AlarmNotifier extends Notifier<AsyncValue<AlarmState?>> {
  Timer? _refreshTimer;
  String? _selectedId;
  bool _recording = false;
  // Drift can refresh a watched query after a rollback. Keep the error
  // attached to this dose until the next intent or a change of dose.
  StorageFailure? _failure;

  @override
  AsyncValue<AlarmState?> build() {
    ref.onDispose(_cancelRefresh);
    ref.watch(currentMinuteProvider);
    final now = ref.watch(clockProvider).now();
    final testAlarm = ref.watch(testAlarmProvider);
    return combineAsync3(
      ref.watch(medicationsProvider),
      ref.watch(doseEventsProvider),
      ref.watch(settingsProvider),
    ).whenData((results) {
      return foldResults3(
        first: results.$1,
        second: results.$2,
        third: results.$3,
        onErr: (_) => _storageUnavailable(),
        onOk: (medications, events, settings) {
          _armRefresh(medications, events, now);
          final due = _dueAlarm(settings, medications, events, now);
          if (!testAlarm) return due;
          if (due == null) return _testAlarm(medications, settings, now);
          // Real doses always preempt a test, even when both fire together.
          scheduleMicrotask(() {
            if (ref.mounted) ref.read(testAlarmProvider.notifier).stop();
          });
          return due;
        },
      );
    });
  }

  AlarmState? _storageUnavailable() {
    _cancelRefresh();
    return null;
  }

  AlarmState _testAlarm(
    List<Medication> medications,
    AppSettings settings,
    DateTime now,
  ) {
    return AlarmState(
      usesSample: medications.isEmpty,
      slot: DoseSlot(
        medication: medications.isEmpty
            ? const Medication.sample()
            : medications.first,
        scheduledAt: now,
        status: SlotStatus.due,
        isTest: true,
      ),
      settings: settings,
      now: now,
    );
  }

  void _armRefresh(
    List<Medication> medications,
    List<DoseEvent> events,
    DateTime now,
  ) {
    _cancelRefresh();
    final next = nextAlarmChange(
      medications: medications,
      events: events,
      now: now,
    );
    _refreshTimer = Timer(next.difference(now), () {
      _refreshTimer = null;
      if (!ref.mounted) return;
      ref.invalidateSelf();
    });
  }

  void _cancelRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  void select(String slotId) {
    final alarm = state.value;
    if (alarm == null || _recording) return;
    final next = alarm.dueSlots.where((s) => s.id == slotId).firstOrNull;
    if (next == null) return;
    _failure = null;
    _selectedId = next.id;
    state = AsyncData(alarm.copyWith(selected: next));
  }

  void take(String slotId) => _act(slotId, DoseAction.taken);
  void skip(String slotId) => _act(slotId, DoseAction.skipped);
  void snooze(String slotId) => _act(slotId, DoseAction.snoozed);

  void takeAll(AlarmState reviewed) {
    final current = state.value;
    // Never silently extend an open confirmation to a newly due dose.
    if (current == null ||
        current.dueSlots.length < 2 ||
        !current.sameReview(reviewed)) {
      return;
    }
    _act(current.slot.id, DoseAction.taken, all: true);
  }

  void _act(String id, DoseAction action, {bool all = false}) {
    final alarm = state.value;
    if (alarm == null || alarm.slot.id != id || _recording) return;
    if (alarm.slot.isTest) {
      ref.read(testAlarmProvider.notifier).stop();
      return;
    }
    _failure = null;
    _recording = true;
    unawaited(
      _record(alarm, action, all: all)
          .whenComplete(() {
            _recording = false;
          })
          .catchError(unexpectedLogger('mamiro.alarm', 'alarm.intent')),
    );
  }

  Future<void> _record(
    AlarmState alarm,
    DoseAction action, {
    required bool all,
  }) async {
    final now = ref.read(clockProvider).now();
    final slots = all ? alarm.dueSlots : [alarm.slot];
    final nextId = ref.read(idGeneratorProvider);
    final repository = ref.read(mamiroRepositoryProvider);
    final result = all
        ? await repository.recordTakenGroup([
            for (final slot in slots)
              slot.toEvent(id: nextId(), at: now, action: action),
          ])
        : await repository.recordSlot(
            slot: alarm.slot,
            action: action,
            now: now,
            eventId: nextId(),
            snoozeMinutes: alarm.settings.snoozeMinutes,
          );
    if (!ref.mounted) return;
    switch (result) {
      case Ok():
        if (action != DoseAction.snoozed) {
          ref.read(undoNoticeProvider.notifier).recorded(slots, action);
        }
      case Err(:final failure):
        logFailure('mamiro.alarm', failure);
        final current = state.value;
        if (current != null && current.slot.id == alarm.slot.id) {
          _selectedId = current.slot.id;
          _failure = failure;
          state = AsyncData(current.copyWith(actionFailure: failure));
        }
    }
  }

  AlarmState? _dueAlarm(
    AppSettings settings,
    List<Medication> medications,
    List<DoseEvent> events,
    DateTime now,
  ) {
    final index = indexEventsBySlot(events);
    // Yesterday's late doses can still be within the two-hour window.
    final slots = [
      for (final day in [
        if (now.hour < missAfter.inHours)
          DateTime(now.year, now.month, now.day - 1),
        now,
      ])
        ...slotsForDay(
          medications: medications,
          events: const [],
          eventsBySlot: index,
          day: day,
          now: now,
        ),
    ];
    for (final group in groupByTime(slots)) {
      final due = group.slots.where((s) => s.status == SlotStatus.due).toList();
      if (due.isEmpty) continue;
      final selected = due.where((s) => s.id == _selectedId).firstOrNull;
      if (selected == null) _failure = null;
      _selectedId = selected?.id;
      return AlarmState(
        slot: selected ?? due.first,
        actionFailure: _failure,
        slots: List.unmodifiable(group.slots),
        dueSlots: List.unmodifiable(due),
        settings: settings,
        now: now,
      );
    }
    _selectedId = null;
    _failure = null;
    return null;
  }
}

final alarmNotifierProvider =
    NotifierProvider<AlarmNotifier, AsyncValue<AlarmState?>>(AlarmNotifier.new);
