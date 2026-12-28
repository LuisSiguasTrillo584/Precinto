import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// El precinto que se pone en el medidor al terminar: alambre y etiqueta.
class LogoPrecinto extends StatelessWidget {
  final double alto;
  final Color color;
  final Color detalle;

  const LogoPrecinto({
    super.key,
    this.alto = 34,
    this.color = AppColors.petroleo,
    this.detalle = Colors.white,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(alto * 34 / 36, alto),
      painter: _PintorLogo(color, detalle),
    ),
  );
}

class _PintorLogo extends CustomPainter {
  final Color color, detalle;
  _PintorLogo(this.color, this.detalle);

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.height / 36);
    Paint linea(Color k, double w) => Paint()
      ..color = k
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(
      Path()
        ..moveTo(13, 21)
        ..cubicTo(10, 17, 3, 14, 5, 7)
        ..cubicTo(7, 1, 16, 1, 18, 6)
        ..cubicTo(20, 12, 15, 16, 12, 21)
        ..moveTo(19, 21)
        ..cubicTo(20, 16, 28, 15, 30, 9),
      linea(color, 2.2),
    );
    c.drawRRect(
      RRect.fromLTRBR(3, 19, 29, 34, const Radius.circular(2.5)),
      Paint()..color = color,
    );
    for (final x in const [8.0, 11.5, 15.0]) {
      c.drawLine(
        Offset(x, 23),
        Offset(x, 30),
        linea(detalle, 1.6)..strokeCap = StrokeCap.butt,
      );
    }
    c.drawPath(
      Path()
        ..moveTo(19, 27)
        ..lineTo(21.4, 29.4)
        ..lineTo(25.4, 24.4),
      linea(detalle, 2),
    );
  }

  @override
  bool shouldRepaint(_PintorLogo o) => o.color != color || o.detalle != detalle;
}
