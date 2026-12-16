import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/schedule.dart';
import 'package:mamiro/core/slot_group.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/features/undo/undo_notice.dart';
import 'package:mamiro/data/repository.dart';
import 'package:mamiro/services/app_providers.dart';
import 'package:mamiro/services/async_combine.dart';

typedef _DoseWrite = ({
  List<String> ids,
  DoseAction action,
  DateTime at,
  bool adjusted,
});

@immutable
final class TodayState {
  const TodayState({
    required this.now,
    required this.allSlots,
    required this.due,
    required this.next,
    required this.later,
    required this.done,
    required this.refillSoon,
    required this.hasMedications,
    required this.showBanner,
    this.failure,
    this.actionFailure,
    this.failedCounts = const {},
  });

  factory TodayState.fromCabinet({
    required List<Medication> medications,
    required List<DoseEvent> events,
    required bool showBanner,
    required DateTime now,
    StorageFailure? failure,
  }) {
    final slots = slotsForDay(
      medications: medications,
      events: events,
      day: now,
      now: now,
    );
    final waiting = <DoseSlot>[];
    final upcoming = <DoseSlot>[];
    final done = <DoseSlot>[];
    for (final slot in slots) {
      switch (slot.status) {
        case SlotStatus.due:
        case SlotStatus.missed:
        case SlotStatus.snoozed:
          waiting.add(slot);
        case SlotStatus.later:
          upcoming.add(slot);
        case SlotStatus.taken:
        case SlotStatus.skipped:
          done.add(slot);
      }
    }
    final upcomingGroups = groupByTime(upcoming);
    return TodayState(
      now: now,
      allSlots: slots,
      due: groupByTime(waiting),
      next: upcomingGroups.firstOrNull,
      later: upcomingGroups.skip(1).toList(growable: false),
      done: done,
      refillSoon: medications.where((item) => item.needsRefill).toList(),
      hasMedications: medications.isNotEmpty,
      showBanner: showBanner,
      failure: failure,
    );
  }

  factory TodayState.unavailable(DateTime now, StorageFailure failure) {
    return TodayState(
      now: now,
      allSlots: const [],
      due: const [],
      next: null,
      later: const [],
      done: const [],
      refillSoon: const [],
      hasMedications: false,
      showBanner: false,
      failure: failure,
    );
  }

  final DateTime now;
  final List<DoseSlot> allSlots;

  /// Due, missed, and snoozed doses, by scheduled time.
  final List<SlotGroup> due;

  /// The next doses still to come today.
  final SlotGroup? next;
  final List<SlotGroup> later;
  final List<DoseSlot> done;
  final List<Medication> refillSoon;
  final bool hasMedications;
  final bool showBanner;
  final StorageFailure? failure;
  final StorageFailure? actionFailure;
  final Map<String, int> failedCounts;

  /// Round up so a dose seconds away still shows one minute remaining.
  int? get minutesUntilNext {
    final remaining = next?.time.difference(now);
    if (remaining == null) return null;
    return (remaining.inMicroseconds / Duration.microsecondsPerMinute).ceil();
  }

  Set<String> get _openIds => {
    for (final slot in allSlots)
      if (slot.status != SlotStatus.taken && slot.status != SlotStatus.skipped)
        slot.id,
  };

  int get takenCount =>
      done.where((slot) => slot.status == SlotStatus.taken).length;

  int get waitingCount => due.fold(0, (sum, group) => sum + group.slots.length);

  TodayState copyWith({
    StorageFailure? actionFailure,
    Map<String, int>? failedCounts,
  }) {
    return TodayState(
      now: now,
      allSlots: allSlots,
      due: due,
      next: next,
      later: later,
      done: done,
      refillSoon: refillSoon,
      hasMedications: hasMedications,
      showBanner: showBanner,
      failure: failure,
      actionFailure: actionFailure,
      failedCounts: failedCounts ?? this.failedCounts,
    );
  }
}

final class TodayNotifier extends Notifier<AsyncValue<TodayState>> {
  final _failed = <String, _DoseWrite>{};
  final _saving = <String>{};

  Map<String, int> get _counts => Map.unmodifiable(
    _failed.map((id, write) => MapEntry(id, write.ids.length)),
  );

  @override
  AsyncValue<TodayState> build() {
    final now =
        ref.watch(currentMinuteProvider).value ??
        ref.watch(clockProvider).now();
    return combineAsync3(
      ref.watch(medicationsProvider),
      ref.watch(doseEventsProvider),
      ref.watch(settingsProvider),
    ).whenData((results) {
      return foldResults3(
        first: results.$1,
        second: results.$2,
        third: results.$3,
        onErr: (failure) => TodayState.unavailable(now, failure),
        onOk: (medications, events, settings) {
          final current = TodayState.fromCabinet(
            medications: medications,
            events: events,
            showBanner: settings.banners,
            now: now,
          );
          if (_failed.isEmpty) return current;
          final open = current._openIds;
          _failed.removeWhere((_, write) => !write.ids.every(open.contains));
          return current.copyWith(failedCounts: _counts);
        },
      );
    });
  }

  /// Logs the dose as taken at [takenAt], or now when it is null.
  void take(String slotId, {DateTime? takenAt, bool timeAdjusted = false}) {
    unawaited(
      _recordAll(
        [slotId],
        DoseAction.taken,
        at: takenAt,
        timeAdjusted: timeAdjusted,
      ).catchError(unexpectedLogger('mamiro.today', 'today.intent')),
    );
  }

  void skip(String slotId) {
    unawaited(
      _recordAll(
        [slotId],
        DoseAction.skipped,
      ).catchError(unexpectedLogger('mamiro.today', 'today.intent')),
    );
  }

  void takeAll(
    List<String> slotIds, {
    DateTime? takenAt,
    bool timeAdjusted = false,
  }) {
    unawaited(
      _recordAll(
        slotIds,
        DoseAction.taken,
        at: takenAt,
        timeAdjusted: timeAdjusted,
      ).catchError(unexpectedLogger('mamiro.today', 'today.intent')),
    );
  }

  void undo(String slotId) {
    unawaited(
      _undo(slotId)
          .catchError(unexpectedLogger('mamiro.today', 'today.intent')),
    );
  }

  void restock(String medicationId, int count) {
    if (count <= 0) return;
    unawaited(
      _write(
        (repository) => repository.addPills(
          medicationId: medicationId,
          count: count,
          now: ref.read(clockProvider).now(),
        ),
      ).catchError(unexpectedLogger('mamiro.today', 'today.intent')),
    );
  }

  void retry(String slotId) {
    final write = _failed[slotId];
    if (write == null) return;
    unawaited(
      _recordAll(
        write.ids,
        write.action,
        at: write.at,
        timeAdjusted: write.adjusted,
      ).catchError(unexpectedLogger('mamiro.today', 'today.retry')),
    );
  }

  void clearActionFailure() {
    final current = state.value;
    if (current == null || current.actionFailure == null) return;
    state = AsyncData(current.copyWith());
  }

  /// Retry the original time and selection, never half of a failed group.
  Future<void> _recordAll(
    List<String> slotIds,
    DoseAction action, {
    DateTime? at,
    bool timeAdjusted = false,
  }) async {
    final current = state.value;
    if (current == null || slotIds.isEmpty) return;
    final requested = slotIds.toSet();
    if (requested.any(_saving.contains)) return;
    final open = current._openIds;
    if (!requested.every(open.contains)) return;
    final slots = [
      for (final slot in current.allSlots)
        if (requested.contains(slot.id)) slot,
    ];
    if (slots.isEmpty) return;
    assert(
      slots.length == 1 || action == DoseAction.taken,
      'Only taken doses may be recorded as a group',
    );
    final recordedIds = [for (final slot in slots) slot.id];
    final when = at ?? ref.read(clockProvider).now();
    final repository = ref.read(mamiroRepositoryProvider);
    final id = ref.read(idGeneratorProvider);
    _saving.addAll(recordedIds);
    try {
      final result = slots.length == 1
          ? await repository.recordSlot(
              slot: slots.single,
              action: action,
              now: when,
              eventId: id(),
            )
          : await repository.recordTakenGroup([
              for (final slot in slots)
                slot.toEvent(id: id(), at: when, action: action),
            ]);
      if (!ref.mounted) return;
      final latest = state.value;
      if (latest == null) return;
      final hadFailures = _failed.isNotEmpty;
      _failed.removeWhere((_, write) => write.ids.any(recordedIds.contains));
      if (result case Err(:final failure)) {
        logFailure('mamiro.today', failure);
        if (recordedIds.every(latest._openIds.contains)) {
          _failed[slots.first.id] = (
            ids: List.unmodifiable(recordedIds),
            action: action,
            at: when,
            adjusted: timeAdjusted,
          );
        }
        state = AsyncData(latest.copyWith(failedCounts: _counts));
        return;
      }
      if (hadFailures) {
        state = AsyncData(latest.copyWith(failedCounts: _counts));
      }
      ref
          .read(undoNoticeProvider.notifier)
          .recorded(
            slots,
            action,
            inline: true,
            adjustedTakenAt: timeAdjusted ? when : null,
          );
    } finally {
      _saving.removeAll(recordedIds);
    }
  }

  Future<void> _undo(String slotId) async {
    if (_saving.contains(slotId)) return;
    final slot = state.value?.allSlots
        .where((item) => item.id == slotId)
        .firstOrNull;
    if (slot == null ||
        (slot.status != SlotStatus.taken &&
            slot.status != SlotStatus.skipped)) {
      return;
    }
    _saving.add(slotId);
    try {
      await _write(
        (repository) => repository.undoSlots(
          slots: [slot],
          now: ref.read(clockProvider).now(),
        ),
        onSuccess: () {
          final notice = ref.read(undoNoticeProvider);
          if (notice != null && notice.slots.any((item) => item.id == slotId)) {
            ref.read(undoNoticeProvider.notifier).dismissed(notice);
          }
        },
      );
    } finally {
      _saving.remove(slotId);
    }
  }

  Future<void> _write(
    Future<Result<void, StorageFailure>> Function(MamiroRepository repository)
    write, {
    void Function()? onSuccess,
  }) async {
    final result = await write(ref.read(mamiroRepositoryProvider));
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) return;
    switch (result) {
      case Ok():
        onSuccess?.call();
      case Err(:final failure):
        logFailure('mamiro.today', failure);
        state = AsyncData(current.copyWith(actionFailure: failure));
    }
  }
}

final todayNotifierProvider =
    NotifierProvider<TodayNotifier, AsyncValue<TodayState>>(TodayNotifier.new);
