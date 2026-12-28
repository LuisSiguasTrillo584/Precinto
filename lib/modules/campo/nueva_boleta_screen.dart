import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/firma.dart';
import '../../services/importador_excel.dart';
import '../../services/lote_service.dart';
import '../../services/preferencias_service.dart';
import '../../services/reglas_trabajo.dart';
import '../../services/resumen_cliente.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editor_baremos.dart';
import '../../widgets/editor_materiales.dart';
import '../../widgets/lienzo_firma.dart';
import '../../widgets/logo_precinto.dart';
import '../../widgets/otro_motivo.dart';
import '../../widgets/piezas.dart';
import '../../widgets/trabajos_fijos.dart';
import '../resumen/resumen_cliente_screen.dart';

/// La boleta que el técnico tiene a medias. Se guarda en cada paso: si la app
/// se cierra, sigue donde quedó.
class BorradorCampo {
  static File get _archivo => File(
    '${LoteService.carpetaDatos()!.path}${Platform.pathSeparator}'
    'borrador_campo.json',
  );

  static Map<String, dynamic>? leer() {
    try {
      if (!_archivo.existsSync()) return null;
      return jsonDecode(_archivo.readAsStringSync()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static void guardar(Map<String, dynamic> j) {
    try {
      _archivo.parent.createSync(recursive: true);
      _archivo.writeAsStringSync(jsonEncode(j));
    } catch (e) {
      debugPrint('No se pudo guardar el borrador: $e');
    }
  }

  static void borrar() {
    try {
      if (_archivo.existsSync()) _archivo.deleteSync();
    } catch (e) {
      debugPrint('No se pudo borrar el borrador: $e');
    }
  }
}

/// La boleta en el lugar, en cinco pasos y con botones para usar con guantes.
class NuevaBoletaScreen extends StatefulWidget {
  final OrdenTrabajo? orden;

  /// Lo que devolvió [BorradorCampo.leer], para continuar.
  final Map<String, dynamic>? borrador;

  /// Una boleta ya hecha, que todavía no se entregó, para corregirla.
  final BoletaDigitada? editar;

  const NuevaBoletaScreen({super.key, this.orden, this.borrador, this.editar});

  static Future<void> abrir(
    BuildContext c, {
    OrdenTrabajo? orden,
    Map<String, dynamic>? borrador,
    BoletaDigitada? editar,
  }) {
    ScaffoldMessenger.maybeOf(c)?.hideCurrentSnackBar();
    return Navigator.push(
      c,
      MaterialPageRoute<void>(
        builder: (_) =>
            NuevaBoletaScreen(orden: orden, borrador: borrador, editar: editar),
      ),
    );
  }

  @override
  State<NuevaBoletaScreen> createState() => NuevaBoletaScreenState();
}

class NuevaBoletaScreenState extends State<NuevaBoletaScreen> {
  static const titulos = [
    'Llegada',
    'Medidor encontrado',
    'Trabajo',
    'Materiales',
    'Conformidad',
  ];

  final _campos = <String, String>{};
  final _control = <String, TextEditingController>{};
  final _desplaza = ScrollController();
  TrabajoRealizado trabajo = TrabajoRealizado();
  int paso = 0;
  Firma? _firma;
  bool _sinFirma = false;
  List<String> _falta = const [];
  BoletaDigitada? _lista;

  /// Se cambió algo de la boleta que se está editando.
  bool _tocada = false;
  bool get _editando => widget.editar != null;

  /// El cliente firmó antes de este cambio y no ha vuelto a firmar.
  bool get _firmaVieja {
    final o = widget.editar;
    return o != null &&
        _tocada &&
        !_sinFirma &&
        _firma != null &&
        identical(_firma, o.firmaCliente);
  }

  bool get _conOrden => (_campos['medidor_orden'] ?? '').isNotEmpty;
  bool get _visita => trabajo.resultado == Resultado.noRealizado;
  bool get _otroMotivo =>
      trabajo.motivo.isNotEmpty &&
      (trabajo.motivo == motivoOtro ||
          !motivosNoRealizado.contains(trabajo.motivo));
  bool get _cambia => trabajo.actividadesMarcadas.contains('MED');

  /// Si no se pudo trabajar, se salta de la llegada a la conformidad.
  List<int> get _pasos => _visita ? const [0, 1, 4] : const [0, 1, 2, 3, 4];

  bool get _tri =>
      ((_campos['fase_instalado'] ?? '').isNotEmpty
              ? _campos['fase_instalado']!
              : _campos['fase_encontrado'] ?? '')
          .toUpperCase()
          .startsWith('TRI');

  ContextoTrabajo get _contexto => ContextoTrabajo(
    trifasico: _tri,
    tipoInterruptor: _campos['interruptor_tipo'] ?? '',
    amperajeInterruptor: _campos['interruptor_amperaje'] ?? '',
    tipoTrabajo: trabajo.tipoTrabajo,
  );

  String v(String id) => (_campos[id] ?? '').trim();

  @override
  void initState() {
    super.initState();
    final e = widget.editar;
    if (e != null) {
      _campos.addAll(e.campos);
      trabajo = e.trabajo.copia();
      _firma = e.firmaCliente;
      _sinFirma = _firma == null && !_visita;
      // Se separa lo que escribió la persona de lo que escribe la app
      final auto = observacionAutomatica(
        t: e.trabajo,
        campos: e.campos,
        c: e.contexto,
      );
      final obs = e.observacion;
      _campos['observaciones'] = obs.startsWith(auto)
          ? obs.substring(auto.length).trim()
          : obs;
      return;
    }
    final b = widget.borrador;
    if (b != null) {
      final x = BoletaDigitada.fromJson(b['boleta'] as Map<String, dynamic>);
      _campos.addAll(x.campos);
      trabajo = x.trabajo;
      _firma = x.firmaCliente;
      paso = (b['paso'] as int? ?? 0).clamp(0, 4);
      return;
    }
    final o = widget.orden;
    final p = PreferenciasService.instancia;
    final n = DateTime.now();
    String dd(int x) => '$x'.padLeft(2, '0');
    _campos.addAll({
      'boleta': LoteService.instancia.siguienteNumero(),
      'fecha': '${dd(n.day)}/${dd(n.month)}/${n.year}',
      'hora': '${dd(n.hour)}:${dd(n.minute)}',
      'distrito': p.distritoFijo,
      'tecnico_dni': p.tecnicoDni,
      'tecnico_nombre': p.tecnicoNombre,
      'razon_social':
          DatosOficina.instancia.persona(p.tecnicoDni)?.razonSocial ?? '',
      if (o != null) ...{
        'suministro': o.suministro,
        'orden': o.orden,
        'cliente': o.cliente,
        'direccion': o.direccion,
        'distrito': o.distrito,
        'medidor_orden': o.medidor,
        'marca_encontrado': o.marca,
        'tipo_modelo_encontrado': o.modelo,
        'fase_encontrado': o.fase,
        'tdc': o.tdc,
        'sed': o.sed,
      },
    });
  }

  @override
  void dispose() {
    for (final c in _control.values) {
      c.dispose();
    }
    _desplaza.dispose();
    super.dispose();
  }

  List<String> get avisos => [
    ...revisarCoherencia(
      trabajo,
      _contexto,
      seInstaloMedidor: v('medidor_instalado').isNotEmpty,
    ),
    ...revisarMedidor(_campos, trabajo),
    if (v('orden').isEmpty) 'No tiene número de orden.',
    if (_sinFirma && !_visita) 'El cliente no firmó.',
  ];

  BoletaDigitada _armar() {
    final campos = {
      for (final e in _campos.entries) e.key: e.value.trim(),
      if (!_cambia) ...{
        'medidor_instalado': '',
        'marca_instalado': '',
        'estado_instalado': '',
        'fase_instalado': '',
      },
    };
    if (_cambia && campos['estado_instalado'] == null) {
      campos['estado_instalado'] = '0';
    }
    // En una visita no hubo trabajo: no se arrastra lo marcado antes
    final hecho = _visita
        ? TrabajoRealizado(
            tipoTrabajo: trabajo.tipoTrabajo,
            resultado: trabajo.resultado,
            motivo: trabajo.motivo,
            hallazgos: {...trabajo.hallazgos},
          )
        : trabajo.copia();
    final extra = (campos['observaciones'] ?? '').trim();
    final auto = observacionAutomatica(t: hecho, campos: campos, c: _contexto);
    final obs = extra.isEmpty ? auto : '$auto $extra'.trim();
    campos['observaciones'] = obs;
    final o = widget.editar;
    return BoletaDigitada(
      id: o?.id ?? 'campo-${DateTime.now().microsecondsSinceEpoch}',
      guardada: DateTime.now(),
      documento: '',
      campos: campos,
      trabajo: hecho,
      trifasico: _tri,
      observacion: obs,
      avisos: trabajo.resultado == null ? const [] : avisos,
      origen: Origen.campo,
      entrega: Entrega.enCampo,
      firmaCliente: _sinFirma ? null : _firma,
      firmaTecnico:
          o?.firmaTecnico ?? PreferenciasService.instancia.firmaTecnico,
      nota: o?.nota ?? '',
      // Lo que el cliente firmó ya no es lo que dice la boleta
      corregida:
          _firmaVieja ||
          (o != null && o.corregida && identical(_firma, o.firmaCliente)),
    );
  }

  void _borrador() {
    // Editar no toca la boleta que esté a medias
    if (_editando) return;
    // En el borrador, la observación se queda como la escribió la persona
    final j = _armar().toJson();
    j['campos'] = {..._campos};
    BorradorCampo.guardar({'paso': paso, 'boleta': j});
  }

  void cambiar(VoidCallback f) => setState(() {
    f();
    _tocada = true;
    trabajo.ajustarTipo(_contexto);
    _falta = const [];
  });

  void poner(String id, String valor) {
    cambiar(() => _campos[id] = valor);
    final c = _control[id];
    if (c != null && c.text != valor) c.text = valor;
  }

  List<String> _loQueFalta([int? cual]) => switch (cual ?? paso) {
    0 => [
      if (v('suministro').isEmpty) 'el suministro',
      if (v('cliente').isEmpty) 'el cliente',
      if (v('direccion').isEmpty) 'la dirección',
      if (trabajo.resultado == null) 'si se puede hacer el trabajo',
      if (trabajo.faltaMotivo) 'el motivo',
    ],
    1 =>
      _visita
          ? const []
          : [
              if (v('medidor_encontrado').isEmpty) 'el número del medidor',
              if (v('estado_encontrado').isEmpty) 'la lectura',
              if (v('fase_encontrado').isEmpty) 'la fase',
            ],
    2 => [
      if (!trabajo.tieneTrabajo) 'marcar lo que hiciste',
      if (_cambia && v('medidor_instalado').isEmpty)
        'el número del medidor nuevo',
    ],
    4 => [
      if (!_visita && v('usuario_nombre').isEmpty) 'quién atendió',
      if (!_visita && !_sinFirma && _firma == null) 'la firma del cliente',
    ],
    _ => const [],
  };

  void siguiente() {
    final falta = _loQueFalta();
    if (falta.isNotEmpty) {
      setState(() => _falta = falta);
      return;
    }
    if (paso == 4) {
      _terminar();
      return;
    }
    setState(() {
      _falta = const [];
      paso = _pasos[_pasos.indexOf(paso) + 1];
    });
    _borrador();
    if (_desplaza.hasClients) _desplaza.jumpTo(0);
  }

  /// Guarda lo editado desde cualquier paso. Si falta algo, va a ese paso.
  void _guardarCambios() {
    for (final p in _pasos) {
      final falta = _loQueFalta(p);
      if (falta.isEmpty) continue;
      setState(() {
        paso = p;
        _falta = falta;
      });
      if (_desplaza.hasClients) _desplaza.jumpTo(0);
      return;
    }
    final antes = widget.editar!;
    if (_tocada) {
      final b = _armar();
      unawaited(LoteService.instancia.agregar(b));
      avisar(
        context,
        'Boleta ${b.campos['boleta']} actualizada'
        '${b.corregida ? '. Su hoja saldrá sin la firma del cliente' : ''}',
        deshacer: () => LoteService.instancia.agregar(antes),
      );
    }
    _tocada = false;
    Navigator.pop(context);
  }

  void _terminar() {
    if (_editando) {
      _guardarCambios();
      return;
    }
    final b = _armar();
    unawaited(LoteService.instancia.agregar(b));
    BorradorCampo.borrar();
    setState(() => _lista = b);
  }

  void _atras() {
    if (paso == 0) {
      _salir();
      return;
    }
    setState(() {
      _falta = const [];
      paso = _pasos[_pasos.indexOf(paso) - 1];
    });
    if (_desplaza.hasClients) _desplaza.jumpTo(0);
  }

  void _salir() {
    if (_editando) {
      Navigator.maybePop(context);
      return;
    }
    if (_lista == null) _borrador();
    Navigator.pop(context);
  }

  Future<void> _salirSinGuardar() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Salir sin guardar?'),
        content: const Text('La boleta se queda como estaba.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Salir sin guardar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Seguir editando'),
          ),
        ],
      ),
    );
    if (salir != true || !mounted) return;
    setState(() => _tocada = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    return PopScope(
      canPop: !_editando || !_tocada,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) {
          _salirSinGuardar();
        } else if (_lista == null) {
          _borrador();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: lista != null
              ? _terminada(context, lista)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _cabecera(context),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _desplaza,
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: DefaultTextStyle.merge(
                              style: const TextStyle(fontSize: 16),
                              child: switch (paso) {
                                0 => _llegada(context),
                                1 => _encontrado(context),
                                2 => _trabajo(context),
                                3 => _materiales(context),
                                _ => _conformidad(context),
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        // Así los avisos salen encima del botón y no lo tapan
        bottomNavigationBar: lista != null
            ? null
            : SafeArea(child: _pie(context)),
      ),
    );
  }

  Widget _cabecera(BuildContext context) {
    final donde = ResumenCliente.sinGritar(v('direccion'));
    final i = _pasos.indexOf(paso);
    return Container(
      color: AppColors.crema,
      padding: const EdgeInsets.fromLTRB(8, 10, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: _editando ? 'Salir' : 'Dejar para después',
                iconSize: 28,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: _salir,
                icon: const Icon(Icons.close),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      donde.isEmpty ? 'Boleta nueva' : donde,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      [
                        if (_editando) 'Editando la boleta ${v('boleta')}',
                        ResumenCliente.sinGritar(v('cliente')),
                        if (v('suministro').isNotEmpty)
                          'Suministro ${v('suministro')}',
                      ].where((x) => x.isNotEmpty).join(' · '),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 0, 0),
            child: Row(
              children: [
                Text(
                  'Paso ${i + 1} de ${_pasos.length}: ${titulos[paso]}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (i + 1) / _pasos.length,
                      minHeight: 6,
                      color: AppColors.petroleo,
                      backgroundColor: AppColors.cremaBorde,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pie(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: AppColors.borde)),
    ),
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
    child: Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_falta.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Etiqueta('Falta ${_falta.join(', ')}.', aviso: true),
              ),
            // Para un cambio chico no hay que recorrer todos los pasos
            if (_editando && paso < 4)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const ValueKey('guardar_ya'),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _guardarCambios,
                  child: const Text('Guardar cambios'),
                ),
              ),
            Row(
              children: [
                if (paso > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 56),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: _atras,
                      child: const Text(
                        'Atrás',
                        style: TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    key: const ValueKey('siguiente'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 56),
                    ),
                    onPressed: siguiente,
                    child: Text(
                      paso < 4
                          ? 'Siguiente'
                          : _editando
                          ? 'Guardar cambios'
                          : 'Terminar boleta',
                      style: const TextStyle(fontSize: 17),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  // --------------------------------------------------------------- Pasos

  Widget _titulo(String t, [String? ayuda]) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t,
          style: Theme.of(
            context,
          ).textTheme.titleMedium!.copyWith(fontSize: 19),
        ),
        if (ayuda != null)
          Text(ayuda, style: const TextStyle(color: AppColors.tintaSuave)),
      ],
    ),
  );

  Widget _campo(
    String id,
    String etiqueta, {
    bool numero = false,
    int lineas = 1,
    String? ayuda,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      key: ValueKey('campo_$id'),
      controller: _control.putIfAbsent(
        id,
        () => TextEditingController(text: _campos[id] ?? ''),
      ),
      maxLines: lineas,
      keyboardType: numero
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      textInputAction: lineas > 1
          ? TextInputAction.newline
          : TextInputAction.next,
      style: const TextStyle(fontSize: 18),
      decoration: InputDecoration(
        labelText: etiqueta,
        helperText: ayuda,
        helperMaxLines: 2,
        suffixIcon: id != 'distrito'
            ? null
            : ListenableBuilder(
                listenable: PreferenciasService.instancia,
                builder: (_, _) {
                  final p = PreferenciasService.instancia;
                  final fijo = p.distritoFijo.isNotEmpty;
                  return IconButton(
                    key: const ValueKey('candado_distrito'),
                    tooltip: fijo
                        ? 'Distrito fijo: tócalo para soltarlo'
                        : 'Mantener en las siguientes boletas',
                    color: fijo ? AppColors.petroleo : AppColors.tintaSuave,
                    onPressed: () =>
                        p.cambiar(distritoFijo: fijo ? '' : v('distrito')),
                    icon: Icon(fijo ? Icons.lock : Icons.lock_open_outlined),
                  );
                },
              ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 17,
        ),
      ),
      onChanged: (x) => cambiar(() => _campos[id] = x),
    ),
  );

  Widget _grande(
    String texto, {
    required bool elegida,
    required VoidCallback onTap,
    String? detalle,
    bool casilla = false,
    Key? key,
  }) => Semantics(
    key: key,
    button: !casilla,
    checked: casilla ? elegida : null,
    selected: casilla ? null : elegida,
    child: Material(
      color: elegida ? AppColors.celeste : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: elegida ? AppColors.petroleo : AppColors.bordeCampo,
          width: elegida ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                if (casilla) ...[
                  CuadroMarca(elegida),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        texto,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: elegida
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      if (detalle != null)
                        Text(
                          detalle,
                          style: const TextStyle(color: AppColors.tintaSuave),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// Una o dos columnas según el ancho y el tamaño de letra.
  Widget _rejilla(List<Widget> hijos) => LayoutBuilder(
    builder: (context, c) {
      final dos = c.maxWidth > 520 * MediaQuery.textScalerOf(context).scale(1);
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final h in hijos)
            SizedBox(width: dos ? (c.maxWidth - 12) / 2 : c.maxWidth, child: h),
        ],
      );
    },
  );

  Widget _fase(String id) => _rejilla([
    for (final (f, t) in const [
      ('MONOFASICO', 'Monofásico'),
      ('TRIFASICO', 'Trifásico'),
    ])
      _grande(
        t,
        elegida: v(id).toUpperCase().startsWith(f.substring(0, 3)),
        onTap: () {
          final antes = _contexto;
          cambiar(() {
            _campos[id] = f;
            _reajustar(antes);
          });
        },
      ),
  ]);

  void _reajustar(ContextoTrabajo antes) => trabajo.reajustar(antes, _contexto);

  Widget _llegada(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!_conOrden || _editando) ...[
        _titulo('¿A quién atiendes?'),
        _campo('suministro', 'Suministro', numero: true),
        _campo('cliente', 'Cliente'),
        _campo('direccion', 'Dirección'),
        _campo('distrito', 'Distrito'),
        _campo('orden', 'N.º de orden (si lo tienes)'),
        const SizedBox(height: 8),
      ],
      _titulo(
        '¿Se puede hacer el trabajo?',
        'Llegada registrada a las ${v('hora')}.',
      ),
      _rejilla([
        _grande(
          'Sí, empezar',
          key: const ValueKey('se_puede'),
          detalle: 'Trabajo efectivo',
          elegida: trabajo.resultado == Resultado.realizado,
          onTap: () => cambiar(() {
            trabajo.resultado = Resultado.realizado;
            trabajo.motivo = '';
            trabajo.aplicarFijos(
              PreferenciasService.instancia.trabajosFijos,
              _contexto,
            );
          }),
        ),
        _grande(
          'No se puede',
          key: const ValueKey('no_se_puede'),
          detalle: 'No efectivo: no se hizo ningún trabajo',
          elegida: _visita,
          onTap: () => cambiar(() => trabajo.resultado = Resultado.noRealizado),
        ),
      ]),
      if (_visita) ...[
        const SizedBox(height: 24),
        _titulo('¿Qué pasó?'),
        _rejilla([
          for (final m in motivosNoRealizado)
            _grande(
              m,
              elegida: m == motivoOtro ? _otroMotivo : trabajo.motivo == m,
              onTap: () => cambiar(() => trabajo.motivo = m),
            ),
        ]),
        if (_otroMotivo)
          OtroMotivo(trabajo: trabajo, onCambio: () => cambiar(() {})),
        const SizedBox(height: 24),
        _titulo('La visita era por'),
        _rejilla([
          for (final (id, t) in const [
            (tipoOrm, mantenimientoOrm),
            (tipoDeficiencias, deficiencias),
          ])
            _grande(
              t,
              elegida: trabajo.tipoTrabajo == id,
              onTap: () => cambiar(() => trabajo.tipoTrabajo = id),
            ),
        ]),
      ],
    ],
  );

  Widget _encontrado(BuildContext context) {
    final orden = v('medidor_orden');
    final coincide = orden.isNotEmpty && v('medidor_encontrado') == orden;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo(
          'Lee la placa del medidor',
          _visita ? 'Si no llegas a verlo, sigue sin llenar.' : null,
        ),
        if (orden.isNotEmpty) ...[
          _grande(
            'Es el de la orden: $orden',
            key: const ValueKey('coincide'),
            detalle: ResumenCliente.sinGritar(
              'Marca ${v('marca_encontrado')}, modelo '
              '${v('tipo_modelo_encontrado')}',
            ),
            casilla: true,
            elegida: coincide,
            onTap: () => poner('medidor_encontrado', coincide ? '' : orden),
          ),
          const SizedBox(height: 16),
        ],
        if (!coincide)
          _campo(
            'medidor_encontrado',
            orden.isEmpty ? 'Número del medidor' : 'Si es otro, su número',
            numero: true,
          ),
        _campo(
          'estado_encontrado',
          'Lectura (kWh)',
          numero: true,
          ayuda: 'El número que marca la pantalla.',
        ),
        if (orden.isEmpty) _campo('marca_encontrado', 'Marca'),
        const SizedBox(height: 8),
        _titulo('Fase'),
        _fase('fase_encontrado'),
        const SizedBox(height: 28),
        _titulo('¿Hay algo que reportar?', 'Si todo está bien, sigue.'),
        _rejilla([
          for (final h in hallazgosComunes)
            _grande(
              h,
              key: ValueKey('hallazgo_$h'),
              casilla: true,
              elegida: trabajo.hallazgos.contains(h),
              onTap: () => cambiar(() => trabajo.alternarHallazgo(h)),
            ),
        ]),
        const SizedBox(height: 14),
        OtroHallazgo(trabajo: trabajo, onCambio: () => cambiar(() {})),
        for (final a in revisarMedidor(_campos, trabajo))
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Etiqueta(a, aviso: true),
          ),
      ],
    );
  }

  Widget _trabajo(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _titulo('¿Qué hiciste?', 'Los materiales de siempre se agregan solos.'),
      _rejilla([
        for (final a in actividades)
          _grande(
            a.etiqueta,
            key: ValueKey('act_${a.id}'),
            casilla: true,
            elegida: trabajo.actividadesMarcadas.contains(a.id),
            onTap: () =>
                cambiar(() => trabajo.alternarActividad(a.id, _contexto)),
          ),
        for (final a in trabajosAdicionales)
          _grande(
            a,
            key: ValueKey('adi_$a'),
            casilla: true,
            elegida: trabajo.adicionales.contains(a),
            onTap: () => cambiar(() => trabajo.alternarAdicional(a)),
          ),
      ]),
      const SizedBox(height: 10),
      TrabajosFijos(trabajo: trabajo, grande: true),
      if (_cambia) ...[
        const SizedBox(height: 28),
        _titulo('Medidor nuevo'),
        _campo('medidor_instalado', 'Número del medidor nuevo', numero: true),
        _campo('marca_instalado', 'Marca'),
        _campo(
          'estado_instalado',
          'Lectura inicial (kWh)',
          numero: true,
          ayuda: 'Si no la escribes, se anota 0.',
        ),
      ],
      if (trabajo.actividadesMarcadas.contains('TER')) ...[
        const SizedBox(height: 28),
        _titulo('Interruptor'),
        _rejilla([
          for (final a in _tri ? const ['32', '63'] : const ['25', '32', '50'])
            _grande(
              '$a A',
              elegida: v('interruptor_amperaje') == a,
              onTap: () {
                final antes = _contexto;
                cambiar(() {
                  _campos['interruptor_amperaje'] = a;
                  _campos['interruptor_tipo'] = _tri ? 'TRIP' : 'BIP';
                  _reajustar(antes);
                });
              },
            ),
        ]),
      ],
      const SizedBox(height: 24),
      EditorBaremos(
        trabajo: trabajo,
        grande: true,
        onCambio: () => cambiar(() {}),
      ),
      if (trabajo.tieneTrabajo)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Etiqueta(trabajo.clasificacion),
              Text(
                _cambia
                    ? '  Porque se cambió el medidor'
                    : '  Porque no se cambió el medidor',
              ),
            ],
          ),
        ),
    ],
  );

  Widget _materiales(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _titulo(
        'Revisa lo que usaste',
        'Cambia las cantidades, quita lo que no usaste o agrega otro.',
      ),
      EditorMateriales(
        trabajo: trabajo,
        grande: true,
        onCambio: () => cambiar(() {}),
      ),
      for (final a in avisos)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Etiqueta(a, aviso: true),
        ),
    ],
  );

  Widget _conformidad(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!_visita) ...[
        _titulo('¿Cómo quedó la caja?'),
        _rejilla([
          for (final (id, t) in const [
            ('caja_conforme', 'Caja en buen estado'),
            ('tapa_conforme', 'Tapa en buen estado'),
            ('cerradura_conforme', 'Cerradura funcionando'),
            ('caja_cerrada', 'Caja cerrada'),
          ])
            _grande(
              t,
              key: ValueKey('chk_$id'),
              casilla: true,
              elegida: v(id) == 'SI',
              onTap: () => poner(id, v(id) == 'SI' ? 'NO' : 'SI'),
            ),
        ]),
        const SizedBox(height: 28),
      ],
      _titulo(_visita ? '¿Alguien te atendió?' : '¿Quién te atendió?'),
      if (v('cliente').isNotEmpty) ...[
        _grande(
          'Atendió ${ResumenCliente.sinGritar(v('cliente'))}',
          key: const ValueKey('atendio_titular'),
          casilla: true,
          elegida: v('usuario_nombre') == v('cliente'),
          onTap: () {
            final ya = v('usuario_nombre') == v('cliente');
            poner('usuario_nombre', ya ? '' : v('cliente'));
            poner('parentesco', ya ? '' : 'Titular');
          },
        ),
        const SizedBox(height: 14),
      ],
      if (v('usuario_nombre') != v('cliente') || v('cliente').isEmpty) ...[
        _campo('usuario_nombre', 'Nombre de quien atendió'),
        _campo('parentesco', 'Parentesco o cargo'),
      ],
      _campo('usuario_dni', 'DNI (solo si es necesario)', numero: true),
      _campo('observaciones', '¿Algo más que anotar?', lineas: 2),
      if (!_visita) ...[
        const SizedBox(height: 10),
        _titulo(
          'Firma del cliente',
          'Muéstrale lo que hiciste antes de que firme.',
        ),
        if (!_sinFirma)
          LienzoFirma(
            nombre: 'Firma del cliente',
            firma: _firma,
            onCambio: (f) => cambiar(() => _firma = f),
          ),
        if (_firmaVieja)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Etiqueta(
              'Cambiaste datos después de la firma. Si puedes, bórrala y pide '
              'que firme otra vez; si no, la hoja saldrá sin firma.',
              aviso: true,
            ),
          ),
        _grande(
          'No puede o prefiere no firmar',
          casilla: true,
          elegida: _sinFirma,
          onTap: () => cambiar(() => _sinFirma = !_sinFirma),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: () => ResumenClienteScreen.abrir(context, [_armar()]),
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Mostrar el resumen al cliente'),
          ),
        ),
      ],
    ],
  );

  Widget _terminada(BuildContext context, BoletaDigitada b) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: LogoPrecinto(alto: 84)),
            const SizedBox(height: 20),
            Text(
              'Boleta ${b.campos['boleta']} guardada',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleLarge!.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 6),
            Text(
              'Quedó en «Mi trabajo», pendiente de entregar a la oficina.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            for (final a in b.avisos)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Etiqueta('La oficina lo revisará: $a', aviso: true),
              ),
            const SizedBox(height: 28),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: () => ResumenClienteScreen.abrir(context, [b]),
              icon: const Icon(Icons.print_outlined),
              label: const Text('Imprimir la hoja del cliente'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: () => Navigator.pop(context),
              child: const Text('Volver a mis órdenes'),
            ),
          ],
        ),
      ),
    ),
  );
}
