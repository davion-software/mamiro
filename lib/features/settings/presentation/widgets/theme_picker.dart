import 'package:flutter/material.dart';
import 'package:mamiro/core/theme_choice.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

final class ThemePicker extends StatelessWidget {
  const ThemePicker({required this.selected, super.key});

  final ThemeChoice selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (index, choice) in ThemeChoice.values.indexed) ...[
          if (index > 0)
            Divider(height: 1, indent: 48, color: context.colors.line),
          _ThemeOption(choice: choice, selected: choice == selected),
        ],
      ],
    );
  }
}

final class _ThemeOption extends StatelessWidget {
  const _ThemeOption({required this.choice, required this.selected});

  final ThemeChoice choice;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => Navigator.pop(context, choice),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                ThemeSwatch(choice: choice),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.formats.theme(choice),
                        style: text.labelLarge,
                      ),
                      if (choice == ThemeChoice.fallback)
                        Text(context.l10n.themeDefault, style: text.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 22,
                  color: selected ? colors.primary : colors.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class ThemeSwatch extends StatelessWidget {
  const ThemeSwatch({required this.choice, super.key});

  final ThemeChoice choice;

  @override
  Widget build(BuildContext context) {
    final palette = MamiroColors.of(choice);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        for (final color in [palette.primary, palette.accent])
          DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const SizedBox.square(dimension: 16),
          ),
      ],
    );
  }
}
