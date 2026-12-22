import 'package:flutter/material.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/slot_group.dart';
import 'package:mamiro/features/today/presentation/widgets/dose_tile.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

/// One scheduled time. Only the next group has a countdown.
final class DoseSection extends StatelessWidget {
  const DoseSection({
    required this.group,
    required this.onTake,
    required this.onSkip,
    this.minutesUntil,
    super.key,
  });

  final SlotGroup group;
  final ValueChanged<List<String>> onTake;
  final ValueChanged<String> onSkip;
  final int? minutesUntil;

  @override
  Widget build(BuildContext context) {
    final slots = group.slots;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: PaperCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _GroupHeader(group: group, minutesUntil: minutesUntil),
            const SizedBox(height: 4),
            for (final (index, slot) in slots.indexed) ...[
              if (index > 0)
                Divider(
                  height: 1,
                  indent: 60,
                  endIndent: 14,
                  color: context.colors.line,
                ),
              DoseTile(
                key: ValueKey(slot.id),
                slot: slot,
                grouped: slots.length > 1,
                onTake: (id) => onTake([id]),
                onSkip: onSkip,
              ),
            ],
            if (slots.length > 1)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(15, 8, 15, 15),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  onPressed: () => onTake([for (final slot in slots) slot.id]),
                  icon: const Icon(Icons.done_all, size: 20),
                  label: Text(context.l10n.todayTakeGroup(slots.length)),
                ),
              )
            else
              const SizedBox(height: 5),
          ],
        ),
      ),
    );
  }
}

final class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group, required this.minutesUntil});

  final SlotGroup group;
  final int? minutesUntil;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final label = minutesUntil != null
        ? l10n.sectionNext
        : group.slots.every((slot) => slot.status == SlotStatus.due)
        ? l10n.sectionDueNow
        : l10n.todayPending;
    final isNight = group.time.hour < 6 || group.time.hour >= 18;
    return Semantics(
      header: true,
      child: ColoredBox(
        color: colors.primary,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 16, 15),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: colors.onPrimary.withValues(alpha: .12),
                child: Icon(
                  minutesUntil == null
                      ? Icons.alarm_rounded
                      : isNight
                      ? Icons.nights_stay_rounded
                      : Icons.wb_sunny_rounded,
                  size: 27,
                  color: colors.accent,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: text.bodyMedium?.copyWith(
                            color: colors.onPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          context.formats.clock(group.time),
                          style: text.headlineLarge?.copyWith(
                            color: colors.onPrimary,
                            fontSize: 31,
                          ),
                        ),
                      ],
                    ),
                    if (minutesUntil case final minutes?) _Countdown(minutes),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _Countdown extends StatelessWidget {
  const _Countdown(this.minutes);

  final int minutes;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.accentContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          context.formats.countdown(minutes),
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: colors.onAccentContainer),
        ),
      ),
    );
  }
}

/// Keep the list lazy even when the cabinet has many scheduled times.
final class LaterDoses extends StatelessWidget {
  const LaterDoses({
    required this.groups,
    required this.onTake,
    required this.onSkip,
    super.key,
  });

  final List<SlotGroup> groups;
  final ValueChanged<String> onTake;
  final ValueChanged<String> onSkip;

  @override
  Widget build(BuildContext context) {
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      sliver: SliverPadding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        sliver: SliverList.builder(
          itemCount: groups.length,
          itemBuilder: (context, index) {
            final group = groups[index];
            return Column(
              children: [
                if (index > 0)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: context.colors.line,
                  ),
                for (final slot in group.slots)
                  DoseTile(
                    key: ValueKey(slot.id),
                    slot: slot,
                    later: true,
                    onTake: onTake,
                    onSkip: onSkip,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
