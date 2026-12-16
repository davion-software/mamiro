import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/features/onboarding/presentation/first_steps.dart';
import 'package:mamiro/features/onboarding/presentation/onboarding_notifier.dart';
import 'package:mamiro/features/today/presentation/early_take.dart';
import 'package:mamiro/features/today/presentation/today_notifier.dart';
import 'package:mamiro/features/today/presentation/widgets/alarm_access_banner.dart';
import 'package:mamiro/features/today/presentation/widgets/banner_strip.dart';
import 'package:mamiro/features/today/presentation/widgets/done_list.dart';
import 'package:mamiro/features/today/presentation/widgets/dose_section.dart';
import 'package:mamiro/features/today/presentation/widgets/late_take_dialog.dart';
import 'package:mamiro/features/today/presentation/widgets/refill_card.dart';
import 'package:mamiro/features/today/presentation/widgets/taken_ring.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/routing/routes.dart';
import 'package:mamiro/services/app_providers.dart';
import 'package:mamiro/theme/widgets/async_page.dart';
import 'package:mamiro/theme/widgets/coral_chip.dart';
import 'package:mamiro/theme/widgets/empty_state.dart';
import 'package:mamiro/theme/widgets/section_heading.dart';
import 'package:mamiro/theme/widgets/storage_banner.dart';

final class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

final class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _taking = false;

  void _take(List<String> slotIds) {
    if (_taking || slotIds.isEmpty) return;
    _taking = true;
    unawaited(
      _confirmAndTake(slotIds)
          .catchError(unexpectedLogger('mamiro.today', 'today.take')),
    );
  }

  DateTime _currentNow() =>
      ref.read(todayNotifierProvider).value?.now ??
      ref.read(clockProvider).now();

  Future<void> _confirmAndTake(List<String> slotIds) async {
    try {
      final current = ref.read(todayNotifierProvider).value;
      if (current == null) return;
      final requested = slotIds.toSet();
      final slots = [
        for (final slot in current.allSlots)
          if (requested.contains(slot.id)) slot,
      ];
      if (slots.isEmpty) return;
      final confirmed = await confirmEarlyTake(
        context,
        slots: slots,
        now: _currentNow(),
      );
      if (!confirmed || !mounted) return;
      final answer = await askTakenAt(
        context,
        slots: slots,
        now: _currentNow(),
        readNow: _currentNow,
      );
      if (answer == null || !mounted) return;
      final notifier = ref.read(todayNotifierProvider.notifier);
      final recordedIds = [for (final slot in slots) slot.id];
      if (recordedIds.length == 1) {
        notifier.take(
          recordedIds.single,
          takenAt: answer.at,
          timeAdjusted: answer.adjusted,
        );
      } else {
        notifier.takeAll(
          recordedIds,
          takenAt: answer.at,
          timeAdjusted: answer.adjusted,
        );
      }
    } finally {
      _taking = false;
    }
  }

  void _openNewMedication() {
    unawaited(
      context
          .push<void>(Routes.newMedication)
          .catchError(unexpectedLogger('mamiro.today', 'today.add_medication')),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(todayNotifierProvider, (previous, next) {
      final failure = next.value?.actionFailure;
      if (failure == null) return;
      ref.read(todayNotifierProvider.notifier).clearActionFailure();
      showStorageFailureSnackBar(context, failure);
    });
    final progress = ref.watch(setupProgressProvider);
    final notifier = ref.read(todayNotifierProvider.notifier);
    return AsyncPage(
      value: ref.watch(todayNotifierProvider),
      errorMessage: context.l10n.todayUnavailable,
      builder: (state) => SafeArea(
        top: false,
        child: _TodayContent(
          state: state,
          progress: state.failure == null ? progress : null,
          onTake: _take,
          onSkip: notifier.skip,
          onUndo: notifier.undo,
          onRestock: notifier.restock,
          onAddMedication: _openNewMedication,
        ),
      ),
    );
  }
}

final class _TodayContent extends StatelessWidget {
  const _TodayContent({
    required this.state,
    required this.progress,
    required this.onTake,
    required this.onSkip,
    required this.onUndo,
    required this.onRestock,
    required this.onAddMedication,
  });

  final TodayState state;
  final SetupProgress? progress;
  final ValueChanged<List<String>> onTake;
  final ValueChanged<String> onSkip;
  final ValueChanged<String> onUndo;
  final void Function(String medicationId, int count) onRestock;
  final VoidCallback onAddMedication;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final minutes = state.minutesUntilNext;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 8),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverList.list(
                children: [
                  _TodayHeader(state: state),
                  if (state.hasMedications && (progress?.notifications ?? true))
                    const AlarmAccessBanner(),
                  if (state.failure case final failure?) ...[
                    const SizedBox(height: 16),
                    StorageBanner(failure: failure),
                  ],
                  if (state.showBanner && state.waitingCount > 0) ...[
                    const SizedBox(height: 16),
                    BannerStrip(text: l10n.todayWaiting(state.waitingCount)),
                  ],
                  if (progress case final steps? when !state.hasMedications)
                    FirstSteps(progress: steps)
                  else if (!state.hasMedications && state.failure == null) ...[
                    const SizedBox(height: 40),
                    EmptyState(
                      title: l10n.emptyCabinetTitle,
                      body: l10n.emptyCabinetBody,
                      actionLabel: l10n.addMedication,
                      onAction: onAddMedication,
                    ),
                  ] else if (state.failure == null &&
                      state.allSlots.isEmpty) ...[
                    const SizedBox(height: 40),
                    Text(
                      l10n.nothingToday,
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(color: context.colors.inkSoft),
                    ),
                  ],
                ],
              ),
              if (state.due.isNotEmpty)
                SliverList.builder(
                  itemCount: state.due.length,
                  itemBuilder: (context, index) => DoseSection(
                    group: state.due[index],
                    onTake: onTake,
                    onSkip: onSkip,
                  ),
                ),
              if (state.next case final next?)
                SliverToBoxAdapter(
                  child: DoseSection(
                    group: next,
                    minutesUntil: minutes,
                    onTake: onTake,
                    onSkip: onSkip,
                  ),
                ),
              if (progress case final steps? when state.hasMedications)
                SliverToBoxAdapter(child: FirstSteps(progress: steps)),
              if (state.later.isNotEmpty) ...[
                SliverToBoxAdapter(child: SectionHeading(l10n.sectionLater)),
                LaterDoses(
                  groups: state.later,
                  onTake: (id) => onTake([id]),
                  onSkip: onSkip,
                ),
              ],
              SliverList.list(
                children: [
                  if (state.done.isNotEmpty) ...[
                    SectionHeading(
                      state.takenCount == state.done.length
                          ? l10n.todayTaken
                          : l10n.sectionDone,
                    ),
                    DoneList(slots: state.done, onUndo: onUndo),
                  ],
                  if (state.refillSoon.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    for (final medication in state.refillSoon)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: RefillCard(
                          key: ValueKey(medication.id),
                          medication: medication,
                          onRestock: (count) => onRestock(medication.id, count),
                        ),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

final class _TodayHeader extends StatelessWidget {
  const _TodayHeader({required this.state});

  final TodayState state;

  @override
  Widget build(BuildContext context) {
    final formats = context.formats;
    final total = state.allSlots.length;
    final textTheme = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    final largeText = scaler.scale(16) > 20;
    final date = CoralChip(
      label: largeText || MediaQuery.sizeOf(context).width < 360
          ? formats.shortDate(state.now)
          : formats.longDate(state.now),
    );
    final greeting = Text(
      formats.greeting(state.now),
      style: textTheme.headlineLarge,
    );
    final ring = TakenRing(
      taken: state.takenCount,
      total: total,
      size: 22 + 2.5 * scaler.scale(16),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (largeText) ...[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [date, if (total > 0) ring],
            ),
          ),
          const SizedBox(height: 8),
          greeting,
        ] else
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [date, const SizedBox(height: 8), greeting],
                ),
              ),
              if (total > 0) ...[const SizedBox(width: 12), ring],
            ],
          ),
        if (total > 0 && state.done.length == total) ...[
          const SizedBox(height: 6),
          Text(context.l10n.todayAllDone, style: textTheme.titleMedium),
        ],
      ],
    );
  }
}
