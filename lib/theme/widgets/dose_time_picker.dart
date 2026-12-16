import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/mamiro_sheet.dart';

typedef _TimeChoice = ({TimeOfDay time, bool keyboard});

Future<TimeOfDay?> pickDoseTime(
  BuildContext context, {
  required TimeOfDay initial,
  required String confirm,
  String? medication,
}) async {
  final choice = await pickMamiroSheet<_TimeChoice>(
    context,
    title: context.l10n.doseTime,
    icon: Icons.alarm_rounded,
    subtitle: medication,
    child: _TimeWheels(initial: initial, confirm: confirm),
  );
  if (choice == null || !context.mounted) return null;
  if (!choice.keyboard) return choice.time;
  return await showTimePicker(
    context: context,
    initialTime: choice.time,
    initialEntryMode: TimePickerEntryMode.inputOnly,
  );
}

final class _TimeWheels extends StatefulWidget {
  const _TimeWheels({required this.initial, required this.confirm});
  final TimeOfDay initial;
  final String confirm;
  @override
  State<_TimeWheels> createState() => _TimeWheelsState();
}

final class _TimeWheelsState extends State<_TimeWheels> {
  late TimeOfDay _time = widget.initial;
  void _finish({bool keyboard = false}) =>
      Navigator.pop(context, (time: _time, keyboard: keyboard));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final material = MaterialLocalizations.of(context);
    final format = material.timeOfDayFormat(
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final use24h = hourFormat(of: format) != HourFormat.h;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    final cancel = FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: c.muted,
        foregroundColor: c.primary,
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
      ),
      onPressed: () => Navigator.pop(context),
      child: Text(context.l10n.cancel),
    );
    final apply = FilledButton(
      onPressed: _finish,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
      ),
      child: Text(widget.confirm),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 218,
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: Brightness.light,
              primaryColor: c.primary,
              textTheme: CupertinoTextThemeData(
                dateTimePickerTextStyle: Theme.of(context)
                    .textTheme
                    .headlineMedium!
                    .copyWith(
                      fontSize: use24h ? 31 : 26,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: c.primary,
                    ),
              ),
            ),
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              initialDateTime: DateTime(
                2000,
                1,
                1,
                widget.initial.hour,
                widget.initial.minute,
              ),
              use24hFormat: use24h,
              itemExtent: 48,
              showTimeSeparator: true,
              selectionOverlayBuilder:
                  (context, {required selectedIndex, required columnCount}) =>
                      CupertinoPickerDefaultSelectionOverlay(
                        background: c.primary.withValues(alpha: .07),
                        capStartEdge: selectedIndex == 0,
                        capEndEdge: selectedIndex == columnCount - 1,
                      ),
              onDateTimeChanged: (value) =>
                  _time = TimeOfDay.fromDateTime(value),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            IconButton(
              onPressed: () => _finish(keyboard: true),
              tooltip: material.inputTimeModeButtonLabel,
              color: c.primary,
              icon: const Icon(Icons.keyboard_outlined),
            ),
            const SizedBox(width: 6),
            Expanded(child: cancel),
            if (!large) ...[const SizedBox(width: 10), Expanded(child: apply)],
          ],
        ),
        if (large) ...[const SizedBox(height: 8), apply],
      ],
    );
  }
}
