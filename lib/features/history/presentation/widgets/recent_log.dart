import 'package:flutter/material.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/features/history/presentation/history_notifier.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

final class RecentLog extends StatelessWidget {
  const RecentLog({required this.days, required this.now, super.key});

  final List<LogDay> days;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    return PaperCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        leading: const Icon(Icons.history_rounded),
        title: Text(context.l10n.sectionLog, style: styles.titleMedium),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
        children: [
          if (days.isEmpty)
            Text(context.l10n.logEmpty, style: styles.bodyMedium),
          for (final day in days) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.formats.relativeDay(day.day, now),
                style: styles.titleMedium,
              ),
            ),
            for (final (index, event) in day.events.indexed) ...[
              if (index > 0) Divider(height: 1, color: context.colors.line),
              _LogRow(key: ValueKey(event.id), event: event),
            ],
          ],
        ],
      ),
    );
  }
}

final class _LogRow extends StatelessWidget {
  const _LogRow({required this.event, super.key});

  final DoseEvent event;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final formats = context.formats;
    final at = formats.clock(event.at);
    final action = switch (event.action) {
      DoseAction.taken => l10n.doneTakenAt(at),
      DoseAction.skipped => l10n.logSkippedAt(at),
      DoseAction.snoozed => l10n.logSnoozedAt(at),
    };
    final color = switch (event.action) {
      DoseAction.taken => context.colors.success,
      DoseAction.skipped => context.colors.danger,
      DoseAction.snoozed => context.colors.inkSoft,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const SizedBox.square(dimension: 10),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.medicationName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '$action · ${l10n.logScheduled(formats.clock(event.scheduledAt))}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
