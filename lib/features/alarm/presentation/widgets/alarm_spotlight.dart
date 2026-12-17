import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mamiro/features/alarm/presentation/alarm_notifier.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';

final class AlarmSpotlight extends StatelessWidget {
  const AlarmSpotlight({
    required this.alarm,
    required this.compact,
    required this.reduceArt,
    required this.largeText,
    super.key,
  });
  final AlarmState alarm;
  final bool compact;
  final bool reduceArt;
  final bool largeText;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final med = alarm.slot.medication;
    final size = largeText
        ? 76.0
        : compact
        ? (alarm.grouped ? 108.0 : 148.0)
        : (alarm.grouped ? (reduceArt ? 130.0 : 174.0) : 232.0);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 5 : 12),
      child: Column(
        children: [
          _AlarmTime(alarm: alarm),
          SizedBox(height: compact ? 6 : 18),
          CustomPaint(
            painter: _Halo(colors),
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: PillGlyph(
                  shape: med.shape,
                  color: med.color,
                  size: size * .62,
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? 6 : 16),
          Text(
            alarm.usesSample ? context.l10n.alarmSampleDose : med.name,
            textAlign: TextAlign.center,
            style: text.displayMedium?.copyWith(
              fontSize: largeText
                  ? 20
                  : compact
                  ? 29
                  : 37,
              letterSpacing: -1.1,
            ),
          ),
          if (med.dosage.isNotEmpty) ...[
            SizedBox(height: compact ? 3 : 7),
            Text(
              med.dosage,
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(fontSize: compact ? 19 : 23),
            ),
          ],
          if (!alarm.usesSample && med.notes.isNotEmpty) ...[
            SizedBox(height: compact ? 4 : 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.sticky_note_2_outlined,
                  size: 20,
                  color: colors.inkSoft,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    med.notes,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge?.copyWith(
                      color: colors.inkSoft,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

final class _AlarmTime extends StatelessWidget {
  const _AlarmTime({required this.alarm});
  final AlarmState alarm;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final late = alarm.lateMinutes;
    final description = alarm.slot.snoozeUntil != null
        ? l10n.alarmOriginal(context.formats.clock(alarm.slot.scheduledAt))
        : late < 1
        ? l10n.alarmOnTime
        : late < 60
        ? l10n.alarmLateMinutes(late)
        : l10n.alarmLateHours(late ~/ 60, late % 60);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schedule_rounded, color: colors.primary, size: 22),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                context.formats.clock(alarm.alertTime),
                style: text.headlineMedium?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        Text(
          description,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: colors.inkSoft,
          ),
        ),
      ],
    );
  }
}

final class _Halo extends CustomPainter {
  const _Halo(this.colors);
  final MamiroColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final paint = Paint();
    canvas
      ..drawCircle(
        center,
        radius,
        paint..color = colors.surface.withValues(alpha: .52),
      )
      ..drawCircle(center, radius * .89, paint..color = colors.surface)
      ..drawCircle(
        center,
        radius * .79,
        paint..color = colors.accentContainer.withValues(alpha: .32),
      );
    paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final angle in [0.0, math.pi]) {
      for (final outer in [false, true]) {
        final span = outer ? .15 : .26;
        canvas.drawArc(
          Rect.fromCircle(
            center: center,
            radius: radius * (outer ? 1.04 : .94),
          ),
          angle - span,
          span * 2,
          false,
          paint
            ..strokeWidth = outer ? 3 : 4
            ..color = colors.accent.withValues(alpha: outer ? .64 : 1),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Halo oldDelegate) => colors != oldDelegate.colors;
}
