import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

/// Present above the floating navigation. Run the choice from the page so
/// the sheet is already dismissed when an alarm or a confirmation opens.
void showMamiroSheet<T extends Object>(
  BuildContext context, {
  required String title,
  required Widget child,
  required ValueChanged<T> onSelected,
  String? subtitle,
  IconData? icon,
}) {
  unawaited(
    pickMamiroSheet<T>(
          context,
          title: title,
          subtitle: subtitle,
          icon: icon,
          child: child,
        )
        .then<void>((value) {
          if (context.mounted && value != null) onSelected(value);
        })
        .catchError(unexpectedLogger('mamiro', 'sheet')),
  );
}

Future<T?> pickMamiroSheet<T extends Object>(
  BuildContext context, {
  required String title,
  required Widget child,
  String? subtitle,
  IconData? icon,
}) {
  FocusScope.of(context).unfocus();
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    barrierColor: icon == null
        ? null
        : context.colors.onPrimaryContainer.withValues(alpha: .47),
    backgroundColor: context.colors.surface,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetHeading(title: title, subtitle: subtitle, icon: icon),
              SizedBox(height: icon == null ? 12 : 22),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

final class _SheetHeading extends StatelessWidget {
  const _SheetHeading({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        if (icon != null) ...[
          CircleAvatar(
            radius: 24,
            backgroundColor: colors.accentContainer,
            foregroundColor: colors.onAccentContainer,
            child: Icon(icon),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: (icon == null ? text.titleLarge : text.headlineMedium)
                    ?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              if (subtitle case final line?) Text(line, style: text.bodyMedium),
            ],
          ),
        ),
        IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          icon: const Icon(Icons.close_rounded, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: colors.muted,
            foregroundColor: colors.primary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
