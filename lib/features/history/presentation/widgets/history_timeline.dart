import 'package:flutter/material.dart';
import 'package:mamiro/core/day_summary.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/slot_group.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';

final class TimelineHeading extends StatelessWidget {
  const TimelineHeading({required this.summary, required this.now, super.key});

  final DaySummary summary;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    final taken = summary.slots
        .where((slot) => slot.status == SlotStatus.taken)
        .length;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: [
        Text(
          context.formats.historyDay(summary.day, now),
          style: styles.titleLarge?.copyWith(
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (summary.slots.isNotEmpty)
          Text(
            context.l10n.historyTaken(taken, summary.slots.length),
            style: styles.bodySmall?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

final class TimelineGroup extends StatelessWidget {
  const TimelineGroup({required this.group, required this.isLast, super.key});

  final SlotGroup group;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final time = Text(
      context.formats.clock(group.time),
      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: c.primary),
    );
    final hour = group.time.hour;
    final icon = CircleAvatar(
      radius: 17,
      backgroundColor: hour >= 6 && hour < 18
          ? c.accentContainer
          : c.primaryContainer,
      foregroundColor: c.primary,
      child: Icon(switch (hour) {
        >= 6 && < 12 => Icons.wb_sunny_outlined,
        >= 12 && < 18 => Icons.wb_twilight_rounded,
        >= 18 && < 21 => Icons.nights_stay_outlined,
        _ => Icons.bed_outlined,
      }, size: 19),
    );
    final card = _GroupCard(group: group);
    return LayoutBuilder(
      builder: (context, constraints) {
        final font = MediaQuery.textScalerOf(context).scale(14);
        if (constraints.maxWidth < font * 19) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  icon,
                  const SizedBox(width: 10),
                  Flexible(child: time),
                ],
              ),
              const SizedBox(height: 8),
              card,
              if (!isLast) const SizedBox(height: 16),
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: font * 5,
                child: Column(
                  children: [
                    icon,
                    const SizedBox(height: 3),
                    time,
                    if (!isLast) ...[
                      const SizedBox(height: 3),
                      Expanded(
                        child: VerticalDivider(
                          width: 2,
                          thickness: 2,
                          color: c.outline.withValues(alpha: 0.3),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                  child: card,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});

  final SlotGroup group;

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final (index, slot) in group.slots.indexed) ...[
            if (index > 0)
              Divider(height: 1, indent: 44, color: context.colors.line),
            _DoseRow(slot: slot),
          ],
        ],
      ),
    );
  }
}

final class _DoseRow extends StatelessWidget {
  const _DoseRow({required this.slot});

  final DoseSlot slot;

  @override
  Widget build(BuildContext context) {
    final med = slot.medication;
    final c = context.colors;
    final styles = Theme.of(context).textTheme;
    final (icon, fill, ink) = switch (slot.status) {
      SlotStatus.taken => (Icons.check_rounded, c.successContainer, c.success),
      SlotStatus.skipped => (Icons.remove_rounded, c.dangerContainer, c.danger),
      SlotStatus.missed => (Icons.close_rounded, c.danger, c.danger),
      SlotStatus.due => (
        Icons.notifications_active_outlined,
        c.accentContainer,
        c.onAccentContainer,
      ),
      SlotStatus.snoozed => (Icons.snooze_rounded, c.muted, c.inkSoft),
      SlotStatus.later => (Icons.schedule_rounded, c.muted, c.inkSoft),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          PillGlyph(shape: med.shape, color: med.color, size: 33),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(med.name, style: styles.titleMedium),
                const SizedBox(height: 3),
                Text(
                  _status(context),
                  style: styles.bodySmall?.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          CircleAvatar(
            radius: 12,
            backgroundColor: fill,
            foregroundColor: slot.status == SlotStatus.missed
                ? c.onDanger
                : ink,
            child: Icon(icon, size: 17),
          ),
        ],
      ),
    );
  }

  String _status(BuildContext context) {
    final copy = context.l10n;
    final clock = context.formats.clock;
    final at = slot.resolvedAt;
    final until = slot.snoozeUntil;
    return switch (slot.status) {
      SlotStatus.taken =>
        at == null ? copy.statusTaken : copy.doneTakenAt(clock(at)),
      SlotStatus.skipped =>
        at == null ? copy.statusSkipped : copy.logSkippedAt(clock(at)),
      SlotStatus.missed => copy.statusMissed,
      SlotStatus.later => copy.statusLater,
      SlotStatus.due => copy.statusDue,
      SlotStatus.snoozed =>
        until == null
            ? copy.statusSnoozed
            : copy.statusSnoozedUntil(clock(until)),
    };
  }
}
