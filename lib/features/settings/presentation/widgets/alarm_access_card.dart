import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/features/settings/presentation/settings_notifier.dart';
import 'package:mamiro/theme/widgets/mamiro_sheet.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

final class AlarmAccessCard extends ConsumerWidget {
  const AlarmAccessCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(alarmAccessProvider).value;
    if (access == null) return const SizedBox.shrink();
    final notifier = ref.read(settingsNotifierProvider.notifier);
    final copy = context.l10n;
    final multiple = access.exactTiming != null || access.fullScreen != null;
    final warning =
        !access.notifications ||
        access.exactTiming == false ||
        access.fullScreen == false;
    final (title, description, icon) = switch (access) {
      AlarmAccess(notifications: false) => (
        copy.enableNotifications,
        context.notificationHelp(copy.accessNotificationsHelp),
        Icons.notifications_off_outlined,
      ),
      AlarmAccess(exactTiming: false) => (
        copy.accessExact,
        copy.accessBannerExact,
        Icons.schedule_rounded,
      ),
      AlarmAccess(fullScreen: false) => (
        copy.accessFullScreen,
        copy.accessBannerFullScreen,
        Icons.fullscreen_rounded,
      ),
      _ => (
        MediaQuery.textScalerOf(context).scale(14) > 32
            ? copy.notificationsActiveShort
            : copy.notificationsActive,
        copy.settingsIntro,
        Icons.notifications_active_outlined,
      ),
    };
    final c = context.colors;
    return PaperCard(
      color: warning ? c.warningContainer : c.primary,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      onTap: multiple
          ? () => showMamiroSheet<_AccessAction>(
              context,
              title: copy.sectionAccess,
              child: _AccessOptions(access: access),
              onSelected: (action) {
                switch (action) {
                  case _AccessAction.notifications:
                    notifier.openNotificationSettings();
                  case _AccessAction.exact:
                    notifier.requestExactTiming();
                  case _AccessAction.fullScreen:
                    notifier.requestFullScreen();
                }
              },
            )
          : notifier.openNotificationSettings,
      child: _AccessSummary(
        title: title,
        description: description,
        icon: icon,
        action: warning ? (multiple ? copy.reviewAccess : copy.allow) : null,
      ),
    );
  }
}

final class _AccessSummary extends StatelessWidget {
  const _AccessSummary({
    required this.title,
    required this.description,
    required this.icon,
    required this.action,
  });

  final String title;
  final String description;
  final IconData icon;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final warning = action != null;
    final fg = warning ? c.warning : c.onPrimary;
    final trailing = switch (action) {
      final label? => DecoratedBox(
        decoration: BoxDecoration(
          color: c.primary,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(
            label,
            style: text.labelLarge?.copyWith(color: c.onPrimary),
          ),
        ),
      ),
      null => Icon(Icons.chevron_right_rounded, color: fg),
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final showIcon =
            constraints.maxWidth >=
            MediaQuery.textScalerOf(context).scale(16) * 14;
        final stacked =
            warning &&
            constraints.maxWidth <
                MediaQuery.textScalerOf(context).scale(14) * 19;
        return Row(
          children: [
            if (showIcon) ...[
              CircleAvatar(
                radius: 21,
                backgroundColor: warning ? c.surface : c.accent,
                foregroundColor: warning ? c.warning : c.onAccent,
                child: Icon(icon, size: 23),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: (showIcon ? text.titleMedium : text.labelLarge)
                        ?.copyWith(color: fg),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: text.bodySmall?.copyWith(
                      fontSize: 13,
                      color: warning ? fg : c.primaryContainer,
                    ),
                  ),
                  if (stacked) ...[const SizedBox(height: 10), trailing],
                ],
              ),
            ),
            if (!stacked) ...[const SizedBox(width: 6), trailing],
          ],
        );
      },
    );
  }
}

enum _AccessAction { notifications, exact, fullScreen }

final class _AccessOptions extends StatelessWidget {
  const _AccessOptions({required this.access});

  final AlarmAccess access;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AccessTile(
          title: l10n.accessNotifications,
          subtitle: l10n.accessNotificationsHelp,
          granted: access.notifications,
          action: _AccessAction.notifications,
        ),
        if (access.exactTiming case final exact?)
          _AccessTile(
            title: l10n.accessExact,
            subtitle: l10n.accessExactHelp,
            granted: exact,
            action: _AccessAction.exact,
          ),
        if (access.fullScreen case final fullScreen?)
          _AccessTile(
            title: l10n.accessFullScreen,
            subtitle: l10n.accessFullScreenHelp,
            granted: fullScreen,
            action: _AccessAction.fullScreen,
          ),
      ],
    );
  }
}

final class _AccessTile extends StatelessWidget {
  const _AccessTile({
    required this.title,
    required this.subtitle,
    required this.action,
    required this.granted,
  });

  final String title;
  final String subtitle;
  final _AccessAction action;
  final bool granted;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: text.titleMedium),
              Text(subtitle, style: text.bodyMedium),
            ],
          ),
          if (granted)
            Icon(
              Icons.check_circle,
              color: context.colors.success,
              semanticLabel: context.l10n.allowed,
            )
          else
            TextButton(
              onPressed: () => Navigator.pop(context, action),
              child: Text(context.l10n.allow),
            ),
        ],
      ),
    );
  }
}
