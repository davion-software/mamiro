import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/features/alarm/presentation/alarm_notifier.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';

void showAlarmSheet(
  BuildContext context,
  AlarmState alarm,
  AlarmNotifier actions, {
  required bool review,
}) {
  unawaited(
    showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          isScrollControlled: true,
          builder: (_) => _AlarmSheet(alarm: alarm, review: review),
        )
        .then<void>((result) {
          if (!context.mounted || result == null) return;
          if (review) {
            actions.takeAll(alarm);
          } else {
            actions.select(result);
          }
        })
        .catchError(unexpectedLogger('mamiro.alarm', 'alarm.sheet')),
  );
}

final class _AlarmSheet extends ConsumerWidget {
  const _AlarmSheet({required this.alarm, required this.review});
  final AlarmState alarm;
  final bool review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(alarmNotifierProvider, (_, next) {
      final live = next.value;
      if (live != null &&
          !live.sameReview(alarm) &&
          ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    });
    final slots = review ? alarm.dueSlots : alarm.slots;
    final n = slots.length;
    final l10n = context.l10n;
    return SafeArea(
      top: false,
      child: ListView.builder(
        shrinkWrap: true,
        padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 14),
        itemCount: n + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _SheetHeader(alarm: alarm, review: review);
          }
          if (index == n + 1) {
            return review
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: () =>
                            Navigator.pop(context, alarm.sessionId),
                        icon: const Icon(Icons.done_all_rounded),
                        label: Text(
                          l10n.alarmConfirm(n),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(l10n.alarmBack),
                      ),
                    ],
                  )
                : const SizedBox.shrink();
          }
          final slot = slots[index - 1];
          return _DoseRow(
            slot: slot,
            review: review,
            selected: slot.id == alarm.slot.id,
          );
        },
      ),
    );
  }
}

final class _DoseRow extends StatelessWidget {
  const _DoseRow({
    required this.slot,
    required this.review,
    required this.selected,
  });
  final DoseSlot slot;
  final bool review;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final med = slot.medication;
    final large = MediaQuery.textScalerOf(context).scale(16) > 19;
    final active = selected && !review;
    final status = switch (slot.status) {
      SlotStatus.taken => l10n.statusTaken,
      SlotStatus.skipped => l10n.statusSkipped,
      SlotStatus.snoozed => l10n.statusSnoozedUntil(
        context.formats.clock(slot.snoozeUntil!),
      ),
      _ => null,
    };
    return Padding(
      padding: EdgeInsets.only(bottom: review ? 0 : 8),
      child: Material(
        color: review
            ? colors.surface
            : active
            ? colors.accentContainer
            : colors.muted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: active
              ? BorderSide(color: colors.accent, width: 1.5)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: review || status != null
              ? null
              : () => Navigator.pop(context, slot.id),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: review ? 0 : 12,
              vertical: 12,
            ),
            child: Row(
              spacing: 12,
              children: [
                CircleAvatar(
                  backgroundColor: review ? colors.muted : colors.surface,
                  radius: 25,
                  child: PillGlyph(
                    shape: med.shape,
                    color: med.color,
                    size: 40,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        med.name,
                        style: text.titleMedium?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (!review || large)
                        Text(med.dosage, style: text.bodyMedium),
                      if (status != null) Text(status, style: text.labelLarge),
                    ],
                  ),
                ),
                if (review && !large)
                  Flexible(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        med.dosage,
                        style: text.titleMedium?.copyWith(
                          color: colors.inkSoft,
                        ),
                      ),
                    ),
                  )
                else if (!review && status == null)
                  if (active && !large)
                    Text(
                      l10n.alarmCurrent,
                      style: text.labelLarge?.copyWith(
                        color: colors.onAccentContainer,
                      ),
                    )
                  else
                    Icon(
                      active
                          ? Icons.radio_button_checked
                          : Icons.chevron_right_rounded,
                      color: colors.primary,
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.alarm, required this.review});
  final AlarmState alarm;
  final bool review;
  @override
  Widget build(BuildContext context) {
    final n = alarm.dueSlots.length;
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final l10n = context.l10n;
    final time = context.formats.clock(alarm.slot.scheduledAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Chip(
                avatar: Icon(
                  Icons.schedule_rounded,
                  size: 18,
                  color: colors.primary,
                ),
                backgroundColor: colors.accentContainer,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                label: Text(
                  l10n.alarmTime(time),
                  style: text.labelLarge?.copyWith(color: colors.primary),
                ),
              ),
            ),

            if (!review)
              IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                style: IconButton.styleFrom(backgroundColor: colors.muted),
                icon: const Icon(Icons.close_rounded),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          review ? l10n.alarmReview(n) : l10n.alarmChoose,
          style: text.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 26,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          review ? l10n.alarmReviewBody : l10n.alarmChooseHelp,
          style: text.bodyLarge?.copyWith(color: colors.inkSoft),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}
