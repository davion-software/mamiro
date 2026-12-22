import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/services/app_providers.dart';

/// Doses just taken or skipped, offered for a moment to be undone.
@immutable
final class RecordedDoses {
  const RecordedDoses({
    required this.slots,
    required this.action,
    this.adjustedTakenAt,
    this.inline = false,
  });

  final List<DoseSlot> slots;
  final DoseAction action;
  final DateTime? adjustedTakenAt;
  final bool inline;
}

/// Surfaces a storage failure when an undo write cannot be persisted.
final class UndoFailureNotifier extends Notifier<StorageFailure?> {
  @override
  StorageFailure? build() => null;

  void report(StorageFailure failure) {
    logFailure('mamiro.undo', failure);
    state = failure;
  }

  void clear() => state = null;
}

final undoFailureProvider =
    NotifierProvider<UndoFailureNotifier, StorageFailure?>(
      UndoFailureNotifier.new,
    );

/// The latest successful Take or Skip from Today or the in-app alarm.
/// Today highlights the recorded rows. Alarms offer Undo over the overlay.
final class UndoNoticeNotifier extends Notifier<RecordedDoses?> {
  Timer? _expiry;
  final _undoing = Set<RecordedDoses>.identity();

  @override
  RecordedDoses? build() {
    ref.onDispose(_cancelExpiry);
    return null;
  }

  void _cancelExpiry() {
    _expiry?.cancel();
    _expiry = null;
  }

  void recorded(
    List<DoseSlot> slots,
    DoseAction action, {
    DateTime? adjustedTakenAt,
    bool inline = false,
  }) {
    if (slots.isEmpty) return;
    _cancelExpiry();
    final notice = RecordedDoses(
      inline: inline,
      slots: List.unmodifiable(slots),
      action: action,
      adjustedTakenAt: adjustedTakenAt,
    );
    state = notice;
    if (inline) {
      _expiry = Timer(const Duration(seconds: 5), () => dismissed(notice));
    }
  }

  void dismissed(RecordedDoses notice) {
    if (!identical(state, notice)) return;
    _cancelExpiry();
    state = null;
  }

  /// Reverts exactly [doses]. A dose no longer taken or skipped is left
  /// alone, and undoing a Take puts the pill back.
  void undo(RecordedDoses doses) {
    if (!_undoing.add(doses)) return;
    dismissed(doses);
    unawaited(
      _undo(doses).catchError(unexpectedLogger('mamiro.undo', 'undo.intent')),
    );
  }

  Future<void> _undo(RecordedDoses doses) async {
    final repository = ref.read(mamiroRepositoryProvider);
    try {
      final result = await repository.undoSlots(
        slots: doses.slots,
        now: ref.read(clockProvider).now(),
      );
      if (!ref.mounted) return;
      if (result case Err(:final failure)) {
        ref.read(undoFailureProvider.notifier).report(failure);
      }
    } finally {
      _undoing.remove(doses);
    }
  }
}

final undoNoticeProvider = NotifierProvider<UndoNoticeNotifier, RecordedDoses?>(
  UndoNoticeNotifier.new,
);
