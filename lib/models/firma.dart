import 'dart:ui';

/// Firma hecha en pantalla: trazos en un recuadro de 1000 × 360 puntos.
class Firma {
  final List<List<Offset>> trazos;
  const Firma(this.trazos);

  static const ancho = 1000.0, alto = 360.0;

  /// Un toque suelto no cuenta como firma.
  bool get vacia => trazos.fold<int>(0, (s, t) => s + t.length) < 6;

  List<dynamic> toJson() => [
    for (final t in trazos)
      [
        for (final p in t) ...[p.dx.round(), p.dy.round()],
      ],
  ];

  static Firma? deJson(dynamic j) {
    if (j is! List) return null;
    final f = Firma([
      for (final t in j)
        if (t is List)
          [
            for (var i = 0; i + 1 < t.length; i += 2)
              Offset((t[i] as num).toDouble(), (t[i + 1] as num).toDouble()),
          ],
    ]);
    return f.vacia ? null : f;
  }

  String svg(String color) {
    final d = StringBuffer();
    for (final t in trazos) {
      if (t.isEmpty) continue;
      d.write('M${t.first.dx.round()} ${t.first.dy.round()}');
      for (final p in t.skip(1)) {
        d.write('L${p.dx.round()} ${p.dy.round()}');
      }
    }
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 360" '
        'width="1000" height="360"><path d="$d" fill="none" stroke="$color" '
        'stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>'
        '</svg>';
  }
}
