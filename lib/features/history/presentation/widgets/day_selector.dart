import 'package:flutter/material.dart';
import 'package:mamiro/core/day_summary.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

final class DaySelector extends StatelessWidget {
  const DaySelector({
    required this.days,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<DaySummary> days;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 5,
      children: [
        for (final day in days)
          Expanded(
            child: _DayButton(
              summary: day,
              selected: selected == day.day,
              onTap: () => onSelected(day.day),
            ),
          ),
      ],
    );
  }
}

final class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.summary,
    required this.selected,
    required this.onTap,
  });

  final DaySummary summary;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final styles = Theme.of(context).textTheme;
    final formats = context.formats;
    final copy = context.l10n;
    final date = summary.day;
    final (icon, color, label) = switch (summary.mark) {
      DayMark.complete => (
        Icons.check_circle_rounded,
        c.success,
        copy.legendComplete,
      ),
      DayMark.mixed => (
        summary.slots.any((slot) => slot.status == SlotStatus.missed)
            ? Icons.cancel_outlined
            : Icons.remove_circle_outline_rounded,
        c.danger,
        copy.legendMixed,
      ),
      DayMark.pending => (
        Icons.schedule_rounded,
        c.primary,
        copy.legendPending,
      ),
      DayMark.empty => (
        Icons.horizontal_rule_rounded,
        c.inkSoft,
        copy.legendEmpty,
      ),
    };
    return Semantics(
      button: true,
      selected: selected,
      label: '${formats.longDate(date)}, $label',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? c.accent : c.surface,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Column(
              spacing: 3,
              children: [
                Text(
                  formats.weekdayNarrow(date.weekday),
                  style: styles.labelSmall?.copyWith(
                    color: selected ? c.onAccent : c.inkSoft,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${date.day}',
                    style: styles.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: selected ? c.onAccent : c.primary,
                    ),
                  ),
                ),
                Icon(icon, size: 16, color: selected ? c.onAccent : color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
