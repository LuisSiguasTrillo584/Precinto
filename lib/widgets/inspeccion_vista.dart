part of 'inspection_form_widget.dart';

/// Vista compacta de la boleta de inspección: la orden arriba, lo que falta
/// llenar en el centro y el resto plegado con su avance.
const _idsOrden = [
  'boleta', 'suministro', 'orden', 'fecha', 'hora', 'cliente', //
  'direccion', 'distrito',
];

/// Lo que suele repetirse todo el día: su candado se ve siempre.
const _candadoALaVista = {
  'distrito', 'fecha', 'tecnico_dni', 'tecnico_nombre', //
};

/// Datos del medidor que casi nunca vienen llenos: se abren si hacen falta.
const _filasExtra = {
  'serie', 'amperaje', 'tipo_modelo', 'constantes', 'sellos', //
  'candados', 'sellos_bornera',
};

const _idsGrupo = {
  'interruptor': [
    'interruptor_tipo', 'interruptor_amperaje', 'interruptor_marca', //
    'carga_r', 'carga_s', 'carga_t', 'aislamiento_conforme',
    'aislamiento_tierra', 'aislamiento_bajo', 'aislamiento_valor',
  ],
  'vecinos': [
    'suministro_izq', 'suministro_der', 'medidor_izq', 'medidor_der', //
    'caja_conforme', 'tapa_conforme', 'cerradura_conforme', 'caja_cerrada',
  ],
  'cierre': [
    'usuario_nombre', 'usuario_dni', 'parentesco', 'tecnico_dni', //
    'tecnico_nombre', 'observaciones',
  ],
};

extension _VistaInspeccion on InspectionFormWidgetState {
  PlantillaCampoConfig _config(String id) => plantillaActual.secciones
      .expand((s) => s.campos)
      .firstWhere((c) => c.id == id);

  List<PlantillaFilaTablaConfig> get _filasMedidor =>
      plantillaActual.secciones.expand((s) => s.filasTabla).toList();

  static String _raiz(PlantillaFilaTablaConfig f) =>
      f.encontradoId.replaceAll(RegExp(r'_encontrado$'), '');

  bool _llenoId(String id) {
    final v = _valores[id];
    return _texto(id).isNotEmpty || (v != null && v != false && '$v' != '');
  }

  bool get _ordenCompleta => _idsOrden
      .where((id) => _config(id).obligatorio)
      .every((id) => _llenoId(id));

  /// Orden en que avanza Enter: igual que se lee el papel.
  List<String> _ordenLogico() => [
    if (_ordenAbierta) ..._idsOrden,
    for (final f in _filasMedidor)
      if (!_filasExtra.contains(_raiz(f)) || _verTodoMedidor) ...[
        f.encontradoId,
        f.instaladoId,
      ],
    for (final ids in _idsGrupo.values)
      for (final id in ids)
        if (_esDeTexto(id)) id,
  ];

  bool _esDeTexto(String id) => switch (_config(id).tipo) {
    PlantillaCampoTipo.lista ||
    PlantillaCampoTipo.siNo ||
    PlantillaCampoTipo.check => false,
    _ => true,
  };

  Widget _vistaInspeccion(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _cabecera(context),
      const Divider(color: AppColors.cremaBorde),
      Expanded(
        child: SingleChildScrollView(
          key: const ValueKey('formulario'),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_ordenAbierta) _datosOrden(context),
              _medidor(context),
              TrabajoRealizadoPanel(
                trabajo: _trabajo,
                contexto: _contexto(),
                avisos: _avisos(),
                onCambio: () =>
                    _cambiar(() => _trabajo.ajustarTipo(_contexto())),
                onAlternarActividad: _alternarActividad,
              ),
              _grupo(
                context,
                'interruptor',
                'Interruptor, carga y aislamiento',
                _contenidoInterruptor(),
              ),
              _grupo(
                context,
                'vecinos',
                'Vecinos y accesorios en caja',
                _contenidoVecinos(),
              ),
              _grupo(
                context,
                'cierre',
                'Cierre y observación',
                _contenidoCierre(context),
              ),
              if (_mostrarMaterialesClasico) ...[
                const SizedBox(height: 16),
                _moduloMateriales(),
              ],
            ],
          ),
        ),
      ),
      const Divider(),
      _pie(),
    ],
  );

  // ------------------------------------------------------------- Cabecera

  Widget _cabecera(BuildContext context) {
    final chico = Theme.of(context).textTheme.bodySmall!;
    final direccion = [
      _texto('direccion'),
      _texto('distrito'),
    ].where((x) => x.isNotEmpty).map(ResumenCliente.sinGritar).join(', ');
    final boleta = _texto('boleta'), sum = _texto('suministro');
    final linea = [
      if (boleta.isNotEmpty) 'Boleta $boleta',
      if (sum.isNotEmpty) 'Suministro $sum',
    ].join(' · ');
    final detalle = [
      if (_texto('cliente').isNotEmpty)
        ResumenCliente.sinGritar(_texto('cliente')),
      if (_texto('orden').isNotEmpty) 'Orden ${_texto('orden')}',
      if (_texto('fecha').isNotEmpty) _texto('fecha'),
    ].join(' · ');
    return Container(
      color: AppColors.crema,
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_editandoId != null)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Etiqueta(
                      'Corrigiendo una boleta del lote',
                      aviso: true,
                    ),
                  ),
                if (linea.isNotEmpty) Text(linea, style: chico),
                Text(
                  direccion.isEmpty ? 'Boleta nueva' : direccion,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  detalle.isEmpty
                      ? 'Escribe la boleta y el suministro para empezar'
                      : detalle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (_ordenCompleta)
            TextButton(
              onPressed: () => _cambiar(() => _ordenAbierta = !_ordenAbierta),
              child: Text(_ordenAbierta ? 'Listo' : 'Corregir'),
            ),
        ],
      ),
    );
  }

  Widget _datosOrden(BuildContext context) => _bloque(
    context,
    'Datos de la orden',
    LayoutBuilder(
      builder: (_, c) {
        final dos =
            c.maxWidth > 380 * MediaQuery.textScalerOf(context).scale(1);
        final medio = dos ? (c.maxWidth - 12) / 2 : c.maxWidth;
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            for (final id in _idsOrden)
              SizedBox(
                width: id == 'direccion' ? c.maxWidth : medio,
                child: _campoConEtiqueta(id),
              ),
          ],
        );
      },
    ),
  );

  // -------------------------------------------------------------- Medidor

  Widget _medidor(BuildContext context) {
    const nombres = {
      'medidor': 'Número', 'estado': 'Lectura', 'serie': 'N.º de serie', //
      'tipo_modelo': 'Modelo', 'sellos_bornera': 'Sellos de bornera',
    };
    final chico = Theme.of(context).textTheme.bodySmall!;
    const fuerte = TextStyle(fontWeight: FontWeight.w600);
    TableRow fila(PlantillaFilaTablaConfig f) {
      final nombre = nombres[_raiz(f)] ?? f.concepto;
      return TableRow(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(nombre, style: chico),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 3, 5, 3),
            child: _campo(f.encontradoId, '$nombre registrado'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(5, 3, 0, 3),
            child: _campo(f.instaladoId, '$nombre instalado'),
          ),
        ],
      );
    }

    // Primero lo que se lee siempre; el resto, al abrir.
    final filas = _filasMedidor;
    final base = filas.where((f) => !_filasExtra.contains(_raiz(f)));
    final extra = filas.where((f) => _filasExtra.contains(_raiz(f)));
    final llenos = extra
        .expand((f) => [f.encontradoId, f.instaladoId])
        .where(_llenoId)
        .length;
    return _bloque(
      context,
      null,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Table(
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            columnWidths: const {
              0: FlexColumnWidth(.62),
              1: FlexColumnWidth(),
              2: FlexColumnWidth(),
            },
            children: [
              TableRow(
                children: [
                  Text(
                    'Medidor',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Text('Registrado', style: fuerte),
                  const Padding(
                    padding: EdgeInsets.only(left: 5),
                    child: Text('Instalado', style: fuerte),
                  ),
                ],
              ),
              ...base.map(fila),
              if (_verTodoMedidor) ...extra.map(fila),
            ],
          ),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => _cambiar(() => _verTodoMedidor = !_verTodoMedidor),
            child: Text(
              _verTodoMedidor
                  ? 'Mostrar solo lo principal'
                  : 'Serie, modelo, sellos y otros'
                        '${llenos == 0 ? '' : ' ($llenos ${llenos == 1 ? 'lleno' : 'llenos'})'}',
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- Grupos

  Widget _contenidoInterruptor() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _opciones('interruptor_tipo', 'Tipo de interruptor'),
      _opciones('interruptor_amperaje', 'Amperaje'),
      _fila(['interruptor_marca']),
      _fila(
        [
          'carga_r',
          if (_esTrifasico() || _hayCargaST) ...['carga_s', 'carga_t'],
        ],
        etiquetas: const {
          'carga_r': 'Carga R',
          'carga_s': 'Carga S',
          'carga_t': 'Carga T',
        },
      ),
      Wrap(
        spacing: 16,
        children: [
          _casilla('aislamiento_conforme', 'Aislamiento conforme'),
          _casilla('aislamiento_tierra', 'Tierra'),
          _casilla('aislamiento_bajo', 'Bajo aislamiento'),
        ],
      ),
      _fila(
        ['aislamiento_valor'],
        etiquetas: const {'aislamiento_valor': 'Valor de aislamiento (Ω)'},
      ),
    ],
  );

  bool get _hayCargaST => _llenoId('carga_s') || _llenoId('carga_t');

  Widget _contenidoVecinos() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _fila(
        ['suministro_izq', 'suministro_der'],
        etiquetas: const {
          'suministro_izq': 'Suministro izquierdo',
          'suministro_der': 'Suministro derecho',
        },
      ),
      _fila(
        ['medidor_izq', 'medidor_der'],
        etiquetas: const {
          'medidor_izq': 'Medidor izquierdo',
          'medidor_der': 'Medidor derecho',
        },
      ),
      for (final id in [
        'caja_conforme',
        'tapa_conforme',
        'cerradura_conforme',
        'caja_cerrada',
      ])
        _opciones(id, _config(id).etiqueta),
    ],
  );

  Widget _contenidoCierre(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _fila(
        ['usuario_nombre'],
        etiquetas: const {'usuario_nombre': 'Quien atendió'},
      ),
      _fila(
        ['usuario_dni', 'parentesco'],
        etiquetas: const {'usuario_dni': 'DNI de quien atendió'},
      ),
      _fila(
        ['tecnico_dni', 'tecnico_nombre'],
        etiquetas: const {'tecnico_nombre': 'Técnico'},
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton(
          onPressed: _elegirTecnico,
          child: const Text('Elegir técnico de la lista'),
        ),
      ),
      const SizedBox(height: 4),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('Observaciones', style: Theme.of(context).textTheme.bodySmall),
          Flexible(
            child: TextButton(
              onPressed: _escribirObservacion,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text('Escribir por mí')),
                  SizedBox(width: 8),
                  Tecla('Ctrl O'),
                ],
              ),
            ),
          ),
        ],
      ),
      _campo('observaciones', 'Observaciones', lineas: 4),
    ],
  );

  Widget _grupo(BuildContext context, String id, String titulo, Widget hijo) {
    final ids = _idsGrupo[id]!;
    final llenos = ids.where(_llenoId).length;
    final abierto = _abiertos.contains(id);
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borde)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: abierto,
            child: InkWell(
              key: ValueKey('grupo_$id'),
              onTap: () => _cambiar(
                () => abierto ? _abiertos.remove(id) : _abiertos.add(id),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        titulo,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '$llenos de ${ids.length} llenos',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      abierto ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: AppColors.tintaSuave,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (abierto)
            Padding(padding: const EdgeInsets.only(bottom: 14), child: hijo),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- Piezas

  Widget _bloque(BuildContext context, String? titulo, Widget hijo) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.borde)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (titulo != null) ...[
              Text(titulo, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
            ],
            hijo,
          ],
        ),
      );

  Widget _fila(List<String> ids, {Map<String, String> etiquetas = const {}}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final id in ids) ...[
              if (id != ids.first) const SizedBox(width: 12),
              Expanded(child: _campoConEtiqueta(id, etiquetas[id])),
            ],
          ],
        ),
      );

  Widget _campoConEtiqueta(String id, [String? etiqueta]) {
    final c = _config(id);
    final texto = '${etiqueta ?? c.etiqueta}${c.obligatorio ? ' *' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            texto,
            style: const TextStyle(fontSize: 13, color: AppColors.tintaSuave),
          ),
        ),
        const SizedBox(height: 3),
        _campo(id, texto),
      ],
    );
  }

  /// Casilla de escritura. Lo que vino de la orden se ve como texto simple;
  /// el candado aparece solo al pasar el mouse, al escribir o si está fijo.
  Widget _campo(String id, String nombre, {int lineas = 1}) {
    final fijo = _estaBloqueado(id);
    final deOrden = _deOrden.contains(id) && _texto(id).isNotEmpty;
    final foco = _focusNode(id);
    return Semantics(
      label: nombre,
      child: _ConHover(
        builder: (encima) => ListenableBuilder(
          listenable: foco,
          builder: (_, _) {
            final activo = encima || foco.hasFocus;
            final borde = OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppTheme.radio),
              borderSide: BorderSide(
                color: fijo
                    ? AppColors.petroleo
                    : deOrden && !activo
                    ? Colors.transparent
                    : AppColors.bordeCampo,
              ),
            );
            return _conAtajosDeCampo(
              idCampo: id,
              child: TextField(
                key: ValueKey('campo_$id'),
                controller: _controller(id),
                focusNode: foco,
                maxLines: lineas,
                style: lineas > 1
                    ? null
                    : AppTheme.cifras.copyWith(
                        fontSize: 15,
                        color: AppColors.tinta,
                      ),
                textInputAction: lineas > 1
                    ? TextInputAction.newline
                    : TextInputAction.next,
                onSubmitted: lineas > 1 ? null : (_) => _alPresionarEnter(id),
                onChanged: (_) => _cambiar(() => _deOrden.remove(id)),
                decoration: InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: lineas > 1 ? 10 : 8,
                  ),
                  fillColor: fijo ? AppColors.celeste : Colors.white,
                  enabledBorder: borde,
                  suffixIconConstraints: const BoxConstraints(
                    minHeight: 30,
                    minWidth: 0,
                  ),
                  suffixIcon:
                      _campoPermiteCandado(id) &&
                          (activo || fijo || _candadoALaVista.contains(id))
                      ? Tooltip(
                          message: fijo
                              ? 'Dato fijo: se mantiene en la siguiente boleta'
                              : 'Mantener en las siguientes boletas (Ctrl L)',
                          child: InkWell(
                            canRequestFocus: false,
                            onTap: () => _alternarBloqueo(id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                              ),
                              child: Icon(
                                fijo ? Icons.lock : Icons.lock_open_outlined,
                                size: 16,
                                color: fijo
                                    ? AppColors.petroleo
                                    : AppColors.tintaSuave,
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _opciones(String id, String etiqueta) {
    final c = _config(id);
    final ops = c.tipo == PlantillaCampoTipo.siNo ? ['SI', 'NO'] : c.opciones;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          Text(etiqueta),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final o in ops)
                OpcionBoton(
                  key: ValueKey('${id}_$o'),
                  texto: switch (o) {
                    'SI' => 'Sí',
                    'NO' => 'No',
                    _ => o,
                  },
                  nombre: '$etiqueta: $o',
                  elegida: _valores[id] == o,
                  onTap: () {
                    widget.campoActivo?.value = id;
                    _cambiar(
                      () => _valores[id] == o
                          ? _valores.remove(id)
                          : _valores[id] = o,
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _casilla(String id, String etiqueta) {
    final si = _valores[id] == true;
    return CasillaPrecinto(
      texto: etiqueta,
      marcada: si,
      onTap: () => _cambiar(() => _valores[id] = !si),
    );
  }

  Widget _pie() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 10, 20, 10),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Wrap(
          children: [
            TextButton(
              onPressed: _limpiarConDeshacer,
              child: const Text('Limpiar'),
            ),
            TextButton(
              onPressed: verResumen,
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Hoja del cliente'),
                  SizedBox(width: 8),
                  Tecla('Ctrl P'),
                ],
              ),
            ),
          ],
        ),
        FilledButton(
          onPressed: guardarEnLote,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _editandoId == null ? 'Guardar y siguiente' : 'Guardar cambios',
              ),
              const SizedBox(width: 10),
              const Tecla('Ctrl S', clara: true),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ConHover extends StatefulWidget {
  final Widget Function(bool encima) builder;
  const _ConHover({required this.builder});

  @override
  State<_ConHover> createState() => _ConHoverState();
}

class _ConHoverState extends State<_ConHover> {
  bool _encima = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _encima = true),
    onExit: (_) => setState(() => _encima = false),
    child: widget.builder(_encima),
  );
}
