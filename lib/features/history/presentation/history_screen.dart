import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/slot_group.dart';
import 'package:mamiro/features/history/presentation/history_notifier.dart';
import 'package:mamiro/features/history/presentation/widgets/day_selector.dart';
import 'package:mamiro/features/history/presentation/widgets/history_timeline.dart';
import 'package:mamiro/features/history/presentation/widgets/recent_log.dart';
import 'package:mamiro/features/history/presentation/widgets/week_summary.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/widgets/async_page.dart';
import 'package:mamiro/theme/widgets/storage_banner.dart';

final class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage(
      value: ref.watch(historyNotifierProvider),
      errorMessage: context.l10n.historyUnavailable,
      builder: (value) => _HistoryContent(state: value),
    );
  }
}

final class _HistoryContent extends StatefulWidget {
  const _HistoryContent({required this.state});

  final HistoryState state;

  @override
  State<_HistoryContent> createState() => _HistoryContentState();
}

final class _HistoryContentState extends State<_HistoryContent> {
  // Follow today across midnight unless the user is reviewing a past date.
  DateTime? _selectedDate;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final days = state.days;
    final selected =
        days.where((d) => d.day == _selectedDate).firstOrNull ??
        days.lastOrNull;
    final groups = selected == null
        ? const <SlotGroup>[]
        : groupByTime(selected.slots);

    return SafeArea(
      top: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 12),
            sliver: SliverList.list(
              children: [
                if (state.failure case final failure?) ...[
                  Text(
                    context.l10n.navHistory,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 16),
                  StorageBanner(failure: failure),
                ],
                if (selected != null) ...[
                  WeekSummary(state: state),
                  const SizedBox(height: 15),
                  DaySelector(
                    days: days,
                    selected: selected.day,
                    onSelected: (date) => setState(() {
                      _selectedDate = date == days.last.day ? null : date;
                    }),
                  ),
                  const SizedBox(height: 17),
                  TimelineHeading(summary: selected, now: state.now),
                  const SizedBox(height: 11),
                  if (groups.isEmpty) Text(context.l10n.historyDayEmpty),
                  for (final group in groups)
                    TimelineGroup(
                      key: ValueKey(group.time),
                      group: group,
                      isLast: group == groups.last,
                    ),
                  const SizedBox(height: 20),
                  RecentLog(days: state.log, now: state.now),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
