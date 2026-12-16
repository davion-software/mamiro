import 'package:flutter/material.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/features/alarm/presentation/alarm_notifier.dart';
import 'package:mamiro/features/alarm/presentation/widgets/alarm_sheet.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

final class AlarmActions extends StatelessWidget {
  const AlarmActions({
    required this.alarm,
    required this.actions,
    required this.compact,
    super.key,
  });
  final AlarmState alarm;
  final AlarmNotifier actions;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final slot = alarm.slot;
    final l10n = context.l10n;
    final colors = context.colors;
    final count = alarm.dueSlots.length;
    final deferred = alarm.slots
        .where((s) => s.status == SlotStatus.snoozed)
        .firstOrNull;
    final text = Theme.of(context).textTheme;
    final label = slot.isTest
        ? l10n.alarmTestStop
        : alarm.grouped
        ? l10n.alarmTaken(slot.medication.name)
        : l10n.takeEarly;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (alarm.actionFailure case final failure?)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.formats.storageFailure(failure),
              style: text.bodyMedium?.copyWith(color: colors.danger),
              textAlign: TextAlign.center,
            ),
          ),
        FilledButton.icon(
          onPressed: () => actions.take(slot.id),
          style: FilledButton.styleFrom(
            minimumSize: Size(0, compact ? 50 : 60),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            textStyle: text.titleMedium?.copyWith(
              fontSize: compact ? 16 : 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          icon: Icon(
            slot.isTest
                ? Icons.notifications_off_outlined
                : Icons.check_rounded,
            size: 24,
          ),
          label: Text(label, textAlign: TextAlign.center),
        ),
        if (!slot.isTest) ...[
          SizedBox(height: compact ? 6 : 11),
          _SecondaryActions(alarm: alarm, actions: actions, compact: compact),
        ],
        if (count > 1)
          Padding(
            padding: EdgeInsets.only(top: compact ? 0 : 6),
            child: TextButton.icon(
              onPressed: () =>
                  showAlarmSheet(context, alarm, actions, review: true),
              icon: const Icon(Icons.done_all_rounded),
              label: Text(
                l10n.alarmRecordGroup(count),
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(
                  color: colors.primary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          )
        else if (deferred != null && deferred.snoozeUntil != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              l10n.alarmDeferred(
                deferred.medication.name,
                context.formats.clock(deferred.snoozeUntil!),
              ),
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: colors.inkSoft),
            ),
          ),
      ],
    );
  }
}

final class _SecondaryActions extends StatelessWidget {
  const _SecondaryActions({
    required this.alarm,
    required this.actions,
    required this.compact,
  });
  final AlarmState alarm;
  final AlarmNotifier actions;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final style = FilledButton.styleFrom(
      backgroundColor: colors.surface,
      foregroundColor: colors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      minimumSize: Size(0, compact ? 48 : 54),
      textStyle: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontSize: compact ? 14 : 15, fontWeight: FontWeight.w800),
    );
    final snooze = FilledButton.icon(
      style: style,
      onPressed: () => actions.snooze(alarm.slot.id),
      icon: const Icon(Icons.snooze_rounded, size: 20),
      label: Text(
        l10n.alarmSnooze(alarm.settings.snoozeMinutes),
        textAlign: TextAlign.center,
      ),
    );
    final skip = FilledButton.icon(
      style: style.copyWith(
        foregroundColor: WidgetStatePropertyAll(colors.inkSoft),
      ),
      onPressed: () => actions.skip(alarm.slot.id),
      icon: const Icon(Icons.close_rounded, size: 20),
      label: Text(l10n.skipAction, textAlign: TextAlign.center),
    );
    if (MediaQuery.textScalerOf(context).scale(15) > 19) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [snooze, skip],
      );
    }
    return Row(
      spacing: 10,
      children: [
        Expanded(flex: 5, child: snooze),
        Expanded(flex: 3, child: skip),
      ],
    );
  }
}
