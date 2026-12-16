import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/features/undo/undo_notice.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/widgets/storage_banner.dart';

/// Keeps Undo accessible above the full-screen alarm.
///
/// It sits in MaterialApp's builder, below the app's ScaffoldMessenger, so
/// the snack bar reaches every Scaffold: the current screen and the alarm.
final class UndoSnackBarHost extends ConsumerWidget {
  const UndoSnackBarHost({super.key});

  static const duration = Duration(seconds: 5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(undoFailureProvider, (previous, next) {
      if (next == null) return;
      ref.read(undoFailureProvider.notifier).clear();
      showStorageFailureSnackBar(context, next);
    });
    ref.listen(undoNoticeProvider, (previous, next) {
      if (previous != null && !previous.inline && next != null && next.inline) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
      if (next == null || next.inline || identical(next, previous)) return;
      final l10n = context.l10n;
      final slots = next.slots;
      final message = slots.length > 1
          ? l10n.undoRecorded(slots.length)
          : switch (next.action) {
              DoseAction.skipped => l10n.undoSkipped(
                slots.single.medication.name,
              ),
              DoseAction.taken || DoseAction.snoozed => l10n.undoTaken(
                slots.single.medication.name,
              ),
            };
      final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
      final bar = messenger.showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              if (next.adjustedTakenAt case final adjustedAt?)
                Text(l10n.lateTakeAdjusted(context.formats.clock(adjustedAt))),
            ],
          ),
          duration: duration,
          persist: false,
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () => ref.read(undoNoticeProvider.notifier).undo(next),
          ),
        ),
      );
      unawaited(
        bar.closed
            .then<void>((_) {
              if (context.mounted) {
                ref.read(undoNoticeProvider.notifier).dismissed(next);
              }
            })
            .catchError(unexpectedLogger('mamiro.undo', 'undo.dismiss')),
      );
    });
    return const SizedBox.shrink();
  }
}
