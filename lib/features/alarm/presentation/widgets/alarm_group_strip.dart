import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/features/alarm/presentation/alarm_notifier.dart';
import 'package:mamiro/features/alarm/presentation/widgets/alarm_sheet.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';

final class AlarmGroupStrip extends StatelessWidget {
  const AlarmGroupStrip({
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
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final l10n = context.l10n;
    final n = alarm.slots.length;
    final time = context.formats.clock(alarm.slot.scheduledAt);
    final large = MediaQuery.textScalerOf(context).scale(14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 5,
          children: [
            Text(
              l10n.alarmTime(time),
              style: text.titleMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (n > 3 || large > 18)
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                iconAlignment: IconAlignment.end,
                onPressed: () =>
                    showAlarmSheet(context, alarm, actions, review: false),
                icon: const Icon(Icons.chevron_right_rounded),
                label: Text(l10n.alarmShow(n)),
              )
            else
              Text(
                l10n.alarmPending(alarm.dueSlots.length),
                style: text.bodyMedium?.copyWith(
                  color: colors.inkSoft,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        if (n <= 3) SizedBox(height: compact ? 5 : 11),
        SizedBox(
          height: (compact ? 54 : 67) + large * 2.8,
          child: LayoutBuilder(
            builder: (context, box) {
              final minWidth = math.max<double>(92, large * 7.4);
              final extent = math.max(
                minWidth,
                (box.maxWidth + 8) / math.min(n, n > 3 ? 3.17 : 3),
              );
              final index = alarm.slots.indexOf(alarm.slot);
              final offset = (extent * (index + .5) - box.maxWidth / 2).clamp(
                0.0,
                math.max(0.0, n * extent - 8 - box.maxWidth),
              );
              return _DoseList(
                key: ValueKey((alarm.slot.id, extent, n)),
                alarm: alarm,
                onSelect: actions.select,
                extent: extent,
                offset: offset.toDouble(),
                compact: compact,
              );
            },
          ),
        ),
        SizedBox(height: compact ? 10 : 22),
      ],
    );
  }
}

final class _DoseList extends StatefulWidget {
  const _DoseList({
    required this.alarm,
    required this.onSelect,
    required this.extent,
    required this.offset,
    required this.compact,
    super.key,
  });
  final AlarmState alarm;
  final ValueChanged<String> onSelect;
  final double extent;
  final double offset;
  final bool compact;

  @override
  State<_DoseList> createState() => _DoseListState();
}

final class _DoseListState extends State<_DoseList> {
  late final _controller = ScrollController(
    initialScrollOffset: widget.offset,
    keepScrollOffset: false,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alarm = widget.alarm;
    return ListView.separated(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      itemCount: alarm.slots.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final dose = alarm.slots[index];
        final med = dose.medication;
        final selected = dose.id == alarm.slot.id;
        final colors = context.colors;
        return SizedBox(
          width: widget.extent - 8,
          child: Semantics(
            selected: selected,
            button: true,
            enabled: dose.status == SlotStatus.due,
            child: Material(
              color: selected ? colors.accentContainer : colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(21),
                side: selected
                    ? BorderSide(width: 2, color: colors.accent)
                    : BorderSide.none,
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: dose.status == SlotStatus.due
                    ? () => widget.onSelect(dose.id)
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 4,
                    children: [
                      PillGlyph(
                        shape: med.shape,
                        color: med.color,
                        size: widget.compact ? 30 : 38,
                      ),
                      Text(
                        med.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          height: 1.2,
                        ),
                      ),
                      AlarmDoseStatus(dose: dose, selected: selected),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

final class AlarmDoseStatus extends StatelessWidget {
  const AlarmDoseStatus({
    required this.dose,
    required this.selected,
    super.key,
  });
  final DoseSlot dose;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final (label, color, icon) = switch (dose.status) {
      SlotStatus.taken => (
        l10n.statusTaken,
        colors.success,
        Icons.check_circle_rounded,
      ),
      SlotStatus.skipped => (
        l10n.statusSkipped,
        colors.danger,
        Icons.close_rounded,
      ),
      SlotStatus.snoozed => (
        context.formats.clock(dose.snoozeUntil!),
        colors.onAccentContainer,
        Icons.snooze_rounded,
      ),
      _ => (
        dose.medication.dosage,
        selected ? colors.onAccentContainer : colors.inkSoft,
        null,
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        if (icon != null) Icon(icon, color: color, size: 15),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            semanticsLabel: dose.status == SlotStatus.snoozed
                ? l10n.statusSnoozedUntil(label)
                : null,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: color, fontSize: 13, height: 1.2),
          ),
        ),
      ],
    );
  }
}
