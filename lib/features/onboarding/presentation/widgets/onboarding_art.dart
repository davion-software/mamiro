import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

final class ClockArt extends CustomPainter {
  const ClockArt(this.c);
  final MamiroColors c;
  @override
  void paint(Canvas cv, Size sz) {
    final white = c.surface;
    final navy = c.primary;
    final orange = c.accent;
    final p = Paint()..isAntiAlias = true;
    Color hex(int v) => Color(v);
    void shadow(Offset at, double w, double h, Color color, double blur) {
      cv.drawOval(
        Rect.fromCenter(center: at, width: w, height: h),
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }

    void stroke(Offset a, Offset b, Color col, double width) => cv.drawLine(
      a,
      b,
      Paint()
        ..strokeCap = StrokeCap.round
        ..color = col
        ..strokeWidth = width,
    );
    void disk(Offset o, double r, Color color) =>
        cv.drawCircle(o, r, Paint()..color = color);
    const o = Offset.zero;
    cv.translate(175, 149);
    disk(o, 137, white.withValues(alpha: .55));
    disk(o, 125, c.accentContainer.withValues(alpha: .89));
    shadow(const Offset(3, 119), 248, 24, navy.withValues(alpha: .19), 12);
    for (final d in [-1.0, 1.0]) {
      cv.save();
      cv.scale(d, 1);
      final stalk = Path()
        ..moveTo(63, 103)
        ..quadraticBezierTo(125, 95, 147, -3);
      cv.drawPath(
        stalk,
        Paint()
          ..color = hex(0xff678e83)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      for (final (x, y, a, r) in [
        (103.0, 78.0, .52, 40.0),
        (119.0, 59.0, .22, 41.0),
        (134.0, 30.0, .07, 34.0),
        (144.0, 5.0, -.25, 32.0),
        (121.0, 53.0, -1.23, 43.0),
        (105.0, 72.0, -1.10, 38.0),
      ]) {
        cv.save();
        cv.translate(x, y);
        cv.rotate(a);
        final leaf = Path()
          ..moveTo(0, 0)
          ..cubicTo(r * .25, -r * .55, r * .92, -r * .73, r, -r * .6)
          ..cubicTo(r, -r * .36, r * .74, r * .13, 0, 0);
        cv.drawPath(
          leaf,
          Paint()
            ..shader = LinearGradient(
              colors: [hex(0xff537f73), hex(0xff99be9f)],
            ).createShader(leaf.getBounds()),
        );
        cv.restore();
      }
      cv.restore();
    }
    for (final (x, y, r, col) in [
      (-123.0, -54.0, 10.0, orange),
      (117.0, -81.0, 12.0, orange),
      (142.0, -41.0, 6.0, navy),
      (-100.0, -103.0, 5.0, navy),
      (106.0, 74.0, 8.0, white),
    ]) {
      cv.save();
      cv.translate(x, y);
      cv.drawPath(
        Path()
          ..moveTo(0, -r * 1.3)
          ..quadraticBezierTo(0, 0, r, 0)
          ..quadraticBezierTo(0, 0, 0, r * 1.3)
          ..quadraticBezierTo(0, 0, -r, 0)
          ..quadraticBezierTo(0, 0, 0, -r * 1.3),
        Paint()..color = col,
      );
      cv.restore();
    }
    cv.translate(0, 12);
    cv.rotate(-.085);
    for (final d in [-1.0, 1.0]) {
      cv.save();
      cv.scale(d, 1);
      stroke(const Offset(49, 69), const Offset(68, 100), hex(0xff1c3154), 16);
      stroke(const Offset(50, 69), const Offset(68, 96), hex(0xff476390), 6);
      cv.rotate(.69);
      stroke(const Offset(0, -78), const Offset(0, -112), navy, 9);
      disk(const Offset(0, -119), 7, navy);
      final bell = Path()
        ..moveTo(-36, -92)
        ..cubicTo(-34, -139, 34, -139, 36, -92)
        ..close();
      cv.drawPath(
        bell,
        Paint()
          ..shader = LinearGradient(
            colors: [hex(0xffffd9a5), orange, hex(0xffdc8148)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(bell.getBounds()),
      );
      stroke(const Offset(-35, -92), const Offset(35, -92), hex(0xffbe6239), 6);
      stroke(const Offset(-36, -95), const Offset(36, -95), orange, 6);
      cv.restore();
    }
    stroke(const Offset(0, -96), const Offset(0, -109), navy, 8);
    stroke(const Offset(-10, -109), const Offset(10, -109), navy, 7);
    shadow(const Offset(0, 14), 173, 177, navy.withValues(alpha: .29), 12);
    cv.drawCircle(
      o,
      98,
      p
        ..shader = LinearGradient(
          colors: [hex(0xff5879a7), navy, hex(0xff122847)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: o, radius: 96)),
    );
    disk(o, 86, hex(0xff102949));
    disk(const Offset(0, 2), 84, white);
    cv.drawCircle(
      o,
      82,
      Paint()
        ..shader = RadialGradient(
          colors: [white, hex(0xfffffcf7), hex(0xfff2eade)],
          stops: const [0, .85, 1],
        ).createShader(Rect.fromCircle(center: o, radius: 82)),
    );
    for (var j = 0; j < 60; j++) {
      final v = Offset(math.cos(j * math.pi / 30), math.sin(j * math.pi / 30));
      stroke(
        v * (j % 5 == 0 ? 65 : 71),
        v * 74,
        j % 5 == 0 ? navy : c.primaryContainer,
        j % 5 == 0 ? 4.8 : 1.7,
      );
    }
    stroke(o, const Offset(-36, -20), navy, 10);
    stroke(o, const Offset(41, -28), navy, 8);
    stroke(const Offset(5, -9), const Offset(-28, 44), orange, 3);
    disk(o, 9, navy);
    disk(o, 5, orange);
  }

  @override
  bool shouldRepaint(ClockArt old) => old.c != c;
}

final class Landscape extends CustomPainter {
  const Landscape(this.c);
  final MamiroColors c;
  @override
  void paint(Canvas cv, Size s) {
    final white = c.onPrimary;
    final orange = c.accent;
    final w = s.width;
    // Keep the illustration below wrapped text at large accessibility sizes.
    final h = math.min<double>(224, s.height);
    cv.translate(0, s.height - h);
    final loc = Offset(w * .83, h * .79);
    for (final (r, opacity) in [
      (92.0, .07),
      (68.0, .1),
      (47.0, .15),
      (33.0, 1.0),
    ]) {
      cv.drawCircle(loc, r, Paint()..color = orange.withValues(alpha: opacity));
    }
    for (var j = 0; j < 12; j++) {
      final v = Offset(math.cos(j * math.pi / 6), math.sin(j * math.pi / 6));
      cv.drawLine(
        loc + v * 38,
        loc + v * 44,
        Paint()
          ..color = orange
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2,
      );
    }
    for (final (x, y, r) in [
      (240.0, 40.0, 4.0),
      (308.0, 66.0, 6.0),
      (250.0, 114.0, 3.0),
      (265.0, 87.0, 2.0),
      (328.0, 29.0, 2.0),
    ]) {
      final path = Path()
        ..moveTo(0, -r * 1.3)
        ..quadraticBezierTo(0, 0, r, 0)
        ..quadraticBezierTo(0, 0, 0, r * 1.3)
        ..quadraticBezierTo(0, 0, -r, 0)
        ..quadraticBezierTo(0, 0, 0, -r * 1.3);
      cv.drawPath(
        path.shift(Offset(w - 353 + x, y)),
        Paint()..color = white.withValues(alpha: .83),
      );
    }
    void hill(Path p, int value) => cv.drawPath(
      p
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = Color(value),
    );
    hill(
      Path()
        ..moveTo(0, h * .96)
        ..cubicTo(w * .35, h * 1.03, w * .74, h * .68, w, h * .89),
      0xff5b79a3,
    );
    hill(
      Path()
        ..moveTo(0, h * .91)
        ..cubicTo(w * .32, h * .78, w * .58, h * 1.16, w, h * .75),
      0xff3d5988,
    );
    hill(
      Path()
        ..moveTo(0, h * .92)
        ..cubicTo(w * .38, h * 1.09, w * .56, h * .8, w, h * .94),
      0xff142e56,
    );
  }

  @override
  bool shouldRepaint(Landscape old) => old.c != c;
}
