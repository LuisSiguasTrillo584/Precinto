import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart' as xl;
import 'package:flutter/foundation.dart';

import '../models/catalogo.dart';
import '../models/firma.dart';
import 'catalogo_service.dart';
import 'plantilla_service.dart';
import 'preferencias_service.dart';
import 'reglas_trabajo.dart';
import 'tarifas.dart';

/// Quién hizo la boleta: el técnico en el lugar, o la oficina al digitar una
/// boleta escaneada.
enum Origen { campo, oficina }

/// Camino de una boleta de campo: la tiene el técnico, la recibió la oficina
/// o ya salió en un lote cerrado.
enum Entrega { enCampo, entregada, cerrada }

/// Una boleta completa, lista para pasar al Excel.
class BoletaDigitada {
  final String id;
  final DateTime guardada;
  final String documento;
  final Map<String, String> campos;
  final TrabajoRealizado trabajo;
  final bool trifasico;
  final String observacion;
  final List<String> avisos;
  final Origen origen;
  final Entrega entrega;
  final Firma? firmaCliente;
  final Firma? firmaTecnico;

  /// Lo que el técnico avisa a la oficina sobre una boleta ya hecha.
  final String nota;

  /// La oficina cambió algo después de que el cliente firmó.
  final bool corregida;

  /// Precios con los que entró a la oficina. Null mientras está en campo.
  final Tarifa? tarifa;

  BoletaDigitada({
    required this.id,
    required this.guardada,
    required this.documento,
    required this.campos,
    required this.trabajo,
    required this.trifasico,
    required this.observacion,
    required this.avisos,
    this.origen = Origen.oficina,
    this.entrega = Entrega.entregada,
    this.firmaCliente,
    this.firmaTecnico,
    this.nota = '',
    this.corregida = false,
    this.tarifa,
  });

  bool get deCampo => origen == Origen.campo;

  /// Avisos que debe mirar la oficina.
  List<String> get porRevisar => [
    ...avisos,
    if (nota.isNotEmpty) 'El técnico avisa: $nota',
  ];

  BoletaDigitada con({Entrega? entrega, String? nota, Tarifa? tarifa}) =>
      BoletaDigitada(
        id: id,
        guardada: guardada,
        documento: documento,
        campos: campos,
        trabajo: trabajo,
        trifasico: trifasico,
        observacion: observacion,
        avisos: avisos,
        origen: origen,
        entrega: entrega ?? this.entrega,
        firmaCliente: firmaCliente,
        firmaTecnico: firmaTecnico,
        nota: nota ?? this.nota,
        corregida: corregida,
        tarifa: tarifa ?? this.tarifa,
      );

  /// La boleta con los precios de hoy.
  BoletaDigitada conPreciosDeHoy() => con(tarifa: Tarifa.de(trabajo, contexto));

  Tarifa get tarifaUsada => tarifa ?? Tarifa.de(trabajo, contexto);

  double get costoManoObra {
    final t = tarifaUsada;
    return trabajo.baremos(contexto).fold(0, (s, b) => s + t.costoBaremo(b));
  }

  double get costoMateriales {
    if (trabajo.resultado == Resultado.noRealizado) return 0;
    final t = tarifaUsada;
    return trabajo.materiales.entries.fold(
      0,
      (s, e) => s + (e.value > 0 ? e.value * t.precioMaterial(e.key) : 0),
    );
  }

  ContextoTrabajo get contexto => ContextoTrabajo(
    trifasico: trifasico,
    tipoInterruptor: campos['interruptor_tipo'] ?? '',
    amperajeInterruptor: campos['interruptor_amperaje'] ?? '',
    tipoTrabajo: trabajo.tipoTrabajo,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'guardada': guardada.toIso8601String(),
    'documento': documento,
    'campos': campos,
    'trifasico': trifasico,
    'observacion': observacion,
    'avisos': avisos,
    'origen': origen.name,
    'entrega': entrega.name,
    if (firmaCliente != null) 'firmaCliente': firmaCliente!.toJson(),
    if (firmaTecnico != null) 'firmaTecnico': firmaTecnico!.toJson(),
    if (nota.isNotEmpty) 'nota': nota,
    if (corregida) 'corregida': true,
    if (tarifa != null) 'tarifa': tarifa!.toJson(),
    'trabajo': {
      'tipo': trabajo.tipoTrabajo,
      'resultado': trabajo.resultado?.name,
      'motivo': trabajo.motivo,
      'actividades': trabajo.actividadesMarcadas.toList(),
      'materiales': trabajo.materiales,
      'adicionales': trabajo.adicionales.toList(),
      'baremos': trabajo.baremosExtra.toList(),
      'hallazgos': trabajo.hallazgos.toList(),
    },
  };

  factory BoletaDigitada.fromJson(Map<String, dynamic> j) {
    final t = j['trabajo'] as Map<String, dynamic>;
    final marcadas = Set<String>.from(t['actividades'] as List);
    // Antes el tipo se elegía a mano. Lo que sigue abierto toma la regla del
    // oficio; lo de lotes ya cerrados se queda como salió.
    final porRegla =
        t['resultado'] == Resultado.realizado.name &&
        j['entrega'] != Entrega.cerrada.name;
    return BoletaDigitada(
      id: j['id'] as String,
      guardada: DateTime.parse(j['guardada'] as String),
      documento: j['documento'] as String? ?? '',
      campos: Map<String, String>.from(j['campos'] as Map),
      trifasico: j['trifasico'] as bool? ?? false,
      observacion: j['observacion'] as String? ?? '',
      avisos: List<String>.from(j['avisos'] as List? ?? const []),
      origen: Origen.values.asNameMap()[j['origen']] ?? Origen.oficina,
      entrega: Entrega.values.asNameMap()[j['entrega']] ?? Entrega.entregada,
      firmaCliente: Firma.deJson(j['firmaCliente']),
      firmaTecnico: Firma.deJson(j['firmaTecnico']),
      nota: j['nota'] as String? ?? '',
      corregida: j['corregida'] as bool? ?? false,
      tarifa: Tarifa.deJson(j['tarifa']),
      trabajo: TrabajoRealizado(
        tipoTrabajo: porRegla
            ? (marcadas.contains('MED') ? tipoOrm : tipoDeficiencias)
            : t['tipo'] as String? ?? tipoOrm,
        resultado: Resultado.values
            .where((r) => r.name == t['resultado'])
            .firstOrNull,
        motivo: motivoActual(t['motivo'] as String? ?? ''),
        actividadesMarcadas: marcadas,
        materiales: (t['materiales'] as Map).map(
          (k, v) => MapEntry(k as String, (v as num).toDouble()),
        ),
        adicionales: Set<String>.from(t['adicionales'] as List),
        baremosExtra: Set<String>.from(t['baremos'] as List? ?? const []),
        hallazgos: Set<String>.from(t['hallazgos'] as List? ?? const []),
      ),
    );
  }

  List<List<Object?>> get filasMO => filasManoObra(
    t: trabajo,
    campos: campos,
    c: contexto,
    observacion: observacion,
    tarifa: tarifaUsada,
  );

  List<List<Object?>> get filasMat => filasMateriales(
    t: trabajo,
    campos: campos,
    observacion: observacion,
    tarifa: tarifaUsada,
  );
}

/// Boletas del día. Se guardan solas en la carpeta de la app del usuario
/// (%APPDATA%\Precinto), para no perder nada si se cierra el programa.
class LoteService extends ChangeNotifier {
  LoteService._();
  static final LoteService instancia = LoteService._();

  final List<BoletaDigitada> boletas = [];
  bool _cargado = false;

  /// Solo para pruebas: carpeta temporal en lugar de %APPDATA%.
  static Directory? carpetaDePrueba;

  /// Los ejemplos viven en su propia carpeta: nunca se mezclan con lo real.
  static bool enEjemplos = false;

  static Directory? carpetaDatos() {
    final raiz = _raiz();
    return enEjemplos
        ? Directory('${raiz.path}${Platform.pathSeparator}ejemplos')
        : raiz;
  }

  static Directory _raiz() {
    if (carpetaDePrueba != null) return carpetaDePrueba!;
    final base =
        Platform.environment['APPDATA'] ??
        Platform.environment['HOME'] ??
        Directory.systemTemp.path;
    return Directory('$base${Platform.pathSeparator}Precinto');
  }

  File? get _archivo {
    final dir = carpetaDatos();
    if (dir == null) return null;
    return File('${dir.path}${Platform.pathSeparator}lote_actual.json');
  }

  Future<void> cargar() async {
    if (_cargado) return;
    _cargado = true;
    try {
      final f = _archivo;
      if (f != null && await f.exists()) {
        final datos = jsonDecode(await f.readAsString()) as List;
        boletas
          ..clear()
          ..addAll(
            datos.map(
              (e) => BoletaDigitada.fromJson(e as Map<String, dynamic>),
            ),
          );
        notifyListeners();
      }
    } catch (e) {
      debugPrint('No se pudo leer el lote guardado: $e');
    }
  }

  /// Vuelve a leer del disco (al entrar o salir de los ejemplos).
  Future<void> recargar() async {
    boletas.clear();
    documentosCerrados.clear();
    _cargado = false;
    await cargar();
    notifyListeners();
  }

  /// Lo que ve la oficina: lo que digitó y lo que ya le entregaron.
  List<BoletaDigitada> get deOficina =>
      boletas.where((b) => b.entrega == Entrega.entregada).toList();

  /// Lo que hizo el técnico, entregado o no.
  List<BoletaDigitada> get deCampo => boletas.where((b) => b.deCampo).toList();

  List<BoletaDigitada> get sinEntregar =>
      boletas.where((b) => b.entrega == Entrega.enCampo).toList();

  Future<void> cambiarTodas(
    BoletaDigitada Function(BoletaDigitada) cambio,
  ) async {
    for (var i = 0; i < boletas.length; i++) {
      boletas[i] = cambio(boletas[i]);
    }
    notifyListeners();
    await _guardar();
  }

  Future<void> reemplazar(List<BoletaDigitada> todas) async {
    boletas
      ..clear()
      ..addAll(todas);
    notifyListeners();
    await _guardar();
  }

  /// Cierra el lote de la oficina. Lo de campo no se borra: el técnico lo
  /// sigue viendo en «Mi trabajo».
  Future<void> cerrarLote() {
    documentosCerrados.addAll(deOficina.map((b) => b.documento));
    return reemplazar([
      for (final b in boletas)
        if (b.entrega != Entrega.entregada)
          b
        else if (b.deCampo)
          b.con(entrega: Entrega.cerrada),
    ]);
  }

  /// Escaneos de lotes ya cerrados desde que se abrió el programa, para no
  /// volver a mostrarlos como pendientes.
  final Set<String> documentosCerrados = {};

  /// Siguiente número para una boleta hecha en campo: 9, los tres últimos
  /// números del DNI del técnico y un correlativo. Así, dos técnicos con dos
  /// equipos no repiten el mismo número.
  String siguienteNumero() {
    final dni = PreferenciasService.instancia.tecnicoDni;
    final serie = '9${dni.length < 3 ? '000' : dni.substring(dni.length - 3)}';
    var n = 0;
    for (final x in [
      for (final b in deCampo) b.campos['boleta'] ?? '',
      PreferenciasService.instancia.ultimoNumero,
    ]) {
      if (!x.startsWith(serie) || x.length < 7) continue;
      final c = int.tryParse(x.substring(4)) ?? 0;
      if (c > n) n = c;
    }
    return '$serie${'${n + 1}'.padLeft(3, '0')}';
  }

  Future<void> _guardar() async {
    try {
      final f = _archivo;
      if (f == null) return;
      await f.parent.create(recursive: true);
      await f.writeAsString(
        jsonEncode(boletas.map((b) => b.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('No se pudo guardar el lote: $e');
    }
  }

  Future<void> agregar(BoletaDigitada b) async {
    // Al corregir una boleta se queda en su lugar de la lista
    final i = boletas.indexWhere((x) => x.id == b.id);
    if (i >= 0) {
      boletas[i] = b;
    } else {
      boletas.add(b);
    }
    notifyListeners();
    await _guardar();
  }

  Future<void> quitar(String id) async {
    boletas.removeWhere((b) => b.id == id);
    notifyListeners();
    await _guardar();
  }

  Future<void> insertar(int indice, BoletaDigitada b) async {
    boletas.insert(indice.clamp(0, boletas.length), b);
    notifyListeners();
    await _guardar();
  }

  Future<void> vaciar() async {
    boletas.clear();
    notifyListeners();
    await _guardar();
  }

  bool yaExisteBoleta(String numero, {String? exceptoId}) => boletas.any(
    (b) => b.id != exceptoId && (b.campos['boleta'] ?? '') == numero,
  );
}

/// Archivo con las boletas de campo, para pasarlas a otra computadora.
String empaquetar(List<BoletaDigitada> boletas) => jsonEncode({
  'precinto': 1,
  'materiales': [for (final m in CatalogoService.propios) m.toJson()],
  'baremos': [for (final b in CatalogoService.baremosPropios) b.toJson()],
  'boletas': [for (final b in boletas) b.toJson()],
});

/// Lee un archivo de campo. Lanza [FormatException] si no es de Precinto.
({
  List<BoletaDigitada> boletas,
  List<MaterialCatalogo> materiales,
  List<BaremoCatalogo> baremos,
})
desempaquetar(String texto) {
  final Object? j;
  try {
    j = jsonDecode(texto);
  } catch (_) {
    throw const FormatException('no es un archivo de Precinto');
  }
  if (j is! Map || j['precinto'] != 1 || j['boletas'] is! List) {
    throw const FormatException('no es un archivo de Precinto');
  }
  try {
    return (
      boletas: [
        for (final b in j['boletas'] as List)
          BoletaDigitada.fromJson(
            b as Map<String, dynamic>,
          ).con(entrega: Entrega.entregada),
      ],
      materiales: [
        for (final m in j['materiales'] as List? ?? const [])
          MaterialCatalogo.deJson(m as Map<String, dynamic>),
      ],
      baremos: [
        for (final b in j['baremos'] as List? ?? const [])
          BaremoCatalogo.deJson(b as Map<String, dynamic>),
      ],
    );
  } catch (_) {
    throw const FormatException('el archivo está incompleto o dañado');
  }
}

/// Convierte un valor a celda de Excel respetando los tipos de la
/// liquidación: números sin ceros a la izquierda como número (para que
/// BUSCARV los encuentre), fechas dd/mm/aaaa como fecha y el resto como texto.
xl.CellValue? celdaExcel(Object? v) {
  if (v == null) return null;
  if (v is int) return xl.IntCellValue(v);
  if (v is double) {
    return v == v.roundToDouble()
        ? xl.IntCellValue(v.toInt())
        : xl.DoubleCellValue(v);
  }
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  if (RegExp(r'^[1-9]\d{0,14}$').hasMatch(s)) {
    return xl.IntCellValue(int.parse(s));
  }
  final f = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$').firstMatch(s);
  if (f != null) {
    final d = int.parse(f.group(1)!), m = int.parse(f.group(2)!);
    final a = int.parse(f.group(3)!);
    if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
      return xl.DateCellValue(year: a, month: m, day: d);
    }
  }
  return xl.TextCellValue(s);
}

/// Columnas de la hoja BOLETAS: todos los campos de la plantilla, en orden,
/// más el trabajo realizado. Así el Excel guarda la boleta completa.
List<MapEntry<String, String>> columnasBoleta() {
  final cols = <MapEntry<String, String>>[];
  for (final s in PlantillaService.inspeccionElectrica().secciones) {
    for (final c in s.campos) {
      cols.add(MapEntry(c.id, c.etiqueta.toUpperCase()));
    }
    for (final f in s.filasTabla) {
      cols.add(
        MapEntry(f.encontradoId, '${f.concepto} REGISTRADO'.toUpperCase()),
      );
      cols.add(
        MapEntry(f.instaladoId, '${f.concepto} INSTALADO'.toUpperCase()),
      );
    }
  }
  return cols;
}

const columnasTrabajo = [
  'TIPO DE TRABAJO',
  'EFECTIVO / NO EFECTIVO',
  'SE CAMBIO EL MEDIDOR',
  'MOTIVO NO EFECTIVO',
  'BAREMOS',
  'MATERIALES',
  'ADICIONALES',
  'POR REPORTAR',
  'COSTO MANO DE OBRA',
  'COSTO MATERIALES',
  'AVISOS',
  'ORIGEN',
  'DOCUMENTO ESCANEADO',
  'REGISTRADA EL',
];

List<Object?> filaBoleta(
  BoletaDigitada b,
  List<MapEntry<String, String>> cols,
) {
  final t = b.trabajo;
  String n(double q) =>
      q == q.roundToDouble() ? q.toInt().toString() : q.toString();
  final mats = [
    for (final e in t.materiales.entries)
      if (e.value > 0)
        '${CatalogoService.material(e.key)?.nombre ?? e.key} x${n(e.value)}',
  ].join('; ');
  final g = b.guardada;
  String dd(int x) => x.toString().padLeft(2, '0');
  return [
    for (final c in cols) b.campos[c.key] ?? '',
    t.tipoTrabajo,
    t.resultado == Resultado.noRealizado
        ? noEfectivo
        : t.resultado == Resultado.realizado
        ? 'Efectivo'
        : '',
    t.resultado == Resultado.realizado
        ? (t.actividadesMarcadas.contains('MED') ? 'SI' : 'NO')
        : '',
    t.motivo,
    t.baremos(b.contexto).map(codigoBaremo).join(', '),
    mats,
    t.adicionales.join(', '),
    t.hallazgos.join(', '),
    aCentavos(b.costoManoObra),
    aCentavos(b.costoMateriales),
    b.porRevisar.join(' | '),
    b.deCampo ? 'Campo' : 'Oficina',
    b.documento,
    '${dd(g.day)}/${dd(g.month)}/${g.year} ${dd(g.hour)}:${dd(g.minute)}',
  ];
}

/// Hoja PRODUCCION: mano de obra por técnico, con el total al final.
List<List<Object?>> filasProduccion(CuentasLote c) {
  double tipo(String t) =>
      aCentavos(c.tecnicos.fold(0, (s, p) => s + (p.porTipo[t] ?? 0)));
  return [
    [
      'RAZON SOCIAL', 'DNI (TECNICO)', 'NOMBRE DE EMPLEADO', 'BOLETAS', //
      'EFECTIVAS', 'NO EFECTIVAS', ...tiposTrabajo, 'TOTAL S/',
    ],
    for (final p in c.tecnicos)
      [
        p.empresa,
        p.dni,
        p.nombre.isEmpty ? '(sin técnico)' : p.nombre,
        p.boletas,
        p.efectivas,
        p.noEfectivas,
        for (final t in tiposTrabajo) aCentavos(p.porTipo[t] ?? 0),
        p.total,
      ],
    [
      'Total general',
      '',
      '',
      c.tecnicos.fold<int>(0, (s, p) => s + p.boletas),
      c.tecnicos.fold<int>(0, (s, p) => s + p.efectivas),
      c.tecnicos.fold<int>(0, (s, p) => s + p.noEfectivas),
      for (final t in tiposTrabajo) tipo(t),
      c.manoObra,
    ],
  ];
}

/// Hoja POR REPORTAR: lo que se encontró en cada casa.
List<List<Object?>> filasReporte(List<BoletaDigitada> boletas) => [
  [
    'OBSERVACION', 'SUMINISTRO', 'CLIENTE', 'DIRECCION', 'DISTRITO', //
    'MEDIDOR', 'FECHA', 'BOLETA', 'TECNICO',
  ],
  for (final b in boletas)
    [
      b.trabajo.hallazgos.join(', '),
      for (final k in const [
        'suministro', 'cliente', 'direccion', 'distrito', //
        'medidor_encontrado', 'fecha', 'boleta', 'tecnico_nombre',
      ])
        b.campos[k] ?? '',
    ],
];

/// Hoja RESUMEN: lo cobrado contra lo usado, y los totales.
List<List<Object?>> filasResumen(CuentasLote c) => [
  for (final t in tiposTrabajo) ...[
    [t],
    ['ACTIVIDAD', 'COBRADAS', 'CON MATERIAL', 'DIFERENCIA'],
    for (final x in c.comparaciones.where((x) => x.tipoTrabajo == t))
      [x.categoria, x.cobradas, x.conMaterial, x.diferencia],
    [''],
  ],
  ['MANO DE OBRA S/', c.manoObra],
  ['MATERIALES S/', c.materiales],
  if (c.sinPrecio.isNotEmpty)
    ['BAREMOS SIN PRECIO', c.sinPrecio.map(codigoBaremo).join(', ')],
];

/// Crea un Excel nuevo con las hojas «LIQUIDACION M.O» y «MATERIALES»,
/// con las mismas columnas de la liquidación. No toca el Excel original.
List<int> exportarLote(List<BoletaDigitada> boletas) {
  final libro = xl.Excel.createExcel();
  final hojaInicial = libro.getDefaultSheet();
  const mo = 'LIQUIDACION M.O';
  const mat = 'MATERIALES';

  const bol = 'BOLETAS';
  xl.CellValue? celda(Object? v) => celdaExcel(v);
  final cols = columnasBoleta();

  libro.appendRow(mo, [for (final c in columnasManoObra) xl.TextCellValue(c)]);
  libro.appendRow(mat, [
    for (final c in columnasMateriales) xl.TextCellValue(c),
  ]);
  libro.appendRow(bol, [
    for (final c in cols) xl.TextCellValue(c.value),
    for (final c in columnasTrabajo) xl.TextCellValue(c),
  ]);
  for (final b in boletas) {
    libro.appendRow(bol, filaBoleta(b, cols).map(celda).toList());
    for (final f in b.filasMO) {
      libro.appendRow(mo, f.map(celda).toList());
    }
    for (final f in b.filasMat) {
      libro.appendRow(mat, f.map(celda).toList());
    }
  }
  void hoja(String nombre, List<List<Object?>> filas) {
    for (final f in filas) {
      libro.appendRow(nombre, f.map(celda).toList());
    }
  }

  final cuentas = CuentasLote(boletas);
  hoja('PRODUCCION', filasProduccion(cuentas));
  hoja('RESUMEN', filasResumen(cuentas));
  final reportes = boletas.where((b) => b.trabajo.hallazgos.isNotEmpty);
  if (reportes.isNotEmpty) {
    hoja('POR REPORTAR', filasReporte(reportes.toList()));
  }
  if (hojaInicial != null &&
      hojaInicial != mo &&
      hojaInicial != mat &&
      hojaInicial != bol) {
    libro.delete(hojaInicial);
  }
  libro.setDefaultSheet(mo);
  return libro.encode() ?? const [];
}
