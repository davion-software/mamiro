import 'package:flutter/material.dart';
import 'package:mamiro/features/medications/presentation/widgets/editor_details.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/coral_chip.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';

final class MedicationPreview extends StatelessWidget {
  const MedicationPreview({
    required this.name,
    required this.dosage,
    required this.appearance,
    required this.times,
    required this.days,
    required this.quantity,
    super.key,
  });

  final String name;
  final String dosage;
  final Appearance appearance;
  final List<int> times;
  // null means daily, an empty set means no weekdays chosen yet.
  final Set<int>? days;
  final int? quantity;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final formats = context.formats;
    final schedule = switch (days) {
      null => context.l10n.everyDay,
      final chosen when chosen.isEmpty => context.l10n.editorSelectDays,
      final chosen => formats.days(chosen.toList()),
    };
    final compact =
        MediaQuery.sizeOf(context).width <
        MediaQuery.textScalerOf(context).scale(16) * 23;
    final description = [
      if (dosage.isNotEmpty) dosage,
      formats.shape(appearance.shape),
      if (quantity case final count? when compact)
        context.l10n.pillsLeft(count),
    ].join(' · ');
    return PaperCard(
      color: c.primary,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: c.surface,
                radius: 31,
                child: PillGlyph(
                  shape: appearance.shape,
                  color: appearance.color,
                  size: 50,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? context.l10n.medicationPreview : name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge?.copyWith(
                        color: c.onPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: text.bodyMedium?.copyWith(
                        color: c.onPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (quantity case final count? when !compact) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .27,
                  ),
                  child: CoralChip(label: context.l10n.pillsLeft(count)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: c.onPrimary.withValues(alpha: .2)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              _SummaryItem(
                icon: Icons.alarm_rounded,
                label: formats.times(times),
              ),
              _SummaryItem(
                icon: Icons.calendar_today_outlined,
                label: schedule,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: c.accent),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: c.onPrimary),
          ),
        ),
      ],
    );
  }
}
