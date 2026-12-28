import 'catalogo_service.dart';
import 'lote_service.dart';
import 'reglas_trabajo.dart';

/// A dos decimales, para mostrar y exportar totales.
double aCentavos(double x) => (x * 100).roundToDouble() / 100;

double _redondear(double x) => (x * 10000).roundToDouble() / 10000;

/// Precios con los que se liquida una boleta. Se guardan con ella: si después
/// cambia la tarifa, lo anterior no se mueve sin que la oficina lo pida.
class Tarifa {
  final double k;
  final Map<String, double> baremos;
  final Map<String, double> materiales;
  const Tarifa(this.k, this.baremos, this.materiales);

  /// Los precios de hoy para lo que se hizo en la boleta.
  factory Tarifa.de(TrabajoRealizado t, ContextoTrabajo c) => Tarifa(
    CatalogoService.factorK,
    {for (final b in t.baremos(c)) b: CatalogoService.baremo(b)?.precio ?? 0},
    {
      if (t.resultado != Resultado.noRealizado)
        for (final m in t.materiales.keys)
          m: CatalogoService.material(m)?.precioUnitario ?? 0,
    },
  );

  /// Al corregir una boleta, lo que ya estaba conserva su precio.
  Tarifa conservando(Tarifa? anterior) => anterior == null
      ? this
      : Tarifa(
          anterior.k,
          {
            for (final e in baremos.entries)
              e.key: _guardado(anterior.baremos[e.key]) ?? e.value,
          },
          {
            for (final e in materiales.entries)
              e.key: _guardado(anterior.materiales[e.key]) ?? e.value,
          },
        );

  static double? _guardado(double? x) => (x ?? 0) > 0 ? x : null;

  /// Costo de un baremo: precio base por el factor K. Si no tenía precio
  /// cuando se guardó, usa el de ahora.
  double costoBaremo(String id) => _redondear(
    (_guardado(baremos[id]) ?? CatalogoService.baremo(id)?.precio ?? 0) * k,
  );

  double precioMaterial(String id) =>
      _guardado(materiales[id]) ??
      CatalogoService.material(id)?.precioUnitario ??
      0;

  /// Algún precio guardado ya no es el de [hoy].
  bool distinta(Tarifa hoy) {
    bool cambio(Map<String, double> a, Map<String, double> b) =>
        a.entries.any((e) => e.value > 0 && (b[e.key] ?? e.value) != e.value);
    return k != hoy.k ||
        cambio(baremos, hoy.baremos) ||
        cambio(materiales, hoy.materiales);
  }

  Map<String, dynamic> toJson() => {
    'k': k,
    'baremos': baremos,
    'materiales': materiales,
  };

  static Tarifa? deJson(Object? j) {
    if (j is! Map) return null;
    Map<String, double> m(Object? x) => {
      for (final e in (x as Map? ?? const {}).entries)
        '${e.key}': (e.value as num).toDouble(),
    };
    return Tarifa(
      (j['k'] as num? ?? 1).toDouble(),
      m(j['baremos']),
      m(j['materiales']),
    );
  }
}

/// «S/ 1 234.50», con espacios que no se parten.
String soles(double x) {
  final s = x.abs().toStringAsFixed(2);
  final entero = s
      .substring(0, s.length - 3)
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '\u00a0');
  return '${x < 0 ? '−' : ''}S/\u00a0$entero${s.substring(s.length - 3)}';
}

/// Lo que produjo un técnico en el lote.
class ProduccionTecnico {
  final String empresa, dni, nombre;
  int efectivas = 0, noEfectivas = 0;

  /// Mano de obra por tipo de trabajo.
  final Map<String, double> porTipo = {};
  ProduccionTecnico(this.empresa, this.dni, this.nombre);

  int get boletas => efectivas + noEfectivas;
  double get total => aCentavos(porTipo.values.fold(0, (s, x) => s + x));
}

/// Actividades cobradas contra materiales usados, de un mismo tipo.
class Comparacion {
  final String tipoTrabajo, categoria;
  int cobradas = 0, conMaterial = 0;
  Comparacion(this.tipoTrabajo, this.categoria);
  int get diferencia => conMaterial - cobradas;
}

const tiposTrabajo = ['MANTENIMIENTO ORM', 'DEFICIENCIAS'];
const categoriasComparadas = [
  'CERRADURA', 'MEDIDOR', 'MICAS', 'TAPAS', 'TERMICO', //
];

/// Las cuentas del lote: lo mismo que las hojas PRODUCCION y RESUMEN.
class CuentasLote {
  final List<ProduccionTecnico> tecnicos;
  final List<Comparacion> comparaciones;
  final double manoObra, materiales;

  /// Baremos usados que no tienen precio: su monto falta en el total.
  final List<String> sinPrecio;

  const CuentasLote._(
    this.tecnicos,
    this.comparaciones,
    this.manoObra,
    this.materiales,
    this.sinPrecio,
  );

  factory CuentasLote(List<BoletaDigitada> boletas) {
    final porTecnico = <String, ProduccionTecnico>{};
    final comparar = {
      for (final t in tiposTrabajo)
        for (final c in categoriasComparadas) '$t|$c': Comparacion(t, c),
    };
    final faltan = <String>{};
    var mo = 0.0, mat = 0.0;
    for (final b in boletas) {
      final tipo = b.trabajo.tipoTrabajo.toUpperCase();
      String v(String k) => (b.campos[k] ?? '').trim();
      final dni = v('tecnico_dni'), nombre = v('tecnico_nombre');
      final p = porTecnico.putIfAbsent(
        dni.isEmpty ? nombre.toUpperCase() : dni,
        () => ProduccionTecnico(v('razon_social'), dni, nombre),
      );
      b.trabajo.resultado == Resultado.noRealizado
          ? p.noEfectivas++
          : p.efectivas++;
      final costo = b.costoManoObra;
      p.porTipo[tipo] = (p.porTipo[tipo] ?? 0) + costo;
      mo += costo;
      mat += b.costoMateriales;
      for (final id in b.trabajo.baremos(b.contexto)) {
        final x = CatalogoService.baremo(id);
        comparar['$tipo|${x?.categoria}']?.cobradas++;
        if (b.tarifaUsada.costoBaremo(id) <= 0) {
          faltan.add(id);
        }
      }
      if (b.trabajo.resultado == Resultado.noRealizado) continue;
      for (final e in b.trabajo.materiales.entries) {
        if (e.value <= 0) continue;
        final c = CatalogoService.material(e.key)?.categoria;
        comparar['$tipo|$c']?.conMaterial++;
      }
    }
    return CuentasLote._(
      porTecnico.values.toList()..sort((a, b) {
        final e = a.empresa.compareTo(b.empresa);
        return e != 0 ? e : b.total.compareTo(a.total);
      }),
      comparar.values.toList(),
      aCentavos(mo),
      aCentavos(mat),
      faltan.toList()..sort(),
    );
  }
}
