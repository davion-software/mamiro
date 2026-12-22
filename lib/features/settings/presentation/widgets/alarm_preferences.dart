import 'package:flutter/material.dart';
import 'package:mamiro/core/app_settings.dart';
import 'package:mamiro/features/settings/presentation/settings_notifier.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

final class AlarmPreferences extends StatelessWidget {
  const AlarmPreferences({
    required this.settings,
    required this.notifier,
    required this.showIcons,
    super.key,
  });

  final AppSettings settings;
  final bool showIcons;
  final SettingsNotifier notifier;

  @override
  Widget build(BuildContext context) {
    final copy = context.l10n;
    final divider = Divider(
      height: 1,
      indent: showIcons ? 50 : 0,
      color: context.colors.line,
    );
    return PaperCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Toggle(
            icon: showIcons ? Icons.volume_up_outlined : null,
            label: copy.sound,
            value: settings.sound,
            onChanged: notifier.setSound,
          ),
          divider,
          _Toggle(
            icon: showIcons ? Icons.vibration_rounded : null,
            label: copy.vibration,
            value: settings.vibration,
            onChanged: notifier.setVibration,
          ),
          divider,
          _Toggle(
            icon: showIcons ? Icons.view_day_outlined : null,
            label: copy.banners,
            subtitle: copy.bannersHelp,
            value: settings.banners,
            onChanged: notifier.setBanners,
          ),
          divider,
          const SizedBox(height: 15),
          Text(
            copy.sectionSnooze,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          _SnoozePicker(
            selected: settings.snoozeMinutes,
            onChanged: notifier.setSnoozeMinutes,
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

final class SettingsIcon extends StatelessWidget {
  const SettingsIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 19,
      backgroundColor: context.colors.muted,
      foregroundColor: context.colors.primary,
      child: Icon(icon, size: 21),
    );
  }
}

final class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData? icon;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: icon == null ? null : SettingsIcon(icon!),
      title: Text(
        label,
        style: icon == null ? text.labelLarge : text.titleMedium,
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: text.bodySmall?.copyWith(fontSize: 13)),
      value: value,
      onChanged: onChanged,
    );
  }
}

final class _SnoozePicker extends StatelessWidget {
  const _SnoozePicker({required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth <
            MediaQuery.textScalerOf(context).scale(14) * 16;
        final radius = BorderRadius.circular(stacked ? 20 : 28);
        return Material(
          color: colors.muted,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Flex(
              direction: stacked ? Axis.vertical : Axis.horizontal,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final minutes in [5, 10, 15])
                  Flexible(
                    flex: stacked ? 0 : 1,
                    fit: FlexFit.tight,
                    child: Semantics(
                      selected: minutes == selected,
                      inMutuallyExclusiveGroup: true,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(double.infinity, 40),
                          padding: const EdgeInsets.all(6),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          backgroundColor: minutes == selected
                              ? colors.primary
                              : colors.muted,
                          foregroundColor: minutes == selected
                              ? colors.onPrimary
                              : colors.inkSoft,
                        ),
                        onPressed: () {
                          if (minutes != selected) onChanged(minutes);
                        },
                        child: Text(context.l10n.minutesShort(minutes)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
