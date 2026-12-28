import 'resumen_cliente.dart';

/// Colores del dibujo. En el ticket térmico solo hay negro sobre blanco.
class _Tinta {
  final String nuevo, trazo, gris, fondo, marco, pantalla, suave, precinto;
  final String bornera;
  const _Tinta({
    required this.nuevo,
    required this.trazo,
    required this.gris,
    required this.fondo,
    required this.marco,
    required this.pantalla,
    required this.suave,
    required this.precinto,
    required this.bornera,
  });

  static const color = _Tinta(
    nuevo: '#1b5a78',
    trazo: '#12303d',
    gris: '#738b95',
    fondo: '#f7fafb',
    marco: '#c9d8df',
    pantalla: '#dfead9',
    suave: '#eaf6fb',
    precinto: '#2f7fb5',
    bornera: '#12465f',
  );
  static const negro = _Tinta(
    nuevo: '#000000',
    trazo: '#000000',
    gris: '#777777',
    fondo: '#ffffff',
    marco: '#ffffff',
    pantalla: '#ffffff',
    suave: '#ffffff',
    precinto: '#000000',
    bornera: '#000000',
  );
}

/// Dibuja la caja del medidor abierta: por dentro y su tapa. Lo que se hizo
/// va en color y numerado; lo demás, en gris. Cambia según sea monofásico o
/// trifásico y según la mica (110 × 85 u 120 × 110 mm, a escala).
///
/// La disposición sigue cajas reales: visor arriba, bisagras a un lado,
/// perno triangular a media altura e interruptor debajo del medidor.
class DibujoCaja {
  final ResumenCliente r;
  final _Tinta _t;

  DibujoCaja(this.r, {bool enColor = true})
    : _t = enColor ? _Tinta.color : _Tinta.negro;

  static const ancho = 340.0;
  static const alto = 440.0;
  static const _ini =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 340 440" '
      'width="340" height="440">';

  bool _hecho(String c) => r.numero(c) != null;

  String _numero(String clave, double x, double y) {
    final n = r.numero(clave);
    if (n == null) return '';
    return '<circle cx="$x" cy="$y" r="16" fill="${_t.nuevo}" '
        'stroke="#ffffff" stroke-width="3"/>'
        '${_texto('$n', x, y + 6, 17, '#ffffff')}';
  }

  String _texto(
    String s,
    double x,
    double y,
    double tam,
    String color, {
    String ancla = 'middle',
  }) =>
      '<text x="$x" y="$y" font-size="$tam" text-anchor="$ancla" '
      'fill="$color">${s.replaceAll('\u00a0', ' ').replaceAll('&', '&amp;').replaceAll('<', '&lt;')}'
      '</text>';

  static String _corto(String s, int max) =>
      s.length <= max ? s : '…${s.substring(s.length - max + 1)}';

  String dentro() {
    final t = _t;
    final tri = r.trifasico;
    final mx = tri ? 55.0 : 85.0, mw = tri ? 230.0 : 170.0;
    const cx = 170.0, my = 52.0;
    final nuevo = _hecho('med');
    final letra = nuevo ? '#ffffff' : '#4d6873';
    final fases = tri ? ['R', 'S', 'T', 'N'] : ['F', 'N'];
    final bornes = fases.length * 2;
    final paso = (mw - 34) / bornes;
    final polos = tri ? 3 : 2;
    final iw = polos * 34.0, ix = cx - iw / 2;
    double borne(int i) => mx + 17 + paso * (i + .5);
    final s = StringBuffer(_ini)
      ..write(
        '<rect x="6" y="8" width="328" height="424" rx="12" fill="${t.marco}" '
        'stroke="${t.trazo}" stroke-width="3"/>'
        '<rect x="18" y="20" width="304" height="400" rx="6" '
        'fill="${t.fondo}" stroke="${t.gris}" stroke-width="1"/>',
      );
    // Cables: la entrada en gris, la salida pasa por el interruptor
    for (var i = 0; i < fases.length; i++) {
      final a = borne(i * 2), b = borne(i * 2 + 1);
      s.write(
        '<path d="M$a 247V${264 + i * 5}H${28 + i * 6}V412" fill="none" '
        'stroke="${t.gris}" stroke-width="2.4"/>',
      );
      if (i < polos) {
        final z = ix + 34 * i + 17;
        s.write(
          '<path d="M$b 247V${304 - i * 5}H${z}V322" fill="none" '
          'stroke="${t.trazo}" stroke-width="2.4"/>'
          '<path d="M$z 384V412" fill="none" stroke="${t.trazo}" '
          'stroke-width="2.4"/>',
        );
      } else {
        s.write(
          '<path d="M$b 247V282H300V412" fill="none" stroke="${t.trazo}" '
          'stroke-width="2.4"/>',
        );
      }
    }
    // Medidor
    s
      ..write(
        '<rect x="$mx" y="$my" width="$mw" height="205" rx="12" '
        'fill="${nuevo ? t.nuevo : '#ffffff'}" '
        'stroke="${nuevo ? t.trazo : t.gris}" stroke-width="2"/>'
        '<rect x="${mx + 18}" y="${my + 18}" width="${mw - 36}" height="50" '
        'rx="5" fill="${t.pantalla}" stroke="${t.gris}" stroke-width="1"/>',
      )
      ..write(_texto(_pantalla(), cx - 6, my + 53, 27, '#12303d'))
      ..write(_texto('kWh', mx + mw - 24, my + 61, 10, '#12303d', ancla: 'end'))
      ..write(_texto(_corto(r.numeroMedidor, 14), cx, my + 92, 16, letra));
    final barras = tri ? 30 : 22;
    for (var i = 0; i < barras; i++) {
      s.write(
        '<path d="M${cx - barras * 2 + i * 4} ${my + 101}v14" '
        'stroke="$letra" stroke-width="${const [1, 2.4, 1.4, 2][i * 7 % 4]}"/>',
      );
    }
    s.write(
      '<rect x="${mx + 10}" y="${my + 132}" width="${mw - 20}" height="64" '
      'rx="5" fill="${nuevo ? t.bornera : '#eef3f5'}" stroke="${t.gris}" '
      'stroke-width="1"/>',
    );
    for (var i = 0; i < fases.length; i++) {
      s.write(
        _texto(
          fases[i],
          (borne(i * 2) + borne(i * 2 + 1)) / 2,
          my + 151,
          14,
          letra,
        ),
      );
    }
    for (var i = 0; i < bornes; i++) {
      final x = borne(i);
      s.write(
        '<circle cx="$x" cy="${my + 173}" r="7" fill="#e9eef0" '
        'stroke="${t.gris}" stroke-width="1"/>'
        '<path d="M${x - 4} ${my + 173}h8" stroke="#12303d" '
        'stroke-width="1.6"/>',
      );
    }
    // Interruptor
    final ter = _hecho('ter');
    s.write(
      '<rect x="${ix - 8}" y="322" width="${iw + 16}" height="62" rx="5" '
      'fill="#ffffff" stroke="${ter ? t.nuevo : t.gris}" '
      'stroke-width="${ter ? 3 : 1.6}"/>',
    );
    for (var i = 0; i < polos; i++) {
      s.write(
        '<rect x="${ix + 34 * i + 8}" y="334" width="18" height="38" rx="3" '
        'fill="#eef3f5" stroke="${ter ? t.nuevo : t.gris}" stroke-width="1"/>'
        '<rect x="${ix + 34 * i + 11}" y="337" width="12" height="16" rx="2" '
        'fill="${ter ? t.nuevo : t.gris}"/>',
      );
    }
    if (_hecho('pre')) {
      final x = mx + mw;
      s.write(
        '<path d="M${x - 18} ${my + 186}C${x - 2} ${my + 188} ${x + 2} '
        '${my + 202} ${x - 6} ${my + 212}" fill="none" '
        'stroke="${t.precinto}" stroke-width="2.6"/>'
        '<rect x="${x - 20}" y="${my + 210}" width="30" height="18" rx="3" '
        'fill="${t.precinto}"/>',
      );
      for (var i = 0; i < 4; i++) {
        s.write(
          '<path d="M${x - 13 + i * 5} ${my + 215}v8" stroke="#ffffff" '
          'stroke-width="1.5"/>',
        );
      }
    }
    if (_hecho('lim')) {
      for (final (x, y, q) in const [
        (46.0, 64.0, 15.0),
        (292.0, 150.0, 12.0),
        (46.0, 206.0, 10.0),
        (284.0, 330.0, 15.0),
      ]) {
        s.write(
          '<path d="M$x ${y - q}Q$x $y ${x + q} ${y}Q$x $y $x ${y + q}'
          'Q$x $y ${x - q} ${y}Q$x $y $x ${y - q}Z" fill="${t.nuevo}"/>',
        );
      }
    }
    s
      ..write(_numero('med', mx + 4, my + 4))
      ..write(_numero('pre', mx + mw + (tri ? 26 : 32), my + 219))
      ..write(_numero('ter', ix + iw + 16, 326))
      ..write(_numero('lim', 296, 46))
      ..write('</svg>');
    return s.toString();
  }

  String _pantalla() {
    final n = double.tryParse(r.lecturaEnPantalla.replaceAll(',', '.'));
    if (n == null) return '-----';
    return n.truncate().toString().padLeft(5, '0');
  }

  String tapa() {
    final t = _t;
    const escala = 1.72, y = 58.0;
    final grande =
        r.puntos.any((p) => p.clave == 'mic' && p.detalle.startsWith('120')) ||
        (!_hecho('mic') && r.trifasico);
    final w = (grande ? 120 : 110) * escala, h = (grande ? 110 : 85) * escala;
    final x = 170 - w / 2;
    final tap = _hecho('tap'), mic = _hecho('mic'), cer = _hecho('cer');
    final rot = _hecho('rot'), pin = _hecho('pin'), rej = _hecho('rej');
    final cm = mic ? t.nuevo : t.gris;
    final s = StringBuffer(_ini)
      ..write(
        '<path d="M0 86h12M0 354h12" stroke="${t.trazo}" stroke-width="12"/>'
        '<rect x="10" y="8" width="324" height="424" rx="12" '
        'fill="${(tap || pin) && t != _Tinta.negro ? '#bcd9e7' : '#ffffff'}" '
        'stroke="${tap ? t.nuevo : t.trazo}" stroke-width="${tap ? 5 : 3}"/>'
        '<rect x="24" y="22" width="296" height="396" rx="7" fill="none" '
        'stroke="${t.gris}" stroke-width="1"/>'
        '<rect x="$x" y="$y" width="$w" height="$h" rx="5" '
        'fill="${mic ? t.suave : '#ffffff'}" stroke="$cm" '
        'stroke-width="${mic ? 4 : 2}"/>'
        '<path d="M${x + 22} ${y + h - 24}L${x + h - 36} ${y + 22}'
        'M${x + 52} ${y + h - 24}L${x + h - 6} ${y + 22}" '
        'stroke="${mic && t != _Tinta.negro ? '#9fcade' : '#d9e4e9'}" '
        'stroke-width="7" stroke-linecap="round" fill="none"/>',
      );
    for (final (a, b) in const [(0, 0), (1, 0), (0, 1), (1, 1)]) {
      s.write(
        '<circle cx="${x + 10 + a * (w - 20)}" cy="${y + 10 + b * (h - 20)}" '
        'r="3.5" fill="$cm"/>',
      );
    }
    if (mic) {
      s.write(
        _texto(
          ResumenCliente.medidaMica(grande),
          170,
          y + h + 21,
          15,
          '#12303d',
        ),
      );
    }
    s
      ..write(
        '<circle cx="296" cy="276" r="19" fill="${cer ? t.nuevo : '#ffffff'}" '
        'stroke="${cer ? t.nuevo : t.gris}" stroke-width="2.5"/>'
        '<path d="M296 267l8 14h-16z" fill="${cer ? '#ffffff' : t.gris}"/>',
      )
      ..write(
        '<rect x="80" y="350" width="150" height="42" rx="4" '
        'fill="${rot ? '#ffffff' : 'none'}" stroke="${rot ? t.nuevo : t.gris}" '
        'stroke-width="${rot ? 3 : 1.6}" '
        '${rot ? '' : 'stroke-dasharray="5 5"'}/>',
      );
    if (rot) s.write(_texto(_corto(r.suministro, 11), 155, 379, 22, '#12303d'));
    if (rej) {
      for (var i = 0; i < 6; i++) {
        s.write(
          '<path d="M${50 + i * 48} 14V426" stroke="${t.nuevo}" '
          'stroke-width="3" stroke-opacity="0.45"/>',
        );
      }
    }
    s
      ..write(_numero('mic', x + w, y))
      ..write(_numero('cer', 312, 252))
      ..write(_numero('rot', 230, 350))
      ..write(_numero('tap', 34, 32))
      ..write(_numero('pin', 306, 402))
      ..write(_numero('rej', 34, 402))
      ..write('</svg>');
    return s.toString();
  }
}
