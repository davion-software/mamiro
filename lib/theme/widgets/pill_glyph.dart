import 'package:flutter/material.dart';

import 'package:mamiro/core/medication.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/palette.dart';

class PillGlyph extends StatelessWidget {
  const PillGlyph({
    super.key,
    required this.shape,
    required this.color,
    this.size = 44,
  });

  final PillShape shape;
  final PillColor color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${context.formats.shape(shape)} ${context.formats.color(color)}',
      child: CustomPaint(
        size: Size(size, size),
        painter: _PillPainter(shape: shape, color: colorFor(color)),
      ),
    );
  }
}

class _PillPainter extends CustomPainter {
  const _PillPainter({required this.shape, required this.color});

  final PillShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Work in one coordinate space for both the small list glyphs and alarms.
    final scale = size.shortestSide / 100;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale);
    switch (shape) {
      case PillShape.capsule:
        _capsule(canvas);
      case PillShape.tablet:
        _tablet(canvas);
      case PillShape.softgel:
        _softgel(canvas);
    }
    canvas.restore();
  }

  Color _light(double amount) => Color.lerp(color, Colors.white, amount)!;
  Color _dark(double amount) => Color.lerp(color, Colors.black, amount)!;

  void _shadow(Canvas canvas, Path silhouette) {
    canvas.drawPath(
      silhouette.shift(const Offset(-2, 5)),
      Paint()
        ..color = _dark(.55).withValues(alpha: .22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
  }

  void _shine(Canvas canvas, Path path, double width, double opacity) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: opacity),
    );
  }

  void _capsule(Canvas canvas) {
    canvas.rotate(-.62);
    const body = Rect.fromLTRB(-49, -22, 49, 22);
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(22)));
    _shadow(canvas, outline);
    canvas.drawPath(
      outline,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_light(.53), _light(.85), _light(.72), _light(.39)],
          stops: const [0, .24, .62, 1],
        ).createShader(body),
    );
    // The cap overlaps the lighter half along a slightly curved join.
    final cap = Path()
      ..moveTo(-27, -23)
      ..lineTo(2, -23)
      ..quadraticBezierTo(8, 0, 2, 23)
      ..lineTo(-27, 23)
      ..arcToPoint(const Offset(-27, -23), radius: const Radius.circular(23))
      ..close();
    canvas.drawPath(
      cap,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_dark(.05), _light(.35), color, _dark(.26)],
          stops: const [0, .23, .57, 1],
        ).createShader(body),
    );
    canvas.drawPath(
      Path()
        ..moveTo(3, -21)
        ..quadraticBezierTo(9, 0, 3, 21),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = _dark(.28).withValues(alpha: .38),
    );
    _shine(
      canvas,
      Path()
        ..moveTo(-39, -9)
        ..quadraticBezierTo(-34, -15, -26, -15)
        ..lineTo(-8, -15),
      4.2,
      .62,
    );
    _shine(
      canvas,
      Path()
        ..moveTo(11, -14)
        ..lineTo(28, -14),
      3.3,
      .78,
    );
  }

  void _tablet(Canvas canvas) {
    const face = Rect.fromLTRB(-41, -40, 41, 31);
    final edge = Path()..addOval(face.shift(const Offset(0, 9)));
    _shadow(canvas, edge);
    canvas.drawPath(
      edge,
      Paint()
        ..shader = LinearGradient(
          colors: [_dark(.34), _dark(.10), _dark(.26), _dark(.43)],
          stops: const [0, .25, .72, 1],
        ).createShader(face),
    );
    canvas.drawOval(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_light(.55), _light(.12), _dark(.05)],
        ).createShader(face),
    );
    canvas.drawOval(
      face.deflate(2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: .27),
    );
    const start = Offset(-20, 21);
    const end = Offset(20, -30);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = _dark(.26),
    );
    _shine(
      canvas,
      Path()
        ..moveTo(-17, 23)
        ..lineTo(23, -28),
      2.7,
      .65,
    );
  }

  void _softgel(Canvas canvas) {
    canvas.rotate(-.33);
    const bounds = Rect.fromLTRB(-46, -30, 46, 30);
    final shape = Path()..addOval(bounds);
    _shadow(canvas, shape);
    canvas.drawOval(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.18, -.27),
          radius: .76,
          colors: [_light(.52), _light(.08), _dark(.22), _dark(.42)],
          stops: const [0, .48, .83, 1],
        ).createShader(bounds),
    );
    canvas.drawOval(
      bounds.deflate(3),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.transparent,
            _light(.55).withValues(alpha: .88),
          ],
          stops: const [0, .54, 1],
        ).createShader(bounds),
    );
    _shine(
      canvas,
      Path()
        ..moveTo(-33, -8)
        ..quadraticBezierTo(-24, -19, -7, -20),
      5.7,
      .8,
    );
    _shine(
      canvas,
      Path()
        ..moveTo(15, 21)
        ..quadraticBezierTo(27, 18, 33, 10),
      2.6,
      .55,
    );
  }

  @override
  bool shouldRepaint(covariant _PillPainter oldDelegate) {
    return oldDelegate.shape != shape || oldDelegate.color != color;
  }
}
