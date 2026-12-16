import 'package:flutter/material.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/schedule.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/dose_time_picker.dart';
import 'package:mamiro/theme/widgets/mamiro_sheet.dart';

/// When the user says the doses were taken. A null [at] means now.
@immutable
final class TakenAt {
  const TakenAt(this.at, {this.adjusted = false});

  final DateTime? at;
  final bool adjusted;
}

enum _LateChoice { now, onTime, other }

/// Asks when late [slots] were really taken, so the log keeps the true time.
///
/// [slots] share one scheduled time (a single dose or a "Take all" group).
/// Doses within [lateTakeThreshold] skip the question and count as taken
/// now. Returns null when the user cancels: nothing should be recorded.
Future<TakenAt?> askTakenAt(
  BuildContext context, {
  required List<DoseSlot> slots,
  required DateTime now,
  DateTime Function()? readNow,
}) async {
  if (slots.isEmpty) return null;
  final scheduledAt = slots.first.scheduledAt;
  if (!isLateTake(scheduledAt: scheduledAt, now: now)) {
    return const TakenAt(null);
  }
  final l10n = context.l10n;
  final formats = context.formats;
  final choice = await pickMamiroSheet<_LateChoice>(
    context,
    title: l10n.recordDose,
    icon: Icons.schedule_rounded,
    subtitle: slots.length == 1
        ? [
            slots.first.medication.name,
            slots.first.medication.dosage,
          ].where((s) => s.isNotEmpty).join(' · ')
        : l10n.alarmGroupTitle(slots.length, formats.clock(scheduledAt)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          slots.length == 1
              ? l10n.lateTakeTitleOne(slots.first.medication.name)
              : l10n.lateTakeTitleMany(slots.length),
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: context.colors.primary),
        ),
        const SizedBox(height: 15),
        _ChoiceRow(
          choice: _LateChoice.now,
          label: l10n.lateTakeNow,
          icon: Icons.schedule_rounded,
          time: formats.clock(now),
        ),
        _ChoiceRow(
          choice: _LateChoice.onTime,
          label: l10n.lateTakeOnTime,
          icon: Icons.alarm_rounded,
          time: formats.clock(scheduledAt),
        ),
        _ChoiceRow(
          choice: _LateChoice.other,
          label: l10n.lateTakeOther,
          icon: Icons.edit_outlined,
        ),
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
        ),
      ],
    ),
  );
  if (!context.mounted) return null;
  switch (choice) {
    case null:
      return null;
    case _LateChoice.now:
      return const TakenAt(null);
    case _LateChoice.onTime:
      return TakenAt(scheduledAt);
    case _LateChoice.other:
      return await _pickTime(
        context,
        scheduledAt: scheduledAt,
        now: now,
        readNow: readNow,
      );
  }
}

Future<TakenAt?> _pickTime(
  BuildContext context, {
  required DateTime scheduledAt,
  required DateTime now,
  DateTime Function()? readNow,
}) async {
  final picked = await pickDoseTime(
    context,
    confirm: context.l10n.editorApply,
    initial: TimeOfDay.fromDateTime(scheduledAt),
  );
  if (picked == null || !context.mounted) return null;
  final chosen = DateTime(
    scheduledAt.year,
    scheduledAt.month,
    scheduledAt.day,
    picked.hour,
    picked.minute,
  );
  final currentNow = readNow?.call() ?? now;
  final at = clampTakenAt(chosen, scheduledAt: scheduledAt, now: currentNow);
  return TakenAt(at, adjusted: at != chosen);
}

final class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.choice,
    required this.label,
    required this.icon,
    this.time,
  });
  final _LateChoice choice;
  final String label;
  final IconData icon;
  final String? time;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final primary = choice == _LateChoice.now;
    final fg = primary ? c.onPrimary : c.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FilledButton(
        onPressed: () => Navigator.pop(context, choice),
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          foregroundColor: fg,
          backgroundColor: primary ? c.primary : c.muted,
          minimumSize: const Size(0, 64),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        child: Row(
          children: [
            Icon(icon, color: primary ? c.accent : c.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(label),
                  if (time case final value?)
                    Text(
                      value,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(color: fg, fontWeight: FontWeight.w800),
                    )
                  else
                    const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
