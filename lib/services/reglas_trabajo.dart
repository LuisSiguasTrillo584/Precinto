import '../models/catalogo.dart';
import 'catalogo_service.dart';
import 'tarifas.dart';

/// Reglas del oficio: cada actividad (baremo) lleva casi siempre el mismo juego de materiales. Aquí se escriben esas reglas en un
/// solo lugar para que el formulario, los avisos y la exportación coincidan.

const String nd = 'n.d.';

enum Resultado { realizado, noRealizado }

class Actividad {
  final String id;
  final String etiqueta;
  final String tipoActuacion;

  /// Tecla rápida (Ctrl + número).
  final int tecla;

  const Actividad(this.id, this.etiqueta, this.tipoActuacion, this.tecla);
}

const actividades = <Actividad>[
  Actividad('MED', 'Cambio de medidor', 'MEDIDOR', 1),
  Actividad('CER', 'Cerradura', 'CERRADURA', 2),
  Actividad('MIC', 'Mica o visor', 'MICAS', 3),
  Actividad('TAP', 'Tapa', 'TAPAS', 4),
  Actividad('TER', 'Interruptor termomagnético', 'TERMICO', 5),
  Actividad('REJ', 'Reja (retiro y reposición)', 'REJA', 6),
];

const trabajosAdicionales = ['Rotulado', 'Limpieza', 'Pintado'];

/// Motivos de "no realizado" que más se repiten, escritos con delicadeza.
const motivosNoRealizado = [
  'El cliente no autorizó el trabajo',
  'Reja soldada',
  'Reja o candado, sin acceso',
  'No había nadie en el lugar',
  'Servicio ya normalizado',
  'Servicio en poste: otra área',
  'Caja en riesgo, requiere traslado',
  'Servicio interno',
  motivoOtro,
];

/// Se elige para escribir un motivo que no está en la lista.
const motivoOtro = 'Otro motivo';

/// Los motivos guardados con versiones anteriores, con su nombre de ahora.
String motivoActual(String m) => switch (m) {
  'El cliente no permitió el trabajo' => 'El cliente no autorizó el trabajo',
  'Otro' => motivoOtro,
  _ => m,
};

/// Baremos que ponen las actividades y la visita: no se eligen a mano.
const baremosAutomaticos = {
  'SRV01', 'SRV02', 'SRV03', 'SRV06', 'SRV07', 'SRV08', 'SRV09', 'SRV13', //
};

/// Código con el que la empresa conoce el baremo.
String codigoBaremo(String id) =>
    CatalogoService.baremo(id)?.codigoOficial ?? id;

/// El baremo en minúsculas, para leerlo en pantalla.
String nombreBaremo(String codigo) {
  final a = (CatalogoService.baremo(codigo)?.actividad ?? codigo)
      .toLowerCase()
      .replaceFirst(RegExp(r'\.+$'), '');
  return a.isEmpty ? codigo : '${a[0].toUpperCase()}${a.substring(1)}';
}

/// Con cambio de medidor es Mantenimiento ORM; sin él, Deficiencias.
const tipoOrm = 'MANTENIMIENTO ORM', tipoDeficiencias = 'DEFICIENCIAS';
const mantenimientoOrm = 'Mantenimiento ORM';
const deficiencias = 'Deficiencias';

/// Lo que más se encuentra y se reporta a la oficina.
const corrienteEnTapa = 'Corriente en la tapa';
const hallazgosComunes = [
  corrienteEnTapa,
  'Cables expuestos',
  'Caja dañada',
  'Humedad en la caja',
];
const noEfectivo = 'No efectivo';

const matPintura = 'MT-606';

/// Contexto que decide qué material corresponde (fase, interruptor, tipo).
class ContextoTrabajo {
  final bool trifasico;
  final String tipoInterruptor; // BIP / TRIP
  final String amperajeInterruptor; // 25, 32, 50, 63...
  final String tipoTrabajo; // MANTENIMIENTO ORM / DEFICIENCIAS

  const ContextoTrabajo({
    this.trifasico = false,
    this.tipoInterruptor = '',
    this.amperajeInterruptor = '',
    this.tipoTrabajo = 'MANTENIMIENTO ORM',
  });

  ContextoTrabajo conTipo(String tipo) => ContextoTrabajo(
    trifasico: trifasico,
    tipoInterruptor: tipoInterruptor,
    amperajeInterruptor: amperajeInterruptor,
    tipoTrabajo: tipo,
  );
}

String baremoDe(String actividadId, ContextoTrabajo c) {
  switch (actividadId) {
    case 'MED':
      return c.trifasico ? 'SRV02' : 'SRV01';
    case 'CER':
      return 'SRV09';
    case 'MIC':
      return 'SRV07';
    case 'TAP':
      return 'SRV06';
    case 'TER':
      return 'SRV03';
    case 'REJ':
      return 'SRV08';
  }
  return '';
}

String interruptorDe(ContextoTrabajo c) {
  final trip =
      c.tipoInterruptor.toUpperCase().startsWith('TRIP') ||
      (c.tipoInterruptor.isEmpty && c.trifasico);
  if (trip) return c.amperajeInterruptor.contains('63') ? 'MT-204' : 'MT-203';
  return c.amperajeInterruptor.contains('50') ? 'MT-202' : 'MT-201';
}

/// Juego de materiales sugerido: matrícula → cantidad.
Map<String, double> kitDe(String actividadId, ContextoTrabajo c) {
  switch (actividadId) {
    case 'MED':
      return {
        c.trifasico ? 'MT-102' : 'MT-101': 1,
        'MT-601': 1,
        'MT-602': 0.8,
        'MT-604': 3,
      };
    case 'CER':
      return {
        'MT-401': 1,
        if (c.tipoTrabajo.toUpperCase().startsWith('DEFICIENCIA')) 'MT-402': 1,
      };
    case 'MIC':
      return {c.trifasico ? 'MT-502' : 'MT-501': 1};
    case 'TAP':
      return {c.trifasico ? 'MT-302' : 'MT-301': 1};
    case 'TER':
      return {interruptorDe(c): 1};
  }
  return {};
}

/// Estado del módulo "Trabajo realizado" de una boleta.
class TrabajoRealizado {
  String tipoTrabajo;
  Resultado? resultado;
  String motivo;
  final Set<String> actividadesMarcadas;
  final Map<String, double> materiales;
  final Set<String> adicionales;

  /// Baremos agregados a mano, además de los que ponen las actividades.
  final Set<String> baremosExtra;

  /// Lo que se encontró y hay que reportar.
  final Set<String> hallazgos;

  TrabajoRealizado({
    this.tipoTrabajo = 'MANTENIMIENTO ORM',
    this.resultado,
    this.motivo = '',
    Set<String>? actividadesMarcadas,
    Map<String, double>? materiales,
    Set<String>? adicionales,
    Set<String>? baremosExtra,
    Set<String>? hallazgos,
  }) : actividadesMarcadas = actividadesMarcadas ?? {},
       materiales = materiales ?? {},
       adicionales = adicionales ?? {},
       baremosExtra = baremosExtra ?? {},
       hallazgos = hallazgos ?? {};

  TrabajoRealizado copia() => TrabajoRealizado(
    tipoTrabajo: tipoTrabajo,
    resultado: resultado,
    motivo: motivo,
    actividadesMarcadas: {...actividadesMarcadas},
    materiales: {...materiales},
    adicionales: {...adicionales},
    baremosExtra: {...baremosExtra},
    hallazgos: {...hallazgos},
  );

  /// No efectiva es que no se hizo ningún trabajo: si se marcó algo antes de
  /// cambiar a «No efectivo», no se guarda. Lo que se reporta sí queda.
  void dejarSinTrabajo() {
    actividadesMarcadas.clear();
    adicionales.clear();
    baremosExtra.clear();
    materiales.clear();
  }

  void alternarHallazgo(String h) =>
      hallazgos.remove(h) ? null : hallazgos.add(h);

  /// La observación escrita por la persona, si hay.
  String get otroHallazgo =>
      hallazgos.where((h) => !hallazgosComunes.contains(h)).firstOrNull ?? '';
  set otroHallazgo(String x) {
    hallazgos.removeWhere((h) => !hallazgosComunes.contains(h));
    if (x.trim().isNotEmpty) hallazgos.add(x.trim());
  }

  /// Lo marcado que se puede repetir en otra casa. El cambio de medidor no:
  /// necesita su propio número.
  Set<String> get fijables => {
    for (final a in actividades)
      if (a.id != 'MED' && actividadesMarcadas.contains(a.id)) a.id,
    for (final a in trabajosAdicionales)
      if (adicionales.contains(a)) a,
  };

  /// Marca lo de siempre en una boleta efectiva que aún no tiene nada.
  void aplicarFijos(Set<String> fijos, ContextoTrabajo c) {
    if (tieneTrabajo) return;
    for (final f in fijos) {
      if (trabajosAdicionales.contains(f)) {
        alternarAdicional(f);
      } else if (actividades.any((a) => a.id == f && f != 'MED')) {
        alternarActividad(f, c.conTipo(tipoTrabajo));
      }
    }
    ajustarTipo(c);
  }

  /// El tipo sale de lo que se hizo. Si no fue efectivo, no se toca.
  void ajustarTipo(ContextoTrabajo c) {
    if (resultado == Resultado.noRealizado || !tieneTrabajo) return;
    final nuevo = actividadesMarcadas.contains('MED')
        ? tipoOrm
        : tipoDeficiencias;
    if (nuevo == tipoTrabajo) return;
    final antes = c.conTipo(tipoTrabajo);
    tipoTrabajo = nuevo;
    reajustar(antes, c.conTipo(nuevo));
  }

  /// Cambia los materiales sugeridos por los que ahora corresponden; lo
  /// agregado a mano se respeta.
  void reajustar(ContextoTrabajo antes, ContextoTrabajo ahora) {
    for (final a in actividadesMarcadas) {
      final viejo = kitDe(a, antes), nuevo = kitDe(a, ahora);
      for (final m in viejo.entries) {
        if (!nuevo.containsKey(m.key) && materiales[m.key] == m.value) {
          materiales.remove(m.key);
        }
      }
      for (final m in nuevo.entries) {
        if (!viejo.containsKey(m.key)) {
          materiales.putIfAbsent(m.key, () => m.value);
        }
      }
    }
  }

  /// Si se llegó a cambiar el medidor, si solo se le dio mantenimiento o si
  /// la visita no fue efectiva. Sale de lo marcado: así nunca se contradice.
  String get clasificacion => switch (resultado) {
    null => '',
    Resultado.noRealizado => noEfectivo,
    Resultado.realizado =>
      actividadesMarcadas.contains('MED') ? mantenimientoOrm : deficiencias,
  };

  /// Se marcó algo de lo que se hizo.
  bool get tieneTrabajo =>
      actividadesMarcadas.isNotEmpty ||
      adicionales.isNotEmpty ||
      baremosExtra.isNotEmpty;

  /// Falta decir por qué no fue efectivo.
  bool get faltaMotivo =>
      resultado == Resultado.noRealizado &&
      (motivo.isEmpty || motivo == motivoOtro);

  /// Marca o desmarca una actividad y agrega o quita su juego de materiales.
  void alternarActividad(String id, ContextoTrabajo c) {
    if (actividadesMarcadas.contains(id)) {
      actividadesMarcadas.remove(id);
      final enUso = <String>{
        for (final otra in actividadesMarcadas) ...kitDe(otra, c).keys,
      };
      for (final m in kitDe(id, c).keys) {
        if (!enUso.contains(m)) materiales.remove(m);
      }
    } else {
      actividadesMarcadas.add(id);
      kitDe(id, c).forEach((m, q) {
        if ((materiales[m] ?? 0) <= 0) materiales[m] = q;
      });
    }
    ajustarTipo(c);
  }

  void alternarAdicional(String nombre) {
    if (adicionales.remove(nombre)) {
      if (nombre == 'Pintado') materiales.remove(matPintura);
    } else {
      adicionales.add(nombre);
      if (nombre == 'Pintado' && (materiales[matPintura] ?? 0) <= 0) {
        materiales[matPintura] = 1;
      }
    }
  }

  void cambiarCantidad(String matricula, double delta) {
    final nuevo = ((materiales[matricula] ?? 0) + delta);
    final redondeado = double.parse(nuevo.toStringAsFixed(2));
    if (redondeado <= 0) {
      materiales.remove(matricula);
    } else {
      materiales[matricula] = redondeado;
    }
  }

  void fijarCantidad(String matricula, double cantidad) {
    if (cantidad <= 0) {
      materiales.remove(matricula);
    } else {
      materiales[matricula] = cantidad;
    }
  }

  List<String> baremos(ContextoTrabajo c) {
    if (resultado == Resultado.noRealizado) return ['SRV13'];
    return [
      for (final a in actividades)
        if (actividadesMarcadas.contains(a.id)) baremoDe(a.id, c),
      ...baremosExtra.toList()..sort(),
    ];
  }
}

/// Avisos de coherencia (no bloquean el guardado, pero se muestran).
List<String> revisarCoherencia(
  TrabajoRealizado t,
  ContextoTrabajo c, {
  required bool seInstaloMedidor,
}) {
  final avisos = <String>[];
  if (t.resultado != Resultado.realizado) return avisos;

  if (t.adicionales.isNotEmpty && t.baremos(c).isEmpty) {
    avisos.add(
      '${t.adicionales.join(', ')} no lleva baremo: no saldrá en mano de obra. '
      'Agrega uno si corresponde.',
    );
  }

  final categorias = <String>{
    for (final e in t.materiales.entries)
      if (e.value > 0) CatalogoService.material(e.key)?.categoria ?? '',
  };

  for (final a in actividades) {
    if (a.id == 'REJ') continue;
    if (t.actividadesMarcadas.contains(a.id) &&
        !categorias.contains(a.tipoActuacion)) {
      avisos.add('Marcaste «${a.etiqueta}» pero no hay material de ese tipo.');
    }
  }
  for (final cat in categorias) {
    final a = actividades.where((x) => x.tipoActuacion == cat);
    if (a.isNotEmpty && !t.actividadesMarcadas.contains(a.first.id)) {
      avisos.add(
        'Hay material de «${a.first.etiqueta}» pero no marcaste esa actividad.',
      );
    }
  }
  final medidores = t.materiales.keys.where(
    (m) => CatalogoService.material(m)?.categoria == 'MEDIDOR',
  );
  for (final m in medidores) {
    final esTri = m == 'MT-102';
    if (esTri != c.trifasico) {
      avisos.add(
        'El medidor de la lista no coincide con la fase '
        '(${c.trifasico ? 'trifásico' : 'monofásico'}).',
      );
    }
  }
  if (t.actividadesMarcadas.contains('MED') && !seInstaloMedidor) {
    avisos.add(
      'Marcaste cambio de medidor, pero no hay datos del medidor '
      'instalado.',
    );
  }
  return avisos;
}

/// Avisos sobre los datos del medidor, útiles en campo y en oficina.
List<String> revisarMedidor(Map<String, String> campos, TrabajoRealizado t) {
  final encontrado = _v(campos['medidor_encontrado']);
  final instalado = _v(campos['medidor_instalado']);
  final deOrden = _v(campos['medidor_orden']);
  bool rara(String id) {
    final s = _v(campos[id]);
    return s.isNotEmpty && double.tryParse(s.replaceAll(',', '.')) == null;
  }

  final distrito = _v(campos['distrito']).toUpperCase();
  final distritoOrden = _v(campos['distrito_orden']).toUpperCase();
  return [
    if (distrito.isNotEmpty &&
        distritoOrden.isNotEmpty &&
        distrito != distritoOrden)
      'El distrito fijo ($distrito) no es el de la orden ($distritoOrden).',
    if (encontrado.isNotEmpty && deOrden.isNotEmpty && encontrado != deOrden)
      'El medidor encontrado ($encontrado) no es el de la orden ($deOrden).',
    if (t.actividadesMarcadas.contains('MED') &&
        instalado.isNotEmpty &&
        instalado == encontrado)
      'El medidor instalado tiene el mismo número que el retirado.',
    if (rara('estado_encontrado') || rara('estado_instalado'))
      'La lectura debería ser un número.',
  ];
}

String _num(double q) =>
    q == q.roundToDouble() ? q.toInt().toString() : q.toString();

String _v(String? s) {
  final t = (s ?? '').trim();
  return t == nd ? '' : t;
}

/// Observación con el mismo estilo que se escribía en la oficina,
/// armada solo con los datos de la boleta.
String observacionAutomatica({
  required TrabajoRealizado t,
  required Map<String, String> campos,
  required ContextoTrabajo c,
}) {
  String medidor(String sufijo) => [
    _v(campos['medidor_$sufijo']),
    _v(campos['marca_$sufijo']),
    if (_v(campos['estado_$sufijo']).isNotEmpty)
      'estado ${_v(campos['estado_$sufijo'])}',
    if (_v(campos['factor_$sufijo']).isNotEmpty)
      'factor ${_v(campos['factor_$sufijo'])}',
    if (_v(campos['capacidad_$sufijo']).isNotEmpty)
      'capacidad ${_v(campos['capacidad_$sufijo'])}',
  ].where((x) => x.isNotEmpty).join(' ');

  final fase = c.trifasico ? 'trifásico' : 'monofásico';
  final encontrado = medidor('encontrado');

  if (t.resultado == Resultado.noRealizado) {
    final m = t.motivo.isEmpty ? 'sin motivo' : t.motivo;
    return 'No efectivo: $m.'
        '${encontrado.isEmpty ? '' : ' Medidor encontrado $fase $encontrado.'}'
        '${t.hallazgos.isEmpty ? '' : ' Reportar: ${t.hallazgos.join(', ')}.'}';
  }

  final partes = <String>[];
  if (t.actividadesMarcadas.contains('MED')) {
    final instalado = medidor('instalado');
    partes.add(
      'Se cambió medidor $fase $encontrado por medidor $fase '
              '${instalado.isEmpty ? 'nuevo' : instalado}.'
          .replaceAll(RegExp(r'\s+'), ' '),
    );
  } else if (encontrado.isNotEmpty) {
    partes.add('Medidor $fase $encontrado.');
  }

  final mats = <String>[];
  for (final m in CatalogoService.obtenerMateriales()) {
    final q = t.materiales[m.matricula] ?? 0;
    if (q <= 0 || m.categoria == 'MEDIDOR') continue;
    mats.add('${_num(q)} ${m.nombre.toLowerCase()}');
  }
  if (mats.isNotEmpty) partes.add('Se colocó ${mats.join(' + ')}.');
  if (t.adicionales.isNotEmpty) partes.add('${t.adicionales.join(', ')}.');
  for (final b in t.baremosExtra.toList()..sort()) {
    partes.add('${nombreBaremo(b)}.');
  }
  if (t.hallazgos.isNotEmpty) {
    partes.add('Reportar: ${t.hallazgos.join(', ')}.');
  }
  return partes.join(' ');
}

/// Columnas de las hojas de la liquidación.
const columnasManoObra = [
  'CONTRATO',
  'CONTRATISTA',
  'TIPO DE TRABAJO',
  'Boleta',
  'CLIENTE (SUMINISTRO)',
  'ORDEN TRABAJO',
  'TDC',
  'FASE',
  'DISTRITO',
  'FECHA DE EJECUCION',
  'EFECTIVO / NO EFECTIVO',
  'OBSERVACION',
  'DNI (TECNCIO)',
  'NOMBRE DE EMPLEADO',
  'RAZON SOCIAL',
  'SED',
  'BAREMO2',
  'SERVICIO WIN',
  'DESCRIPCION DEL BAREMO',
  'COSTO \$ BAREMO',
  'PROYECTO',
  'TIPO DE ACTUACION',
];

const columnasMateriales = [
  'SUMINISTRO',
  'ORDEN DE TRABAJO',
  'FECHA DE EJECUCION',
  'DNI (TECNCIO)',
  'NOMBRE DE EMPLEADO',
  'OBSERVACION',
  'MATRICULA',
  'Propietario de Material',
  'DESCRIPCION DEL MATERIAL',
  'CANTIDAD DE MATERIAL (UTILIZADA)',
  'UNIDAD DE MEDIDA',
  'Precio Unitario',
  'medidor encontrado',
  'lectura',
  'SERIE DEL MEDIDOR INSTALADA',
  'MARCA',
  'MODELO',
  'LECTURA INICIAL',
  'PROYECTO',
  'TIPO DE ACTUACION',
];

/// Una fila por actividad (hoja LIQUIDACION M.O).
List<List<Object?>> filasManoObra({
  required TrabajoRealizado t,
  required Map<String, String> campos,
  required ContextoTrabajo c,
  required String observacion,
  String razonSocial = '',
  Tarifa? tarifa,
}) {
  final precios = tarifa ?? Tarifa.de(t, c);
  final tipo = t.tipoTrabajo.toUpperCase();
  final efectivo = t.resultado == Resultado.noRealizado
      ? 'No Realizado'
      : 'Realizado';
  return [
    for (final b in t.baremos(c))
      [
        _v(campos['contrato']),
        _v(campos['contratista']),
        tipo,
        _v(campos['boleta']),
        _v(campos['suministro']),
        _v(campos['orden']),
        _v(campos['tdc']),
        c.trifasico ? 'TRIFASICO' : 'MONOFASICO',
        _v(campos['distrito']),
        _v(campos['fecha']),
        efectivo,
        observacion,
        _v(campos['tecnico_dni']),
        _v(campos['tecnico_nombre']),
        razonSocial.isNotEmpty ? razonSocial : _v(campos['razon_social']),
        _v(campos['sed']),
        codigoBaremo(b),
        '',
        CatalogoService.baremo(b)?.actividad ?? '',
        switch (precios.costoBaremo(b)) {
          0 => null,
          final p => p,
        },
        tipo,
        CatalogoService.baremo(b)?.categoria ?? '',
      ],
  ];
}

/// Una fila por material (hoja MATERIALES).
List<List<Object?>> filasMateriales({
  required TrabajoRealizado t,
  required Map<String, String> campos,
  required String observacion,
  Tarifa? tarifa,
}) {
  if (t.resultado == Resultado.noRealizado) return [];
  final tipo = t.tipoTrabajo.toUpperCase();
  final filas = <List<Object?>>[];
  for (final m in CatalogoService.obtenerMateriales()) {
    final q = t.materiales[m.matricula] ?? 0;
    if (q <= 0) continue;
    final esMedidor = m.categoria == 'MEDIDOR';
    filas.add([
      _v(campos['suministro']),
      _v(campos['orden']),
      _v(campos['fecha']),
      _v(campos['tecnico_dni']),
      _v(campos['tecnico_nombre']),
      observacion,
      m.codigoOficial,
      m.propietario,
      m.descripcion,
      q,
      m.unidad,
      switch (tarifa?.precioMaterial(m.matricula) ?? m.precioUnitario) {
        0 => null,
        final p => p,
      },
      _v(campos['medidor_encontrado']),
      _v(campos['estado_encontrado']),
      esMedidor ? _v(campos['medidor_instalado']) : '',
      esMedidor ? _v(campos['marca_instalado']) : '',
      esMedidor ? _v(campos['tipo_modelo_instalado']) : '',
      esMedidor ? _v(campos['estado_instalado']) : '',
      tipo,
      m.categoria == 'OTROS' ? '' : m.categoria,
    ]);
  }
  return filas;
}

MaterialCatalogo? materialPorMatricula(String m) => CatalogoService.material(m);
