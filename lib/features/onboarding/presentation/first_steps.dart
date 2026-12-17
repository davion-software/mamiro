import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/features/onboarding/presentation/onboarding_notifier.dart';
import 'package:mamiro/features/onboarding/presentation/welcome_screen.dart';
import 'package:mamiro/features/onboarding/presentation/widgets/onboarding_art.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/routing/routes.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

final class FirstSteps extends ConsumerWidget {
  const FirstSteps({required this.progress, super.key});
  final SetupProgress progress;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final actions = ref.read(onboardingProvider.notifier);
    final count = [
      progress.added,
      progress.notifications,
      progress.tested,
    ].where((done) => done).length;
    void add() => context.push(Routes.newMedication);
    void enable() => unawaited(
      actions
          .enableNotifications(retry: true)
          .catchError(unexpectedLogger('mamiro.onboarding', 'notifications')),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!progress.added) ...[
          const SizedBox(height: 6),
          Text(l.stepsWelcome, style: t.bodyLarge?.copyWith(color: c.inkSoft)),
          const SizedBox(height: 22),
          _SunriseCard(onAdd: add),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                l.stepsTitle,
                style: t.titleLarge?.copyWith(
                  color: c.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l.stepsProgress(count),
              style: t.labelLarge?.copyWith(color: c.inkSoft),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PaperCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              _Step(
                icon: Icons.medication_outlined,
                label: l.stepsAdd,
                done: progress.added,
                onTap: add,
                highlight: !progress.added,
              ),
              const Divider(indent: 68, endIndent: 16, height: 1),
              _Step(
                icon: Icons.notifications_active_outlined,
                label: l.stepsEnable,
                done: progress.notifications,
                onTap: progress.added ? enable : null,
                highlight: progress.added && !progress.notifications,
                child: progress.added && !progress.notifications
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.notificationHelp(l.stepsDescription),
                            style: t.bodyMedium,
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: enable,
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            label: Text(
                              l.stepsAction,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      )
                    : null,
              ),
              const Divider(indent: 68, endIndent: 16, height: 1),
              _Step(
                icon: Icons.alarm_rounded,
                label: l.stepsTest,
                done: progress.tested,
                onTap: actions.testAlarm,
                highlight: progress.added && progress.notifications,
              ),
            ],
          ),
        ),
        if (!progress.added) ...[
          const SizedBox(height: 18),
          const PrivacyNote(),
        ] else
          TextButton(onPressed: actions.finish, child: Text(l.stepsHide)),
      ],
    );
  }
}

final class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.label,
    required this.done,
    required this.onTap,
    required this.highlight,
    this.child,
  });
  final IconData icon;
  final String label;
  final bool done;
  final VoidCallback? onTap;
  final bool highlight;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final action = done || child != null ? null : onTap;
    return Column(
      children: [
        Semantics(
          value: done ? context.l10n.stepsDone : null,
          child: InkWell(
            onTap: action,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: done
                        ? c.successContainer
                        : highlight
                        ? c.accentContainer
                        : c.muted,
                    child: Icon(
                      done ? Icons.check_rounded : icon,
                      color: done ? c.success : c.primary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        color: done
                            ? c.success
                            : onTap == null
                            ? c.inkSoft
                            : c.ink,
                      ),
                    ),
                  ),
                  if (action != null)
                    Icon(Icons.chevron_right_rounded, color: c.inkSoft),
                ],
              ),
            ),
          ),
        ),
        if (child != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(68, 0, 16, 14),
            child: child,
          ),
      ],
    );
  }
}

final class _SunriseCard extends StatelessWidget {
  const _SunriseCard({required this.onAdd});
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = context.l10n;
    final t = Theme.of(context).textTheme;
    final compact =
        MediaQuery.textScalerOf(context).scale(16) > 18 ||
        MediaQuery.sizeOf(context).width < 370;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: ColoredBox(
        color: c.primary,
        child: CustomPaint(
          painter: Landscape(c),
          child: Padding(
            padding: EdgeInsets.fromLTRB(22, 20, 22, compact ? 98 : 38),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.stepsCabinet,
                  style: t.titleMedium?.copyWith(color: c.accent),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 245),
                  child: Text(
                    l.stepsStart,
                    style: t.headlineLarge?.copyWith(
                      color: c.onPrimary,
                      fontSize: 29,
                      letterSpacing: -1,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l.stepsAddAction, textAlign: TextAlign.center),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
