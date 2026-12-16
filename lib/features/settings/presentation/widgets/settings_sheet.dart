import 'package:flutter/material.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

enum AlarmTest { now, closed }

final class AlarmTestOptions extends StatelessWidget {
  const AlarmTestOptions({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          icon: const Icon(Icons.play_arrow_rounded),
          onPressed: () => Navigator.pop(context, AlarmTest.now),
          label: Text(l10n.testNow, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: colors.muted,
            foregroundColor: colors.primary,
          ),
          icon: const Icon(Icons.timer_outlined),
          onPressed: () => Navigator.pop(context, AlarmTest.closed),
          label: Text(l10n.testClosed, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.testClosedHelp,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

enum AdvancedAction { restore, clear }

final class AdvancedOptions extends StatelessWidget {
  const AdvancedOptions({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context, AdvancedAction.restore),
          child: Text(context.l10n.restoreDemo, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.pop(context, AdvancedAction.clear),
          style: TextButton.styleFrom(foregroundColor: context.colors.danger),
          child: Text(context.l10n.clearAll, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
