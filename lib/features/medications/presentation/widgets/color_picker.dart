import 'package:flutter/material.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/palette.dart';

final class ColorPicker extends StatelessWidget {
  const ColorPicker({required this.color, required this.onChanged, super.key});

  final PillColor color;
  final ValueChanged<PillColor> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 336 ? 8 : 4;
        return Wrap(
          children: [
            for (final value in PillColor.values)
              SizedBox(
                width: constraints.maxWidth / columns,
                height: 48,
                child: Semantics(
                  selected: color == value,
                  inMutuallyExclusiveGroup: true,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: context.formats.color(value),
                    onPressed: () => onChanged(value),
                    icon: _Swatch(
                      selected: color == value,
                      color: colorFor(value),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

final class _Swatch extends StatelessWidget {
  const _Swatch({required this.selected, required this.color});
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? context.colors.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        child: selected
            ? Icon(
                Icons.check_rounded,
                size: 20,
                color: color.computeLuminance() > .3
                    ? Colors.black
                    : Colors.white,
              )
            : null,
      ),
    );
  }
}
