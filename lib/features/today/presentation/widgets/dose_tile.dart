import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/features/today/presentation/today_notifier.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';
import 'package:mamiro/theme/widgets/status_chip.dart';

enum _DoseMenu { take, skip }

/// One open dose. Prominent tiles get a Take button; quiet tiles for doses
/// later in the day keep Take and Skip in the overflow menu.
final class DoseTile extends StatelessWidget {
  const DoseTile({
    required this.slot,
    required this.onTake,
    required this.onSkip,
    this.later = false,
    this.grouped = false,
    super.key,
  });

  final DoseSlot slot;
  final ValueChanged<String> onTake;
  final ValueChanged<String> onSkip;
  final bool later;
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final med = slot.medication;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final details = _DoseDetails(slot: slot, later: later);
    final actions = _Actions(
      later: later,
      grouped: grouped,
      onTake: () => onTake(slot.id),
      onSkip: () => onSkip(slot.id),
    );
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: 15,
        top: later ? 2 : 11,
        bottom: later ? 2 : 11,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked =
              constraints.maxWidth <
              17.5 * MediaQuery.textScalerOf(context).scale(17);
          final time = Text(
            context.formats.clock(slot.scheduledAt),
            style: text.titleMedium?.copyWith(
              color: colors.primary,
              fontSize: 17,
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (later && stacked) time,
              Row(
                children: [
                  if (later && !stacked) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 55),
                      child: time,
                    ),
                    const SizedBox(width: 9),
                  ],
                  PillGlyph(
                    shape: med.shape,
                    color: med.color,
                    size: later ? 26 : 34,
                  ),
                  const SizedBox(width: 11),
                  Expanded(child: details),
                  if (!stacked || later) ...[
                    const SizedBox(width: 6),
                    actions,
                  ] else
                    const SizedBox(width: 15),
                ],
              ),
              if (stacked && !later)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: actions,
                ),
              _DoseRetry(slotId: slot.id),
            ],
          );
        },
      ),
    );
  }
}

final class _DoseDetails extends StatelessWidget {
  const _DoseDetails({required this.slot, required this.later});

  final DoseSlot slot;
  final bool later;

  @override
  Widget build(BuildContext context) {
    final med = slot.medication;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 7,
          children: [
            Text(
              med.name,
              style: text.titleMedium?.copyWith(fontSize: later ? 16 : 17),
            ),
            if (med.dosage.isNotEmpty)
              Text(
                med.dosage,
                style: text.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        if (!later && med.notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              med.notes,
              style: text.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.25,
              ),
            ),
          ),
        if (slot.status == SlotStatus.missed ||
            slot.status == SlotStatus.snoozed) ...[
          const SizedBox(height: 4),
          _DoseStatusChip(slot: slot),
        ],
      ],
    );
  }
}

final class _DoseStatusChip extends StatelessWidget {
  const _DoseStatusChip({required this.slot});

  final DoseSlot slot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (slot.status) {
      SlotStatus.missed => StatusChip(
        label: l10n.statusMissed,
        tone: StatusTone.danger,
        icon: Icons.error_outline,
      ),
      SlotStatus.snoozed => StatusChip(
        label: switch (slot.snoozeUntil) {
          null => l10n.statusSnoozed,
          final until => l10n.statusSnoozedUntil(context.formats.clock(until)),
        },
        tone: StatusTone.neutral,
        icon: Icons.snooze,
      ),
      SlotStatus.due ||
      SlotStatus.later ||
      SlotStatus.taken ||
      SlotStatus.skipped => const SizedBox.shrink(),
    };
  }
}

final class _Actions extends StatelessWidget {
  const _Actions({
    required this.later,
    required this.grouped,
    required this.onTake,
    required this.onSkip,
  });

  final bool later;
  final bool grouped;
  final VoidCallback onTake;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!later)
          FilledButton(
            onPressed: onTake,
            style: FilledButton.styleFrom(
              minimumSize: const Size(66, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle: Theme.of(context).textTheme.labelLarge,
              backgroundColor: grouped
                  ? colors.primaryContainer
                  : colors.primary,
              foregroundColor: grouped
                  ? colors.onPrimaryContainer
                  : colors.onPrimary,
            ),
            child: Text(l10n.takeAction),
          ),
        PopupMenuButton<_DoseMenu>(
          tooltip: l10n.moreActions,
          icon: Icon(Icons.more_vert, size: 21, color: colors.inkSoft),
          onSelected: (choice) => switch (choice) {
            _DoseMenu.take => onTake(),
            _DoseMenu.skip => onSkip(),
          },
          itemBuilder: (context) => [
            if (later)
              PopupMenuItem(value: _DoseMenu.take, child: Text(l10n.takeEarly)),
            PopupMenuItem(value: _DoseMenu.skip, child: Text(l10n.skipAction)),
          ],
        ),
      ],
    );
  }
}

final class _DoseRetry extends ConsumerWidget {
  const _DoseRetry({required this.slotId});
  final String slotId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      todayNotifierProvider.select(
        (value) => value.value?.failedCounts[slotId],
      ),
    );
    if (count == null) return const SizedBox.shrink();
    final c = context.colors;
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: 10, end: 14),
        child: Material(
          color: c.dangerContainer,
          borderRadius: BorderRadius.circular(17),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 6, 8),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, color: c.danger, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.doseNotSaved,
                            style: text.titleMedium?.copyWith(color: c.danger),
                          ),
                          Text(
                            l10n.dosePending,
                            style: text.bodyMedium?.copyWith(color: c.danger),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () => ref
                            .read(todayNotifierProvider.notifier)
                            .retry(slotId),
                        child: Text(
                          count == 1 ? l10n.retry : l10n.retryGroup(count),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
