import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/routing/routes.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/circle_button.dart';
import 'package:mamiro/theme/widgets/coral_chip.dart';

final class CabinetHeader extends StatelessWidget {
  const CabinetHeader({
    required this.count,
    required this.search,
    required this.onSearch,
    required this.descending,
    required this.onSort,
    super.key,
  });

  final int count;
  final TextEditingController search;
  final VoidCallback onSearch;
  final bool descending;
  final VoidCallback onSort;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (count > 0) ...[
                  CoralChip(label: l10n.cabinetCount(count)),
                  const SizedBox(height: 8),
                ],
                Text(
                  l10n.cabinetTitle,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
              ],
            ),
            if (count > 0)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  search.clear();
                  onSearch();
                  unawaited(
                    context
                        .push<void>(Routes.newMedication)
                        .catchError(
                          unexpectedLogger('mamiro.medications', 'cabinet.add'),
                        ),
                  );
                },
                icon: const Icon(Icons.add, size: 20),
                label: Text(l10n.addShort),
              ),
          ],
        ),
        if (count > 0) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _SearchField(controller: search, onSearch: onSearch),
              ),
              const SizedBox(width: 10),
              CircleButton(
                icon: descending
                    ? Icons.arrow_upward_rounded
                    : Icons.sort_by_alpha_rounded,
                tooltip: descending
                    ? l10n.cabinetSortAscending
                    : l10n.cabinetSortDescending,
                onPressed: onSort,
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

final class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onSearch});

  final TextEditingController controller;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(28),
      borderSide: BorderSide.none,
    );
    return TextField(
      controller: controller,
      onChanged: (_) => onSearch(),
      textInputAction: TextInputAction.search,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        isDense: true,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        prefixIcon: Icon(Icons.search_rounded, color: colors.inkSoft),
        hintText: MediaQuery.textScalerOf(context).scale(15) > 18
            ? MaterialLocalizations.of(context).searchFieldLabel
            : context.l10n.cabinetSearch,
        hintStyle: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(fontSize: 15),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  controller.clear();
                  onSearch();
                },
              ),
      ),
    );
  }
}
