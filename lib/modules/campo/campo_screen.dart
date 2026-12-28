import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../models/firma.dart';
import '../../services/catalogo_service.dart';
import '../../services/importador_excel.dart';
import '../../services/lote_service.dart';
import '../../services/preferencias_service.dart';
import '../../services/reglas_trabajo.dart';
import '../../services/resumen_cliente.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editor_materiales.dart';
import '../../widgets/lienzo_firma.dart';
import '../../widgets/logo_precinto.dart';
import '../../widgets/piezas.dart';
import '../resumen/resumen_cliente_screen.dart';
import 'nueva_boleta_screen.dart';

Widget _hoja(List<Widget> hijos) => ListView(
  padding: const EdgeInsets.fromLTRB(20, 22, 20, 96),
  children: [
    Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: hijos,
        ),
      ),
    ),
  ],
);

/// Lo que el técnico tiene que atender hoy.
class OrdenesScreen extends StatefulWidget {
  final VoidCallback onCargar;
  const OrdenesScreen({super.key, required this.onCargar});

  @override
  State<OrdenesScreen> createState() => _OrdenesScreenState();
}

class _OrdenesScreenState extends State<OrdenesScreen> {
  String _busca = '';

  Future<void> _empezar({
    OrdenTrabajo? orden,
    Map<String, dynamic>? borrador,
  }) async {
    if (PreferenciasService.instancia.tecnicoNombre.isEmpty) {
      if (!await QuienEres.abrir(context) || !mounted) return;
    }
    if (borrador == null && BorradorCampo.leer() != null) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Tienes una boleta sin terminar'),
          content: const Text(
            'Si empiezas otra, la que dejaste a medias se pierde.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Empezar otra'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Volver'),
            ),
          ],
        ),
      );
      if (seguir != true || !mounted) return;
      BorradorCampo.borrar();
    }
    await NuevaBoletaScreen.abrir(context, orden: orden, borrador: borrador);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      DatosOficina.instancia,
      LoteService.instancia,
      PreferenciasService.instancia,
    ]),
    builder: (context, _) {
      final estilo = Theme.of(context).textTheme;
      final datos = DatosOficina.instancia;
      final hechas = {
        for (final b in LoteService.instancia.deCampo)
          '${b.campos['suministro']}|${b.campos['orden']}': b,
      };
      BoletaDigitada? hecha(OrdenTrabajo o) =>
          hechas['${o.suministro}|${o.orden}'];
      final todas = datos.ordenes.values;
      final listas = todas.where((o) => hecha(o) != null).length;
      final q = _busca.trim().toLowerCase();
      final vista =
          todas
              .where(
                (o) =>
                    '${o.suministro} ${o.cliente} ${o.direccion} ${o.distrito}'
                        .toLowerCase()
                        .contains(q),
              )
              .toList()
            ..sort((a, b) {
              final x = hecha(a) == null ? 0 : 1;
              final y = hecha(b) == null ? 0 : 1;
              return x != y
                  ? x - y
                  : '${a.distrito}${a.direccion}'.compareTo(
                      '${b.distrito}${b.direccion}',
                    );
            });
      final borrador = BorradorCampo.leer();
      return _hoja([
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mis órdenes', style: estilo.titleLarge),
                Text(
                  todas.isEmpty
                      ? 'Aún no hay órdenes cargadas'
                      : '$listas de ${todas.length} atendidas',
                ),
              ],
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _empezar,
              icon: const Icon(Icons.add),
              label: const Text('Boleta sin orden'),
            ),
          ],
        ),
        if (borrador != null)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: AppColors.crema,
              border: Border.all(color: AppColors.cremaBorde),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  'Dejaste a medias la boleta de '
                  '${ResumenCliente.sinGritar('${((borrador['boleta'] as Map)['campos'] as Map)['direccion'] ?? 'un cliente'}')}',
                  style: const TextStyle(fontSize: 16),
                ),
                FilledButton(
                  onPressed: () => _empezar(borrador: borrador),
                  child: const Text('Continuar'),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        if (todas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                const LogoPrecinto(alto: 56, color: AppColors.celesteBorde),
                const SizedBox(height: 14),
                Text('Carga las órdenes del día', style: estilo.titleMedium),
                const SizedBox(height: 4),
                const Text(
                  'La oficina te las da en un Excel. También puedes hacer una '
                  'boleta sin orden.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: datos.cargando ? null : widget.onCargar,
                  child: Text(datos.cargando ? 'Leyendo…' : 'Cargar Excel'),
                ),
              ],
            ),
          )
        else ...[
          TextField(
            key: const ValueKey('buscar_orden'),
            onChanged: (x) => setState(() => _busca = x),
            decoration: const InputDecoration(
              hintText: 'Dirección, cliente o suministro',
              prefixIcon: Icon(Icons.search, size: 20),
              contentPadding: EdgeInsets.symmetric(vertical: 16),
            ),
          ),
          const SizedBox(height: 8),
          if (vista.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Text(
                'Ninguna orden coincide. Puedes hacer una boleta sin orden.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final o in vista.take(60)) _orden(context, o, hecha(o)),
          if (vista.length > 60)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Hay ${vista.length - 60} órdenes más. Usa el buscador para '
                'encontrarlas.',
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ]);
    },
  );

  Widget _orden(BuildContext context, OrdenTrabajo o, BoletaDigitada? b) {
    final lista = b != null;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borde)),
      ),
      child: InkWell(
        key: ValueKey('orden_${o.suministro}'),
        onTap: lista
            ? () => ResumenClienteScreen.abrir(context, [b])
            : () => _empezar(orden: o),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ResumenCliente.sinGritar(o.direccion),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: lista ? AppColors.tintaSuave : AppColors.tinta,
                      ),
                    ),
                    Text(
                      '${ResumenCliente.sinGritar(o.distrito)} · '
                      '${ResumenCliente.sinGritar(o.cliente)}',
                    ),
                    Text(
                      'Medidor ${o.medidor} · '
                      '${o.fase.startsWith('TRI') ? 'trifásico' : 'monofásico'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (lista && b.trabajo.resultado == Resultado.noRealizado)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Etiqueta(noEfectivo),
                    TextButton(
                      onPressed: () => _empezar(orden: o),
                      child: const Text('Volver a ir'),
                    ),
                  ],
                )
              else if (lista)
                const Etiqueta('Hecha')
              else
                const Icon(
                  Icons.chevron_right,
                  size: 28,
                  color: AppColors.petroleo,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lo que el técnico ya hizo. Puede editarlo o eliminarlo mientras no lo
/// entregue; después, avisa a la oficina.
class MiTrabajoScreen extends StatefulWidget {
  const MiTrabajoScreen({super.key});

  @override
  State<MiTrabajoScreen> createState() => _MiTrabajoScreenState();
}

class _MiTrabajoScreenState extends State<MiTrabajoScreen> {
  final lote = LoteService.instancia;
  String? _abierta;

  void _entregar() {
    final ids = lote.sinEntregar.map((b) => b.id).toSet();
    unawaited(
      lote.cambiarTodas(
        (b) => ids.contains(b.id)
            ? b.con(entrega: Entrega.entregada).conPreciosDeHoy()
            : b,
      ),
    );
    avisar(
      context,
      ids.length == 1
          ? '1 boleta entregada a la oficina'
          : '${ids.length} boletas entregadas a la oficina',
      deshacer: () => lote.cambiarTodas(
        (b) => ids.contains(b.id) && b.entrega == Entrega.entregada
            ? b.con(entrega: Entrega.enCampo)
            : b,
      ),
    );
  }

  Future<void> _archivo() async {
    final n = DateTime.now();
    final destino = await getSaveLocation(
      suggestedName:
          'Campo_${n.year}-${'${n.month}'.padLeft(2, '0')}-'
          '${'${n.day}'.padLeft(2, '0')}.precinto',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Precinto', extensions: ['precinto']),
      ],
    );
    if (destino == null || !mounted) return;
    try {
      var ruta = destino.path;
      if (!ruta.toLowerCase().endsWith('.precinto')) ruta = '$ruta.precinto';
      await File(ruta).writeAsString(
        empaquetar(
          lote.deCampo.where((b) => b.entrega != Entrega.cerrada).toList(),
        ),
      );
      if (mounted) {
        avisar(
          context,
          'Archivo guardado en $ruta. Lleva datos de clientes: compártelo '
          'solo con la oficina.',
        );
      }
    } catch (e) {
      if (mounted) avisar(context, 'No se pudo guardar el archivo: $e');
    }
  }

  /// Eliminar pide dos confirmaciones, y además se puede deshacer.
  Future<void> _eliminar(BoletaDigitada b) async {
    final numero = b.campos['boleta'] ?? '';
    final donde = ResumenCliente.sinGritar(b.campos['direccion'] ?? '');
    Future<bool> confirmar(String titulo, String texto, String si) async =>
        await showDialog<bool>(
          context: context,
          builder: (x) => AlertDialog(
            title: Text(titulo),
            content: SizedBox(width: 420, child: Text(texto)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(x, true),
                child: Text(si),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(x, false),
                child: const Text('No, conservarla'),
              ),
            ],
          ),
        ) ??
        false;
    if (!await confirmar(
          '¿Eliminar la boleta $numero?',
          'Es la de $donde. Su orden volverá a salir como pendiente.',
          'Eliminar',
        ) ||
        !mounted) {
      return;
    }
    if (!await confirmar(
          '¿Seguro que quieres eliminarla?',
          b.firmaCliente != null
              ? 'Se perderán los datos, los materiales y la firma del cliente. '
                    'La oficina no la recibirá.'
              : 'Se perderán los datos de esta boleta. La oficina no la '
                    'recibirá.',
          'Sí, eliminar la $numero',
        ) ||
        !mounted) {
      return;
    }
    final i = lote.boletas.indexWhere((x) => x.id == b.id);
    // Su número no se repite: el cliente puede tener la hoja en la mano
    PreferenciasService.instancia.recordarNumero(numero);
    unawaited(lote.quitar(b.id));
    avisar(
      context,
      'Boleta $numero eliminada',
      deshacer: () => lote.insertar(i, b),
    );
  }

  Future<void> _avisarOficina(BoletaDigitada b) async {
    final c = TextEditingController(text: b.nota);
    final texto = await showDialog<String>(
      context: context,
      builder: (x) => AlertDialog(
        title: const Text('Avisar a la oficina'),
        content: SizedBox(
          width: 420,
          child: TextField(
            key: const ValueKey('nota_oficina'),
            controller: c,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Por ejemplo: la lectura era 23 701, no 23 710',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(x),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(x, c.text.trim()),
            child: const Text('Guardar aviso'),
          ),
        ],
      ),
    );
    if (texto == null) return;
    await lote.agregar(b.con(nota: texto));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lote,
    builder: (context, _) {
      final estilo = Theme.of(context).textTheme;
      final mias = lote.deCampo.reversed.toList();
      final faltan = lote.sinEntregar.length;
      final visitas = mias
          .where((b) => b.trabajo.resultado == Resultado.noRealizado)
          .length;
      return _hoja([
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mi trabajo', style: estilo.titleLarge),
                Text(
                  mias.isEmpty
                      ? 'Aquí verás las boletas que termines'
                      : '${mias.length - visitas} efectivas y $visitas no '
                            '${visitas == 1 ? 'efectiva' : 'efectivas'}',
                ),
              ],
            ),
            if (mias.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _archivo,
                    child: const Text('Guardar en un archivo'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: faltan == 0 ? null : _entregar,
                    child: Text(
                      faltan == 0
                          ? 'Todo entregado'
                          : 'Entregar $faltan a la oficina',
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 14),
        for (final b in mias) _boleta(context, b),
      ]);
    },
  );

  Widget _boleta(BuildContext context, BoletaDigitada b) {
    final c = b.campos;
    final abierta = _abierta == b.id;
    final visita = b.trabajo.resultado == Resultado.noRealizado;
    final hecho = visita
        ? b.trabajo.motivo
        : [
            for (final a in actividades)
              if (b.trabajo.actividadesMarcadas.contains(a.id)) a.etiqueta,
            ...b.trabajo.adicionales,
            for (final x in b.trabajo.baremosExtra.toList()..sort())
              nombreBaremo(x),
          ].join(', ');
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borde)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('mia_${c['boleta']}'),
            onTap: () => setState(() => _abierta = abierta ? null : b.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ResumenCliente.sinGritar(c['direccion'] ?? ''),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(hecho),
                        Text(
                          'Boleta ${c['boleta']} · ${c['fecha'] ?? ''}, '
                          '${c['hora'] ?? ''}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Etiqueta(
                    b.entrega == Entrega.enCampo ? 'Por entregar' : 'Entregada',
                    aviso: b.entrega == Entrega.enCampo,
                  ),
                  Icon(abierta ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          if (abierta)
            Container(
              color: AppColors.fondo,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () =>
                            ResumenClienteScreen.abrir(context, [b]),
                        child: const Text('Hoja del cliente'),
                      ),
                      if (b.entrega == Entrega.enCampo) ...[
                        OutlinedButton(
                          key: ValueKey('editar_${c['boleta']}'),
                          onPressed: () =>
                              NuevaBoletaScreen.abrir(context, editar: b),
                          child: const Text('Editar'),
                        ),
                        TextButton(
                          key: ValueKey('eliminar_${c['boleta']}'),
                          onPressed: () => _eliminar(b),
                          child: const Text('Eliminar'),
                        ),
                      ],
                      TextButton(
                        onPressed: () => _avisarOficina(b),
                        child: const Text('Algo está mal: avisar a la oficina'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _dato('Clasificación', b.trabajo.clasificacion),
                  _dato(
                    'Cliente',
                    ResumenCliente.sinGritar(c['cliente'] ?? ''),
                  ),
                  _dato('Medidor encontrado', _medidor(c, 'encontrado')),
                  if ((c['medidor_instalado'] ?? '').isNotEmpty)
                    _dato('Medidor instalado', _medidor(c, 'instalado')),
                  _dato(
                    'Materiales',
                    [
                      for (final m in CatalogoService.obtenerMateriales())
                        if ((b.trabajo.materiales[m.matricula] ?? 0) > 0)
                          '${m.nombre} (${EditorMateriales.cantidad(m, b.trabajo.materiales[m.matricula]!)})',
                    ].join(', '),
                  ),
                  _dato(
                    'Atendió',
                    ResumenCliente.sinGritar(c['usuario_nombre'] ?? ''),
                  ),
                  _dato('Observación', b.observacion),
                  _dato('Por reportar', b.trabajo.hallazgos.join(', ')),
                  if (b.entrega == Entrega.entregada)
                    const Text(
                      'Ya está en la oficina. Para editarla, pídeles que te la '
                      'devuelvan.',
                      style: TextStyle(color: AppColors.tintaSuave),
                    ),
                  if (b.nota.isNotEmpty)
                    Etiqueta('Avisaste: ${b.nota}', aviso: true),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _medidor(Map<String, String> c, String s) => [
    c['medidor_$s'] ?? '',
    c['marca_$s'] ?? '',
    if ((c['estado_$s'] ?? '').isNotEmpty) '${c['estado_$s']} kWh',
  ].where((x) => x.isNotEmpty).join(' · ');

  Widget _dato(String que, String valor) => valor.isEmpty
      ? const SizedBox()
      : Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$que: ',
                  style: const TextStyle(color: AppColors.tintaSuave),
                ),
                TextSpan(text: valor),
              ],
            ),
          ),
        );
}

/// Datos y firma del técnico. Se piden una vez y quedan en este equipo.
class QuienEres extends StatefulWidget {
  const QuienEres({super.key});

  static Future<bool> abrir(BuildContext c) async =>
      await showDialog<bool>(context: c, builder: (_) => const QuienEres()) ??
      false;

  @override
  State<QuienEres> createState() => _QuienEresState();
}

class _QuienEresState extends State<QuienEres> {
  final _p = PreferenciasService.instancia;
  late final _dni = TextEditingController(text: _p.tecnicoDni);
  late final _nombre = TextEditingController(text: _p.tecnicoNombre);
  late Firma? _firma = _p.firmaTecnico;
  String _error = '';

  @override
  void dispose() {
    _dni.dispose();
    _nombre.dispose();
    super.dispose();
  }

  void _guardar() {
    final dni = _dni.text.trim(), nombre = _nombre.text.trim();
    if (nombre.isEmpty || !RegExp(r'^\d{8}$').hasMatch(dni)) {
      setState(
        () => _error = nombre.isEmpty
            ? 'Escribe tu nombre.'
            : 'El DNI tiene 8 números.',
      );
      return;
    }
    _p.cambiar(tecnicoDni: dni, tecnicoNombre: nombre, firmaTecnico: _firma);
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    scrollable: true,
    title: const Text('¿Quién hace el trabajo?'),
    content: SizedBox(
      width: 460,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Se pide una sola vez. Tus datos y tu firma saldrán en cada '
            'boleta que hagas.',
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('yo_dni'),
            controller: _dni,
            decoration: const InputDecoration(labelText: 'Tu DNI'),
            onChanged: (x) {
              final p = DatosOficina.instancia.persona(x);
              if (x.length == 8 && p != null) _nombre.text = p.nombre;
            },
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('yo_nombre'),
            controller: _nombre,
            decoration: const InputDecoration(labelText: 'Tu nombre'),
          ),
          const SizedBox(height: 14),
          LienzoFirma(
            nombre: 'Tu firma',
            firma: _firma,
            onCambio: (f) => _firma = f,
          ),
          if (_error.isNotEmpty) Etiqueta(_error, aviso: true),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _guardar, child: const Text('Guardar')),
    ],
  );
}
