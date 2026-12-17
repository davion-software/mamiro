import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/routing/routes.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/palette.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';
import 'package:mamiro/theme/widgets/restock_sheet.dart';

final class CabinetCard extends StatelessWidget {
  const CabinetCard({
    required this.medication,
    required this.expanded,
    required this.onToggle,
    required this.onRestock,
    super.key,
  });

  final Medication medication;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<int> onRestock;

  void _toggle(BuildContext context) {
    onToggle();
    if (expanded) return;
    // Wait for the details to lay out before revealing the action buttons.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          context,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        ).catchError(unexpectedLogger('mamiro.medications', 'cabinet.scroll')),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final low = medication.needsRefill;
    return PaperCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (medication.quantity case final quantity? when low)
            _RefillHeader(quantity: quantity),
          Semantics(
            button: true,
            expanded: expanded,
            child: InkWell(
              onTap: () => _toggle(context),
              child: _Summary(medication: medication, expanded: expanded),
            ),
          ),
          if (expanded) _Details(medication: medication),
          if (expanded || low)
            _Actions(
              medication: medication,
              expanded: expanded,
              onRestock: () => showRestockSheet(
                context,
                medication: medication,
                onRestock: onRestock,
              ),
            ),
        ],
      ),
    );
  }
}

final class _RefillHeader extends StatelessWidget {
  const _RefillHeader({required this.quantity});
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return ColoredBox(
      color: colors.primary,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: colors.onPrimary.withValues(alpha: .12),
                  child: Icon(
                    Icons.inventory_2_outlined,
                    color: colors.accent,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 11),
                Flexible(
                  child: Text(
                    l10n.sectionRefill,
                    style: text.titleLarge?.copyWith(
                      color: colors.onPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accentContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Text(
                  l10n.pillsLeft(quantity),
                  style: text.labelLarge?.copyWith(
                    color: colors.onAccentContainer,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _Summary extends StatelessWidget {
  const _Summary({required this.medication, required this.expanded});
  final Medication medication;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final times = context.formats.times(medication.timesMinutes);
    final showSchedule = medication.needsRefill && !expanded;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 23,
            backgroundColor: colorFor(medication.color).withValues(alpha: .13),
            child: PillGlyph(
              shape: medication.shape,
              color: medication.color,
              size: 32,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medication.name,
                      style: text.titleMedium?.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (medication.dosage.isNotEmpty)
                      Text(medication.dosage, style: text.bodyMedium),
                    if (showSchedule)
                      Text(
                        '${context.formats.days(medication.daysOfWeek)} · $times',
                        style: text.bodyMedium,
                      ),
                  ],
                ),
                if (!showSchedule && !expanded)
                  Text(
                    times,
                    style: text.labelLarge?.copyWith(color: colors.primary),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Icon(
            expanded
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            color: colors.primary,
          ),
        ],
      ),
    );
  }
}

final class _Details extends StatelessWidget {
  const _Details({required this.medication});
  final Medication medication;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final formats = context.formats;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final fields = [
      (
        Icons.schedule_rounded,
        l10n.sectionTimes,
        formats.times(medication.timesMinutes),
      ),
      (
        Icons.calendar_today_outlined,
        l10n.cabinetFrequency,
        formats.days(medication.daysOfWeek),
      ),
      if (medication.notes.isNotEmpty)
        (Icons.notes_rounded, l10n.fieldNotes, medication.notes),
      if (medication.quantity case final quantity?)
        if (!medication.needsRefill)
          (
            Icons.inventory_2_outlined,
            l10n.cabinetQuantity,
            l10n.pillsLeft(quantity),
          ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: 1, color: colors.line),
          const SizedBox(height: 7),
          for (final (icon, label, value) in fields)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 19, color: colors.inkSoft),
                      const SizedBox(width: 9),
                      Flexible(child: Text(label, style: text.bodyMedium)),
                    ],
                  ),
                  Text(value, style: text.labelLarge),
                ],
              ),
            ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

final class _Actions extends StatelessWidget {
  const _Actions({
    required this.medication,
    required this.expanded,
    required this.onRestock,
  });

  final Medication medication;
  final bool expanded;
  final VoidCallback onRestock;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final style = FilledButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      textStyle: Theme.of(context).textTheme.labelLarge,
    );
    final buttons = [
      if (expanded)
        FilledButton.icon(
          onPressed: () => unawaited(
            context
                .push<void>(Routes.editMedication(medication.id))
                .catchError(
                  unexpectedLogger('mamiro.medications', 'cabinet.edit'),
                ),
          ),
          style: style.copyWith(
            backgroundColor: WidgetStatePropertyAll(colors.muted),
            foregroundColor: WidgetStatePropertyAll(colors.primary),
          ),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(l10n.cabinetEdit),
        ),
      if (medication.tracksPills)
        FilledButton.icon(
          onPressed: onRestock,
          style: expanded
              ? style
              : style.copyWith(
                  backgroundColor: WidgetStatePropertyAll(
                    colors.accentContainer,
                  ),
                  foregroundColor: WidgetStatePropertyAll(
                    colors.onAccentContainer,
                  ),
                ),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(l10n.restock),
        ),
    ];
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labelSize = MediaQuery.textScalerOf(context).scale(14);
          if (buttons.length == 1 || constraints.maxWidth < 17 * labelSize) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: buttons,
            );
          }
          return Row(
            spacing: 10,
            children: [for (final button in buttons) Expanded(child: button)],
          );
        },
      ),
    );
  }
}
