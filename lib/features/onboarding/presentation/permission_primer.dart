import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/theme/widgets/coral_chip.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

/// Whether to explain alarm permissions before the system asks: only when
/// notifications are not granted and the explanation was never shown.
final FutureProvider<bool> permissionPrimerNeededProvider =
    FutureProvider<bool>((ref) async {
      final access = await ref.watch(alarmGatewayProvider).access();
      if (access.notifications) return false;
      final shown = await ref
          .watch(mamiroRepositoryProvider)
          .permissionPrimerShown();
      return switch (shown) {
        Ok(:final value) => !value,
        // If storage is unreadable, stay quiet rather than risk asking twice.
        Err() => false,
      };
    });

/// Shows the explanation once. Returns true when the person chose to allow
/// alarms, false for "Not now" or dismissing the sheet.
Future<bool> showPermissionPrimer(
  BuildContext context, {
  Medication? medication,
}) async {
  final allow = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SingleChildScrollView(
      child: PermissionPrimerSheet(medication: medication),
    ),
  );
  return allow ?? false;
}

final class PermissionPrimerSheet extends StatelessWidget {
  const PermissionPrimerSheet({this.medication, super.key});
  final Medication? medication;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final first = medication;
    final title = switch (first) {
      null => l10n.primerTitle,
      Medication(timesMinutes: [final time]) => l10n.stepsReminder(
        context.formats.minutes(time),
      ),
      _ => l10n.stepsReminders,
    };
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accentContainer,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: 80,
                child: Icon(
                  first == null
                      ? Icons.alarm
                      : Icons.notifications_active_outlined,
                  size: 40,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            if (first != null) ...[
              Text(
                l10n.stepsPermission,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge?.copyWith(color: colors.inkSoft),
              ),
              const SizedBox(height: 20),
              _ReminderCard(first),
            ] else
              PaperCard(
                color: colors.muted,
                child: Column(
                  children: [
                    _Point(
                      icon: Icons.notifications_active_outlined,
                      text: l10n.primerClosedApp,
                    ),
                    const SizedBox(height: 12),
                    _Point(
                      icon: Icons.touch_app_outlined,
                      text: l10n.primerActions,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text(
              l10n.primerLater,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: first == null
                    ? null
                    : const Icon(Icons.notifications_active_outlined),
                onPressed: () => Navigator.pop(context, true),
                label: Text(
                  first == null ? l10n.primerAllow : l10n.stepsAllow,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.primerNotNow),
            ),
          ],
        ),
      ),
    );
  }
}

final class _ReminderCard extends StatelessWidget {
  const _ReminderCard(this.medication);
  final Medication medication;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final times = context.formats.times(medication.timesMinutes);
    final inline =
        medication.timesMinutes.length == 1 &&
        MediaQuery.textScalerOf(context).scale(16) <= 20 &&
        MediaQuery.sizeOf(context).width >= 360;
    return PaperCard(
      color: colors.muted,
      child: Row(
        children: [
          PillGlyph(shape: medication.shape, color: medication.color, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medication.name,
                  style: text.titleLarge?.copyWith(color: colors.primary),
                ),
                if (medication.dosage.isNotEmpty)
                  Text(medication.dosage, style: text.bodyMedium),
                if (!inline) ...[
                  const SizedBox(height: 4),
                  Text(times, style: text.labelLarge),
                ],
              ],
            ),
          ),
          if (inline) ...[
            const SizedBox(width: 6),
            CoralChip(icon: Icons.schedule, label: times),
          ],
        ],
      ),
    );
  }
}

final class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: context.colors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    );
  }
}
