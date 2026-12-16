import 'package:flutter/material.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/features/medications/presentation/widgets/choice_tile.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';

final class ShapePicker extends StatelessWidget {
  const ShapePicker({
    required this.shape,
    required this.color,
    required this.onChanged,
    super.key,
  });

  final PillShape shape;
  final PillColor color;
  final ValueChanged<PillShape> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth <
            MediaQuery.textScalerOf(context).scale(13) * 24;
        final tiles = [
          for (final value in PillShape.values)
            ChoiceTile(
              selected: shape == value,
              onTap: () => onChanged(value),
              child: Flex(
                direction: stacked ? Axis.horizontal : Axis.vertical,
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  PillGlyph(
                    shape: value,
                    color: color,
                    size: stacked ? 42 : 55,
                  ),
                  Flexible(
                    child: Text(
                      context.formats.shape(value),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
        ];
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: tiles,
          );
        }
        return Row(
          spacing: 8,
          children: [for (final tile in tiles) Expanded(child: tile)],
        );
      },
    );
  }
}
