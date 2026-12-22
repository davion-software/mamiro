import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/features/undo/undo_notice.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

/// Taken and skipped doses as quiet single lines, each one undoable.
final class DoneList extends ConsumerWidget {
  const DoneList({required this.slots, required this.onUndo, super.key});

  final List<DoseSlot> slots;
  final ValueChanged<String> onUndo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(undoNoticeProvider);
    final slotIds = {for (final slot in slots) slot.id};
    final recent =
        notice != null &&
            notice.inline &&
            notice.slots.every((d) => slotIds.contains(d.id))
        ? notice
        : null;
    final highlight = {
      if (recent != null)
        for (final slot in recent.slots) slot.id,
    };
    final l10n = context.l10n;
    final c = context.colors;
    return PaperCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (recent != null &&
              (recent.slots.length > 1 || recent.adjustedTakenAt != null))
            Semantics(
              liveRegion: true,
              child: ColoredBox(
                color: c.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (recent.slots.length > 1) ...[
                        Text(
                          l10n.undoRecorded(recent.slots.length),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TextButton(
                          onPressed: () => ref
                              .read(undoNoticeProvider.notifier)
                              .undo(recent),
                          child: Text(l10n.undoGroup(recent.slots.length)),
                        ),
                      ],
                      if (recent.adjustedTakenAt case final adjusted?)
                        Text(
                          l10n.lateTakeAdjusted(
                            context.formats.clock(adjusted),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          for (final (index, slot) in slots.indexed) ...[
            if (index > 0) Divider(height: 1, color: c.line),
            Semantics(
              key: ValueKey(slot.id),
              liveRegion: highlight.contains(slot.id),
              child: Ink(
                color: highlight.contains(slot.id)
                    ? (slot.status == SlotStatus.taken
                          ? c.successContainer
                          : c.dangerContainer)
                    : c.surface,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 4, 4),
                  child: _DoneRow(
                    slot: slot,
                    onUndo: onUndo,
                    highlight: highlight.contains(slot.id),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

final class _DoneRow extends StatelessWidget {
  const _DoneRow({
    required this.slot,
    required this.onUndo,
    required this.highlight,
  });
  final bool highlight;

  final DoseSlot slot;
  final ValueChanged<String> onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final med = slot.medication;
    final taken = slot.status == SlotStatus.taken;
    final resolvedAt = slot.resolvedAt;
    final status = taken && resolvedAt != null
        ? l10n.doneTakenAt(context.formats.clock(resolvedAt))
        : taken
        ? l10n.statusTaken
        : l10n.statusSkipped;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(
          taken ? Icons.check_circle_rounded : Icons.block,
          color: taken ? context.colors.success : context.colors.danger,
          size: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(
              spacing: highlight ? 2 : 8,
              runSpacing: 3,
              crossAxisAlignment: highlight
                  ? WrapCrossAlignment.start
                  : WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: highlight ? double.infinity : null,
                  child: Text(
                    med.name,
                    style: textTheme.titleMedium?.copyWith(fontSize: 15),
                  ),
                ),
                Text(
                  status,
                  style: textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        TextButton(onPressed: () => onUndo(slot.id), child: Text(l10n.undo)),
      ],
    );
  }
}
