import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../services/catalogo_service.dart';
import '../../services/lote_service.dart';
import '../../services/preferencias_service.dart';
import '../../services/reglas_trabajo.dart';
import '../../services/resumen_cliente.dart';
import '../../services/tarifas.dart';
import '../../theme/app_theme.dart';
import '../../widgets/logo_precinto.dart';
import '../../widgets/piezas.dart';
import '../resumen/resumen_cliente_screen.dart';

/// Suma al lote las boletas de un archivo de campo. Las que ya estaban se
/// dejan como están, para no perder lo que la oficina corrigió.
Future<({String mensaje, Set<String> nuevas})> recibirDeCampo(
  String texto,
) async {
  final lote = LoteService.instancia;
  final r = desempaquetar(texto);
  for (final m in r.materiales) {
    if (CatalogoService.material(m.matricula) == null) {
      PreferenciasService.instancia.agregarMaterial(m);
    }
  }
  for (final b in r.baremos) {
    PreferenciasService.instancia.agregarBaremo(b);
  }
  final ya = {for (final b in lote.boletas) b.id};
  final nuevas = [
    for (final b in r.boletas)
      if (!ya.contains(b.id)) b.conPreciosDeHoy(),
  ];
  final repetidas = [
    for (final b in nuevas)
      if (lote.yaExisteBoleta(b.campos['boleta'] ?? '')) b.campos['boleta'],
  ];
  if (nuevas.isNotEmpty) await lote.reemplazar([...lote.boletas, ...nuevas]);
  final antes = r.boletas.length - nuevas.length;
  return (
    mensaje: [
      nuevas.isEmpty
          ? 'No hay boletas nuevas en ese archivo'
          : 'Recibidas: ${nuevas.length}',
      if (antes > 0) 'ya estaban: $antes',
      if (repetidas.isNotEmpty)
        'revisa los números repetidos: ${repetidas.join(', ')}',
    ].join(' · '),
    nuevas: {for (final b in nuevas) b.id},
  );
}

/// Boletas del día, digitadas aquí o recibidas de campo, listas para exportar
/// al Excel de liquidación.
class LoteScreen extends StatefulWidget {
  final void Function(BoletaDigitada) onEditar;
  const LoteScreen({super.key, required this.onEditar});

  @override
  State<LoteScreen> createState() => _LoteScreenState();
}

class _LoteScreenState extends State<LoteScreen> {
  final lote = LoteService.instancia;
  bool _exportando = false;

  void _aviso(String t, {VoidCallback? deshacer}) =>
      avisar(context, t, deshacer: deshacer);

  Future<void> _exportar() async {
    final boletas = lote.deOficina;
    if (boletas.isEmpty) return;
    final hoy = DateTime.now();
    final nombre =
        'Digitacion_${hoy.year}-${hoy.month.toString().padLeft(2, '0')}-${hoy.day.toString().padLeft(2, '0')}.xlsx';
    final destino = await getSaveLocation(
      suggestedName: nombre,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Excel', extensions: ['xlsx']),
      ],
    );
    if (destino == null) return;
    setState(() => _exportando = true);
    try {
      var ruta = destino.path;
      if (!ruta.toLowerCase().endsWith('.xlsx')) ruta = '$ruta.xlsx';
      await File(ruta).writeAsBytes(exportarLote(boletas));
      _aviso('Listo: ${boletas.length} boletas exportadas a $ruta');
    } catch (e) {
      _aviso('No se pudo guardar el Excel: $e');
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  Future<void> _vaciar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Empezar otro lote?'),
        content: const Text(
          'Se quitan las boletas de esta lista. Hazlo después de exportar. '
          'Lo hecho en campo sigue en «Mi trabajo». Podrás deshacerlo justo '
          'después.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Empezar otro lote'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final copia = [...lote.boletas];
    unawaited(lote.cerrarLote());
    _aviso(
      'Lote cerrado',
      deshacer: () {
        lote.documentosCerrados.clear();
        lote.reemplazar(copia);
      },
    );
  }

  /// Recibe el archivo que guardó un técnico en otra computadora.
  Future<void> _recibir() async {
    final archivo = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Precinto', extensions: ['precinto']),
      ],
    );
    if (archivo == null) return;
    try {
      final r = await recibirDeCampo(await archivo.readAsString());
      _aviso(
        r.mensaje,
        deshacer: r.nuevas.isEmpty
            ? null
            : () => lote.reemplazar([
                for (final b in lote.boletas)
                  if (!r.nuevas.contains(b.id)) b,
              ]),
      );
    } on FormatException catch (e) {
      _aviso('No se pudo recibir: ${e.message}.');
    } catch (e) {
      _aviso('No se pudo leer el archivo: $e');
    }
  }

  String _filtro = 'Todas';
  String _busca = '';
  String? _abierta;

  static bool _esVisita(BoletaDigitada b) =>
      b.trabajo.resultado == Resultado.noRealizado;

  bool _pasa(BoletaDigitada b) {
    final entra = switch (_filtro) {
      'Por revisar' => b.porRevisar.isNotEmpty,
      'De campo' => b.deCampo,
      _ when _filtro == b.trabajo.clasificacion => true,
      mantenimientoOrm || deficiencias || noEfectivo => false,
      'Por reportar' => b.trabajo.hallazgos.isNotEmpty,
      _ => true,
    };
    if (!entra) return false;
    final q = _busca.trim().toLowerCase();
    return q.isEmpty ||
        [
          'boleta',
          'suministro',
          'cliente',
          'direccion',
          'medidor_encontrado',
          'medidor_instalado',
          'tecnico_nombre',
        ].any((k) => (b.campos[k] ?? '').toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lote,
    builder: (context, _) {
      final estilo = Theme.of(context).textTheme;
      final todas = lote.deOficina;
      final vista = todas.where(_pasa).toList();
      final mo = todas.fold<int>(0, (s, b) => s + b.filasMO.length);
      final mat = todas.fold<int>(0, (s, b) => s + b.filasMat.length);
      final cuentas = CuentasLote(todas);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Lote del día', style: estilo.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      todas.isEmpty
                          ? 'Se guarda solo en esta computadora'
                          : 'Mano de obra ${soles(cuentas.manoObra)} ($mo '
                                'filas) · Materiales '
                                '${soles(cuentas.materiales)} ($mat filas)',
                      style: estilo.bodySmall,
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: _recibir,
                      child: const Text('Recibir de campo'),
                    ),
                    TextButton(
                      onPressed: todas.isEmpty ? null : _vaciar,
                      child: const Text('Empezar otro lote'),
                    ),
                    OutlinedButton.icon(
                      onPressed: vista.isEmpty
                          ? null
                          : () => ResumenClienteScreen.abrir(context, vista),
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: Text(
                        vista.length == todas.length
                            ? 'Hojas de clientes'
                            : 'Hojas de estos ${vista.length}',
                      ),
                    ),
                    FilledButton(
                      onPressed: todas.isEmpty || _exportando
                          ? null
                          : _exportar,
                      child: Text(
                        _exportando ? 'Exportando…' : 'Exportar a Excel',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (todas.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LogoPrecinto(alto: 56, color: AppColors.celesteBorde),
                    const SizedBox(height: 14),
                    Text('Aún no hay boletas', style: estilo.titleMedium),
                    const SizedBox(height: 4),
                    const Text(
                      'Aquí aparecen las que guardes en Digitar y las que '
                      'entregue el personal de campo.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 300,
                    child: TextField(
                      key: const ValueKey('buscar_lote'),
                      onChanged: (v) => setState(() => _busca = v),
                      decoration: const InputDecoration(
                        hintText: 'Boleta, suministro o dirección',
                        prefixIcon: Icon(Icons.search, size: 18),
                      ),
                    ),
                  ),
                  for (final (f, n) in [
                    ('Todas', todas.length),
                    (
                      'Por revisar',
                      todas.where((b) => b.porRevisar.isNotEmpty).length,
                    ),
                    (
                      'Por reportar',
                      todas.where((b) => b.trabajo.hallazgos.isNotEmpty).length,
                    ),
                    ('De campo', todas.where((b) => b.deCampo).length),
                    for (final c in const [
                      mantenimientoOrm,
                      deficiencias,
                      noEfectivo,
                    ])
                      (
                        c,
                        todas.where((b) => b.trabajo.clasificacion == c).length,
                      ),
                  ])
                    OpcionBoton(
                      texto: '$f ($n)',
                      nombre: '$f, $n boletas',
                      elegida: _filtro == f,
                      onTap: () => setState(() => _filtro = f),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      'M medidor · C cerradura · V visor · T tapa · '
                      'I interruptor · R reja',
                      style: estilo.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _planilla(vista)),
          ],
        ],
      );
    },
  );

  Widget _planilla(List<BoletaDigitada> vista) => LayoutBuilder(
    builder: (context, c) {
      final e = MediaQuery.textScalerOf(context).scale(1);
      final anchos = [
        92.0,
        108.0,
        0.0,
        160.0,
        108.0,
        108.0,
        176.0,
        84.0,
        104.0,
        36.0,
      ].map((x) => x * e).toList();
      final fijo = anchos.fold<double>(48, (s, x) => s + x);
      final direccion = (c.maxWidth - fijo).clamp(190 * e, double.infinity);
      anchos[2] = direccion;
      final ancho = fijo + direccion;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: ancho,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Celdas(
                anchos: anchos,
                alto: 34,
                hijos: [
                  for (final t in const [
                    'Boleta', 'Suministro', 'Dirección', //
                    'Clasificación', 'Registrado',
                    'Instalado',
                    'Trabajo',
                    'Materiales',
                    'Situación',
                    '',
                  ])
                    Text(t, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
              const Divider(color: AppColors.bordeCampo),
              Expanded(
                child: vista.isEmpty
                    ? const Center(
                        child: Text('Ninguna boleta coincide con la búsqueda.'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: vista.length,
                        itemBuilder: (_, i) => _fila(vista[i], anchos),
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _fila(BoletaDigitada b, List<double> anchos) {
    final abierta = _abierta == b.id;
    String v(String k) {
      final t = b.campos[k] ?? '';
      return t.isEmpty ? '—' : t;
    }

    Widget cifra(String k) => Text(
      v(k),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTheme.cifras.copyWith(fontWeight: FontWeight.w600),
    );
    const letras = {
      'MED': 'M', 'CER': 'C', 'MIC': 'V', 'TAP': 'T', 'TER': 'I', 'REJ': 'R', //
    };
    final materiales = b.trabajo.materiales.values.where((q) => q > 0).length;
    return Container(
      decoration: BoxDecoration(
        color: abierta ? AppColors.celeste : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: abierta ? AppColors.petroleo : AppColors.borde,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: abierta,
            child: InkWell(
              key: ValueKey('fila_${b.campos['boleta']}'),
              onTap: () => setState(() => _abierta = abierta ? null : b.id),
              child: _Celdas(
                anchos: anchos,
                alto: 42,
                hijos: [
                  cifra('boleta'),
                  cifra('suministro'),
                  Text(
                    ResumenCliente.sinGritar(v('direccion')),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  _clase(b),
                  cifra('medidor_encontrado'),
                  cifra('medidor_instalado'),
                  Row(
                    children: [
                      for (final a in actividades)
                        Tooltip(
                          message: a.etiqueta,
                          child: _Letra(
                            letras[a.id]!,
                            b.trabajo.actividadesMarcadas.contains(a.id) &&
                                !_esVisita(b),
                          ),
                        ),
                    ],
                  ),
                  Text(_esVisita(b) ? '—' : '$materiales'),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: b.porRevisar.isNotEmpty
                        ? const Etiqueta('! Revisar', aviso: true)
                        : b.trabajo.hallazgos.isNotEmpty
                        ? const Etiqueta('Reportar', aviso: true)
                        : const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check,
                                size: 16,
                                color: AppColors.verdeTexto,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Lista',
                                style: TextStyle(color: AppColors.verdeTexto),
                              ),
                            ],
                          ),
                  ),
                  Icon(
                    abierta ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: AppColors.tintaSuave,
                  ),
                ],
              ),
            ),
          ),
          if (abierta) _detalle(b),
        ],
      ),
    );
  }

  /// Lo no efectivo resalta con suavidad; al tocar la fila se ve el motivo.
  Widget _clase(BoletaDigitada b) => Align(
    alignment: Alignment.centerLeft,
    child: _esVisita(b)
        ? Tooltip(
            message: b.trabajo.motivo,
            child: const Etiqueta(noEfectivo, aviso: true),
          )
        : Text(b.trabajo.clasificacion),
  );

  Widget _detalle(BoletaDigitada b) {
    final campos = b.campos;
    final tecnico = campos['tecnico_nombre'] ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 2, 24, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              ResumenCliente.sinGritar(campos['cliente'] ?? ''),
              if ((campos['distrito'] ?? '').isNotEmpty)
                ResumenCliente.sinGritar(campos['distrito']!),
              if (tecnico.isNotEmpty)
                'Técnico: ${ResumenCliente.sinGritar(tecnico)}',
              b.deCampo ? 'Hecha en campo' : 'Digitada en oficina',
              if (b.documento.isNotEmpty) b.documento,
            ].join(' · '),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Mano de obra ${soles(b.costoManoObra)} (${[for (final x in b.trabajo.baremos(b.contexto)) '${codigoBaremo(x)} ${soles(b.tarifaUsada.costoBaremo(x))}'].join(' + ')}) · Materiales ${soles(b.costoMateriales)}',
          ),
          if (b.observacion.isNotEmpty) ...[
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Text(b.observacion),
            ),
          ],
          for (final a in [
            for (final h in b.trabajo.hallazgos) 'Por reportar: $h',
            ...b.porRevisar,
          ])
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Etiqueta(a, aviso: true),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => widget.onEditar(b),
                child: const Text('Corregir'),
              ),
              OutlinedButton(
                onPressed: () => ResumenClienteScreen.abrir(context, [b]),
                child: const Text('Hoja del cliente'),
              ),
              if (b.nota.isNotEmpty)
                TextButton(
                  onPressed: () => lote.agregar(b.con(nota: '')),
                  child: const Text('Aviso atendido'),
                ),
              if (b.deCampo)
                TextButton(
                  onPressed: () async {
                    unawaited(lote.agregar(b.con(entrega: Entrega.enCampo)));
                    if (!mounted) return;
                    _aviso(
                      'Boleta ${campos['boleta']} devuelta a campo',
                      deshacer: () => lote.agregar(b),
                    );
                  },
                  child: const Text('Devolver a campo'),
                )
              else
                TextButton(
                  onPressed: () async {
                    final i = lote.boletas.indexOf(b);
                    await lote.quitar(b.id);
                    if (!mounted) return;
                    _aviso(
                      'Boleta ${campos['boleta']} quitada del lote',
                      deshacer: () => lote.insertar(i, b),
                    );
                  },
                  child: const Text('Quitar del lote'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Celdas extends StatelessWidget {
  final List<double> anchos;
  final List<Widget> hijos;
  final double alto;
  const _Celdas({
    required this.anchos,
    required this.hijos,
    required this.alto,
  });

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: alto),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Row(
        children: [
          for (var i = 0; i < hijos.length; i++)
            SizedBox(
              width: anchos[i],
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: hijos[i],
              ),
            ),
        ],
      ),
    ),
  );
}

class _Letra extends StatelessWidget {
  final String texto;
  final bool hecha;
  const _Letra(this.texto, this.hecha);

  @override
  Widget build(BuildContext context) {
    final lado = 22 * MediaQuery.textScalerOf(context).scale(1);
    return Container(
      width: lado,
      height: lado,
      margin: const EdgeInsets.only(right: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: hecha ? AppColors.petroleo : Colors.white,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: hecha ? AppColors.petroleo : AppColors.borde),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 12.5,
          color: hecha ? Colors.white : AppColors.tintaSuave,
        ),
      ),
    );
  }
}
