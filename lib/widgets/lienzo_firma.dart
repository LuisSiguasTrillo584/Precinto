import 'package:flutter/material.dart';

import '../models/firma.dart';
import '../theme/app_theme.dart';

/// Recuadro para firmar con el dedo, un lápiz o el mouse.
class LienzoFirma extends StatefulWidget {
  final Firma? firma;
  final ValueChanged<Firma?> onCambio;
  final String nombre;

  const LienzoFirma({
    super.key,
    required this.firma,
    required this.onCambio,
    required this.nombre,
  });

  @override
  State<LienzoFirma> createState() => _LienzoFirmaState();
}

class _LienzoFirmaState extends State<LienzoFirma> {
  late List<List<Offset>> _trazos = [...?widget.firma?.trazos];

  @override
  void didUpdateWidget(LienzoFirma o) {
    super.didUpdateWidget(o);
    if (widget.firma == null && o.firma != null) _trazos = [];
  }

  void _punto(Offset p, Size s, {bool nuevo = false}) {
    final q = Offset(
      (p.dx / s.width).clamp(0, 1) * Firma.ancho,
      (p.dy / s.height).clamp(0, 1) * Firma.alto,
    );
    setState(() => nuevo ? _trazos.add([q]) : _trazos.last.add(q));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        label: widget.nombre,
        child: AspectRatio(
          aspectRatio: Firma.ancho / Firma.alto,
          child: LayoutBuilder(
            builder: (_, c) => GestureDetector(
              // El trazo empieza al tocar, sin esperar a que se deslice
              onPanDown: (d) => _punto(d.localPosition, c.biggest, nuevo: true),
              onPanUpdate: (d) => _punto(d.localPosition, c.biggest),
              onPanEnd: (_) {
                final f = Firma([
                  for (final t in _trazos) [...t],
                ]);
                widget.onCambio(f.vacia ? null : f);
              },
              child: CustomPaint(
                painter: _Pintor(_trazos),
                child: Container(
                  alignment: Alignment.bottomLeft,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.bordeCampo),
                    borderRadius: BorderRadius.circular(AppTheme.radio),
                  ),
                  child: Text(
                    _trazos.isEmpty ? 'Firma aquí' : '',
                    style: const TextStyle(color: AppColors.tintaSuave),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: _trazos.isEmpty
              ? null
              : () {
                  setState(() => _trazos = []);
                  widget.onCambio(null);
                },
          child: const Text('Borrar firma'),
        ),
      ),
    ],
  );
}

class _Pintor extends CustomPainter {
  final List<List<Offset>> trazos;
  _Pintor(this.trazos);

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / Firma.ancho, s.height / Firma.alto);
    final p = Paint()
      ..color = const Color(0xFF1F3A8A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final t in trazos) {
      if (t.isEmpty) continue;
      final r = Path()..moveTo(t.first.dx, t.first.dy);
      for (final q in t.skip(1)) {
        r.lineTo(q.dx, q.dy);
      }
      c.drawPath(r, p);
    }
  }

  @override
  bool shouldRepaint(_Pintor o) => true;
}
