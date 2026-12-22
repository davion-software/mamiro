import 'package:flutter/material.dart';
import 'package:mamiro/theme/widgets/restock_sheet.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

final class RefillCard extends StatelessWidget {
  const RefillCard({
    required this.medication,
    required this.onRestock,
    super.key,
  });

  final Medication medication;
  final ValueChanged<int> onRestock;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final style = Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: colors.onAccentContainer);
    return Semantics(
      button: true,
      label: l10n.sectionRefill,
      child: PaperCard(
        color: colors.accentContainer,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () => showRestockSheet(
          context,
          medication: medication,
          onRestock: onRestock,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 24),
          child: Row(
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 20,
                color: colors.onAccentContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text.rich(
                      TextSpan(
                        style: style,
                        children: [
                          TextSpan(text: medication.name),
                          TextSpan(
                            text:
                                '  ·  ${l10n.pillsLeft(medication.quantity ?? 0)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(child: Text(l10n.restock, style: style)),
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: colors.onAccentContainer,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
