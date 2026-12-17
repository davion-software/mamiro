import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/theme_choice.dart';
import 'package:mamiro/features/settings/presentation/settings_notifier.dart';
import 'package:mamiro/features/settings/presentation/widgets/alarm_access_card.dart';
import 'package:mamiro/features/settings/presentation/widgets/alarm_preferences.dart';
import 'package:mamiro/features/settings/presentation/widgets/settings_sheet.dart';
import 'package:mamiro/features/settings/presentation/widgets/theme_picker.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/async_page.dart';
import 'package:mamiro/theme/widgets/coral_chip.dart';
import 'package:mamiro/theme/widgets/mamiro_sheet.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';
import 'package:mamiro/theme/widgets/storage_banner.dart';

final class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(settingsFeedbackProvider, (previous, next) {
      final messenger = ScaffoldMessenger.of(context);
      final l10n = context.l10n;
      final notice = next.notice;
      if (notice != null && notice != previous?.notice) {
        final testAt = next.testAt;
        messenger.showSnackBar(
          SnackBar(
            content: Text(switch (notice) {
              SettingsNotice.demoRestored => l10n.demoRestored,
              SettingsNotice.cleared => l10n.cleared,
              SettingsNotice.testScheduled => l10n.testScheduled(
                testAt == null ? '' : context.formats.clock(testAt),
              ),
            }),
          ),
        );
        ref.read(settingsFeedbackProvider.notifier).clear();
      }
      final failure = next.failure;
      if (failure != null && failure != previous?.failure) {
        messenger.showSnackBar(
          SnackBar(content: Text(context.formats.storageFailure(failure))),
        );
        ref.read(settingsFeedbackProvider.notifier).clear();
      }
    });
    return AsyncPage(
      value: ref.watch(settingsNotifierProvider),
      errorMessage: context.l10n.settingsUnavailable,
      builder: (state) => _SettingsContent(state: state),
    );
  }
}

final class _SettingsContent extends ConsumerWidget {
  const _SettingsContent({required this.state});

  final SettingsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = state.settings;
    // Reclaim the decorative columns when labels would break mid-word.
    final showIcons =
        MediaQuery.sizeOf(context).width >=
        MediaQuery.textScalerOf(context).scale(16) * 19;
    final notifier = ref.read(settingsNotifierProvider.notifier);

    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 12),
        children: [
          _SettingsHeader(notifier: notifier, showIcons: showIcons),
          if (state.failure case final failure?) ...[
            const SizedBox(height: 16),
            StorageBanner(failure: failure),
          ],
          const SizedBox(height: 18),
          const AlarmAccessCard(),
          const SizedBox(height: 16),
          AlarmPreferences(
            settings: settings,
            notifier: notifier,
            showIcons: showIcons,
          ),
          const SizedBox(height: 16),
          _MoreSettings(
            theme: settings.theme,
            showIcons: showIcons,
            onTheme: () => showMamiroSheet<ThemeChoice>(
              context,
              title: l10n.themePickerTitle,
              child: ThemePicker(selected: settings.theme),
              onSelected: notifier.setTheme,
            ),
            onAdvanced: () => showMamiroSheet<AdvancedAction>(
              context,
              title: l10n.sectionAdvanced,
              child: const AdvancedOptions(),
              onSelected: (action) => unawaited(
                _confirm(context, ref, action).catchError(
                  unexpectedLogger('mamiro.settings', 'settings.confirm'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirm(
    BuildContext context,
    WidgetRef ref,
    AdvancedAction action,
  ) async {
    final l10n = context.l10n;
    final (title, message, confirm) = switch (action) {
      AdvancedAction.restore => (
        l10n.restoreTitle,
        l10n.restoreBody,
        l10n.restoreConfirm,
      ),
      AdvancedAction.clear => (
        l10n.clearTitle,
        l10n.clearBody,
        l10n.clearConfirm,
      ),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          scrollable: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                foregroundColor: context.colors.danger,
              ),
              child: Text(confirm),
            ),
          ],
        );
      },
    );
    if (ok != true || !context.mounted) return;
    final notifier = ref.read(settingsNotifierProvider.notifier);
    switch (action) {
      case AdvancedAction.restore:
        notifier.restoreDemo();
      case AdvancedAction.clear:
        notifier.clearAll();
    }
  }
}

final class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({required this.notifier, required this.showIcons});

  final bool showIcons;
  final SettingsNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 10,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showIcons) ...[
              CoralChip(
                label: l10n.settingsDevice,
                icon: Icons.phone_iphone_rounded,
              ),
              const SizedBox(height: 8),
            ],
            Text(l10n.settingsTitle, style: textTheme.headlineLarge),
          ],
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 44),
            textStyle: textTheme.labelLarge,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
          icon: const Icon(Icons.alarm_rounded, size: 20),
          label: Text(l10n.sectionTest),
          onPressed: () => showMamiroSheet<AlarmTest>(
            context,
            title: l10n.alarmTestLabel,
            child: const AlarmTestOptions(),
            onSelected: (test) {
              switch (test) {
                case AlarmTest.now:
                  notifier.startTestAlarm();
                case AlarmTest.closed:
                  notifier.scheduleClosedAppTest();
              }
            },
          ),
        ),
      ],
    );
  }
}

final class _MoreSettings extends StatelessWidget {
  const _MoreSettings({
    required this.theme,
    required this.showIcons,
    required this.onTheme,
    required this.onAdvanced,
  });

  final ThemeChoice theme;
  final bool showIcons;
  final VoidCallback onTheme;
  final VoidCallback onAdvanced;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final chevron = Icon(Icons.chevron_right_rounded, color: colors.inkSoft);
    return PaperCard(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        children: [
          ListTile(
            leading: showIcons
                ? const SettingsIcon(Icons.palette_outlined)
                : null,
            title: Text(context.l10n.sectionTheme, style: text.titleMedium),
            subtitle: Text(
              context.formats.theme(theme),
              style: text.bodySmall?.copyWith(fontSize: 13),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                if (showIcons) ThemeSwatch(choice: theme),
                chevron,
              ],
            ),
            onTap: onTheme,
          ),
          Divider(
            height: 1,
            indent: showIcons ? 66 : 16,
            endIndent: 16,
            color: colors.line,
          ),
          ListTile(
            leading: showIcons ? const SettingsIcon(Icons.tune_rounded) : null,
            title: Text(context.l10n.sectionAdvanced, style: text.titleMedium),
            trailing: chevron,
            onTap: onAdvanced,
          ),
        ],
      ),
    );
  }
}
