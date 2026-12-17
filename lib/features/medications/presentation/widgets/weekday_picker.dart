import 'package:flutter/material.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

final class WeekdayPicker extends StatelessWidget {
  const WeekdayPicker({required this.days, required this.onToggle, super.key});

  final Set<int> days;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final formats = context.formats;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var day = 1; day <= 7; day++)
          Expanded(
            child: Semantics(
              selected: days.contains(day),
              child: Tooltip(
                message: formats.weekdayShort(day),
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                    backgroundColor: days.contains(day) ? c.accent : c.muted,
                    foregroundColor: days.contains(day)
                        ? c.onAccent
                        : c.inkSoft,
                  ),
                  onPressed: () => onToggle(day),
                  child: Text(formats.weekdayNarrow(day)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
