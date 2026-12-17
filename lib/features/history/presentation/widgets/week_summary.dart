import 'package:flutter/material.dart';
import 'package:mamiro/core/adherence.dart';
import 'package:mamiro/features/history/presentation/history_notifier.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/coral_chip.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

final class WeekSummary extends StatelessWidget {
  const WeekSummary({required this.state, super.key});

  final HistoryState state;

  @override
  Widget build(BuildContext context) {
    final days = state.days;
    final text = Theme.of(context).textTheme;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 36;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 10,
          spacing: 8,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CoralChip(
                  multiline: true,
                  label: context.formats.historyRange(
                    days.first.day,
                    days.last.day,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.navHistory,
                  style: largeText ? text.headlineMedium : text.headlineLarge,
                ),
              ],
            ),
            _Streak(days: state.streak),
          ],
        ),
        const SizedBox(height: 15),
        _AdherenceCard(adherence: state.adherence),
      ],
    );
  }
}

final class _Streak extends StatelessWidget {
  const _Streak({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final copy = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.accentContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_fire_department_rounded,
              size: 22,
              color: c.onAccentContainer,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                days == 0 ? copy.streakNone : copy.streakDays(days),
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: c.onAccentContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _AdherenceCard extends StatelessWidget {
  const _AdherenceCard({required this.adherence});

  final Adherence adherence;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final copy = context.l10n;
    final styles = Theme.of(context).textTheme;
    final rate = adherence.rate;
    return PaperCard(
      color: c.primary,
      padding: const EdgeInsetsDirectional.fromSTEB(20, 13, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                rate == null ? '—' : '${(rate * 100).round()}%',
                style: styles.displayMedium?.copyWith(color: c.onPrimary),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rate == null
                        ? copy.historyNoData
                        : copy.historyTaken(
                            adherence.taken,
                            adherence.resolved,
                          ),
                    style: styles.titleMedium?.copyWith(color: c.onPrimary),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    copy.historyTitle,
                    style: styles.bodyMedium?.copyWith(color: c.onPrimary),
                  ),
                ],
              ),
            ],
          ),
          if (rate != null) ...[
            const SizedBox(height: 11),
            _Breakdown(adherence: adherence),
          ],
        ],
      ),
    );
  }
}

final class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.adherence});

  final Adherence adherence;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final entries = [
      (
        adherence.taken,
        c.successContainer,
        l10n.historyTakenCount(adherence.taken),
      ),
      (
        adherence.skipped,
        c.accent,
        l10n.historySkippedCount(adherence.skipped),
      ),
      (
        adherence.missed,
        c.dangerContainer,
        l10n.historyMissedCount(adherence.missed),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 3,
          children: [
            for (final (count, color, _) in entries)
              if (count > 0)
                Expanded(
                  flex: count,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const SizedBox(height: 9),
                  ),
                ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final (_, color, label) in entries)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 8, color: color),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
