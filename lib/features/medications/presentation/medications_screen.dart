import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/features/medications/presentation/medications_notifier.dart';
import 'package:mamiro/features/medications/presentation/widgets/cabinet_card.dart';
import 'package:mamiro/features/medications/presentation/widgets/cabinet_header.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/routing/routes.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/async_page.dart';
import 'package:mamiro/theme/widgets/empty_state.dart';
import 'package:mamiro/theme/widgets/section_heading.dart';
import 'package:mamiro/theme/widgets/storage_banner.dart';

final class MedicationsScreen extends ConsumerWidget {
  const MedicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(medicationsNotifierProvider, (previous, next) {
      final failure = next.value?.actionFailure;
      if (failure == null) return;
      ref.read(medicationsNotifierProvider.notifier).clearActionFailure();
      showStorageFailureSnackBar(context, failure);
    });
    return AsyncPage(
      value: ref.watch(medicationsNotifierProvider),
      errorMessage: context.l10n.cabinetUnavailable,
      builder: (value) => _MedicationList(
        state: value,
        onRestock: ref.read(medicationsNotifierProvider.notifier).restock,
      ),
    );
  }
}

final class _MedicationList extends StatefulWidget {
  const _MedicationList({required this.state, required this.onRestock});

  final MedicationsState state;
  final void Function(String, int) onRestock;

  @override
  State<_MedicationList> createState() => _MedicationListState();
}

final class _MedicationListState extends State<_MedicationList> {
  final _search = TextEditingController();
  String? _expandedId;
  bool _descending = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(String id) {
    FocusScope.of(context).unfocus();
    setState(() => _expandedId = _expandedId == id ? null : id);
  }

  void _openNewMedication() {
    unawaited(
      context
          .push<void>(Routes.newMedication)
          .catchError(
            unexpectedLogger('mamiro.medications', 'medications.add'),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final l10n = context.l10n;
    final searching = _search.text.trim().isNotEmpty;
    final groups = state.cabinet(_search.text, descending: _descending);
    final empty = state.items.isEmpty;
    return SafeArea(
      top: false,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 8),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverList.list(
                  children: [
                    CabinetHeader(
                      count: state.items.length,
                      search: _search,
                      onSearch: () => setState(() => _expandedId = null),
                      descending: _descending,
                      onSort: () => setState(() => _descending = !_descending),
                    ),
                    if (state.failure case final failure?)
                      StorageBanner(failure: failure)
                    else if (empty)
                      EmptyState(
                        title: l10n.emptyCabinetTitle,
                        body: l10n.emptyCabinetBody,
                        actionLabel: l10n.addMedication,
                        onAction: _openNewMedication,
                      )
                    else if (groups.low.isEmpty && groups.other.isEmpty)
                      Text(l10n.cabinetNoMatches, textAlign: TextAlign.center)
                    else if (!searching &&
                        groups.low.isEmpty &&
                        state.hasRefillAlerts)
                      const _StockOk(),
                  ],
                ),
                if (groups.low.isNotEmpty)
                  _CabinetRows(
                    items: groups.low,
                    expandedId: _expandedId,
                    onToggle: _toggle,
                    onRestock: widget.onRestock,
                  ),
                if (groups.other.isNotEmpty) ...[
                  if (!searching || groups.low.isNotEmpty)
                    SliverToBoxAdapter(
                      child: SectionHeading(
                        groups.low.isEmpty
                            ? l10n.cabinetAll
                            : l10n.cabinetOthers,
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          4,
                          8,
                          0,
                          10,
                        ),
                      ),
                    ),
                  _CabinetRows(
                    items: groups.other,
                    expandedId: _expandedId,
                    onToggle: _toggle,
                    onRestock: widget.onRestock,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _CabinetRows extends StatelessWidget {
  const _CabinetRows({
    required this.items,
    required this.expandedId,
    required this.onToggle,
    required this.onRestock,
  });

  final List<Medication> items;
  final String? expandedId;
  final ValueChanged<String> onToggle;
  final void Function(String, int) onRestock;

  @override
  Widget build(BuildContext context) {
    return SliverList.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return Padding(
          key: ValueKey(item.id),
          padding: const EdgeInsets.only(bottom: 10),
          child: CabinetCard(
            medication: item,
            expanded: expandedId == item.id,
            onToggle: () => onToggle(item.id),
            onRestock: (count) => onRestock(item.id, count),
          ),
        );
      },
    );
  }
}

final class _StockOk extends StatelessWidget {
  const _StockOk();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.successContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.check_circle_rounded, color: colors.success),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.l10n.cabinetStockOk,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: colors.success, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
