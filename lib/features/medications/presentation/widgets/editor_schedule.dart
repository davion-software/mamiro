import 'package:flutter/material.dart';
import 'package:mamiro/features/medications/presentation/widgets/weekday_picker.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

final class EditorSchedule extends StatelessWidget {
  const EditorSchedule({
    required this.times,
    required this.days,
    required this.specificDays,
    required this.onPick,
    required this.onRemove,
    required this.onSpecificDays,
    required this.onToggle,
    required this.daysError,
    super.key,
  });

  final List<int> times;
  final Set<int> days;
  final bool specificDays;
  final bool daysError;
  final void Function({int? replacing}) onPick;
  final ValueChanged<int> onRemove;
  final ValueChanged<bool> onSpecificDays;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return PaperCard(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.editorSchedule,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              TextButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: Text(l10n.addTime),
              ),
            ],
          ),
          if (times.isEmpty)
            Text(
              l10n.timesRequired,
              style: text.bodyMedium?.copyWith(color: c.danger),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final minutes in times)
                InputChip(
                  key: ValueKey(minutes),
                  label: Text(
                    context.formats.minutes(minutes),
                    style: text.titleMedium?.copyWith(
                      color: c.onAccentContainer,
                    ),
                  ),
                  avatar: Icon(
                    minutes >= 360 && minutes < 1080
                        ? Icons.wb_sunny_outlined
                        : Icons.nights_stay_outlined,
                    size: 19,
                    color: c.onAccentContainer,
                  ),
                  backgroundColor: c.accentContainer,
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 9,
                  ),
                  onPressed: () => onPick(replacing: minutes),
                  deleteIcon: const Icon(Icons.close_rounded, size: 17),
                  deleteIconColor: c.onAccentContainer,
                  onDeleted: times.length == 1 ? null : () => onRemove(minutes),
                ),
            ],
          ),
          const SizedBox(height: 7),
          _Frequency(specific: specificDays, onChanged: onSpecificDays),
          if (specificDays) ...[
            const SizedBox(height: 7),
            WeekdayPicker(days: days, onToggle: onToggle),
            if (daysError)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.daysRequired,
                  style: text.bodyMedium?.copyWith(color: c.danger),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

final class _Frequency extends StatelessWidget {
  const _Frequency({required this.specific, required this.onChanged});
  final bool specific;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.muted,
      borderRadius: BorderRadius.circular(25),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacked =
                constraints.maxWidth <
                MediaQuery.textScalerOf(context).scale(14) * 18;
            return Wrap(
              children: [
                for (final value in [false, true])
                  SizedBox(
                    width: stacked
                        ? constraints.maxWidth
                        : constraints.maxWidth / 2,
                    child: Semantics(
                      selected: specific == value,
                      inMutuallyExclusiveGroup: true,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          backgroundColor: specific == value
                              ? c.primary
                              : c.muted,
                          foregroundColor: specific == value
                              ? c.onPrimary
                              : c.inkSoft,
                        ),
                        onPressed: () => onChanged(value),
                        child: Text(
                          value
                              ? context.l10n.daysSpecific
                              : context.l10n.everyDay,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
