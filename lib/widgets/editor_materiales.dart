import 'package:flutter/material.dart';

import '../models/catalogo.dart';
import '../services/catalogo_service.dart';
import '../services/preferencias_service.dart';
import '../services/reglas_trabajo.dart';
import '../theme/app_theme.dart';
import 'piezas.dart';

/// Materiales de una boleta, con agregar, quitar y cambiar cantidad siempre a
/// la vista. Es el mismo en campo ([grande]) y en oficina.
class EditorMateriales extends StatelessWidget {
  final TrabajoRealizado trabajo;
  final VoidCallback onCambio;
  final bool grande;

  const EditorMateriales({
    super.key,
    required this.trabajo,
    required this.onCambio,
    this.grande = false,
  });

  static String cantidad(MaterialCatalogo m, double q) {
    final n = q == q.roundToDouble()
        ? q.toInt().toString()
        : q.toStringAsFixed(1).replaceAll('.', ',');
    return m.esPorMetro ? '$n\u00a0m' : n;
  }

  @override
  Widget build(BuildContext context) {
    final usados = CatalogoService.obtenerMateriales()
        .where((m) => (trabajo.materiales[m.matricula] ?? 0) > 0)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            Text(
              'Materiales (${usados.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            OutlinedButton.icon(
              onPressed: () => _agregar(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Agregar material'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (usados.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Todavía no hay materiales. Se agregan solos al marcar una '
              'actividad, o uno por uno con el botón.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        for (final m in usados) _fila(context, m),
      ],
    );
  }

  void _agregar(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => _ElegirMaterial(trabajo: trabajo, onCambio: onCambio),
  );

  Widget _fila(BuildContext context, MaterialCatalogo m) {
    final q = trabajo.materiales[m.matricula]!;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borde)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: grande ? 6 : 1),
        child: Row(
          children: [
            Expanded(
              child: Text(
                m.nombre,
                style: grande ? const TextStyle(fontSize: 16) : null,
              ),
            ),
            ContadorMaterial(
              material: m,
              trabajo: trabajo,
              grande: grande,
              onCambio: onCambio,
            ),
            IconButton(
              tooltip: 'Quitar ${m.nombre}',
              iconSize: grande ? 24 : 18,
              visualDensity: grande ? null : VisualDensity.compact,
              onPressed: () {
                trabajo.fijarCantidad(m.matricula, 0);
                onCambio();
                avisar(
                  context,
                  'Quitaste ${m.nombre}',
                  deshacer: () {
                    trabajo.fijarCantidad(m.matricula, q);
                    onCambio();
                  },
                );
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

/// − cantidad +. Al llegar a cero, el material sale de la boleta.
class ContadorMaterial extends StatelessWidget {
  final MaterialCatalogo material;
  final TrabajoRealizado trabajo;
  final VoidCallback onCambio;
  final bool grande;

  const ContadorMaterial({
    super.key,
    required this.material,
    required this.trabajo,
    required this.onCambio,
    this.grande = false,
  });

  @override
  Widget build(BuildContext context) {
    final paso = material.esPorMetro ? .1 : 1.0;
    final q = trabajo.materiales[material.matricula] ?? 0;
    Widget boton(IconData i, String que, double d) => IconButton(
      tooltip: '$que ${material.nombre}',
      iconSize: grande ? 26 : 18,
      constraints: grande
          ? const BoxConstraints(minWidth: 48, minHeight: 48)
          : null,
      visualDensity: grande ? null : VisualDensity.compact,
      onPressed: d < 0 && q <= 0
          ? null
          : () {
              trabajo.cambiarCantidad(material.matricula, d);
              onCambio();
            },
      icon: Icon(i),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        boton(Icons.remove, 'Menos', -paso),
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: 44 * MediaQuery.textScalerOf(context).scale(1),
          ),
          child: Text(
            EditorMateriales.cantidad(material, q),
            textAlign: TextAlign.center,
            style: AppTheme.cifras.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: grande ? 20 : 15,
            ),
          ),
        ),
        boton(Icons.add, 'Más', paso),
      ],
    );
  }
}

class _ElegirMaterial extends StatefulWidget {
  final TrabajoRealizado trabajo;
  final VoidCallback onCambio;
  const _ElegirMaterial({required this.trabajo, required this.onCambio});

  @override
  State<_ElegirMaterial> createState() => _ElegirMaterialState();
}

class _ElegirMaterialState extends State<_ElegirMaterial> {
  String _busca = '';

  void _cambio() {
    setState(() {});
    widget.onCambio();
  }

  @override
  Widget build(BuildContext context) {
    final q = _busca.trim().toLowerCase();
    final lista = CatalogoService.obtenerMateriales()
        .where(
          (m) => '${m.nombre} ${m.descripcion} ${m.matricula} ${m.categoria}'
              .toLowerCase()
              .contains(q),
        )
        .toList();
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Agregar material',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('buscar_material'),
                    autofocus: true,
                    onChanged: (v) => setState(() => _busca = v),
                    decoration: const InputDecoration(
                      hintText: 'Busca por nombre o código',
                      prefixIcon: Icon(Icons.search, size: 20),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: lista.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No hay un material con «$_busca».\n'
                          'Puedes crearlo aquí abajo.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      itemCount: lista.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (_, i) {
                        final m = lista[i];
                        final usa =
                            (widget.trabajo.materiales[m.matricula] ?? 0) > 0;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.nombre,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: usa
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                    Text(
                                      m.matricula,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (usa)
                                ContadorMaterial(
                                  material: m,
                                  trabajo: widget.trabajo,
                                  onCambio: _cambio,
                                )
                              else
                                OutlinedButton(
                                  key: ValueKey('agregar_${m.matricula}'),
                                  onPressed: () {
                                    widget.trabajo.fijarCantidad(
                                      m.matricula,
                                      1,
                                    );
                                    _cambio();
                                  },
                                  child: const Text('Agregar'),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 24, 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () async {
                      final m = await crearMaterial(context, nombre: _busca);
                      if (m == null || !mounted) return;
                      widget.trabajo.fijarCantidad(m.matricula, 1);
                      _cambio();
                    },
                    child: const Text('No está en la lista: crearlo'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Listo'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Crea un material nuevo y lo deja en el catálogo de esta computadora.
Future<MaterialCatalogo?> crearMaterial(
  BuildContext context, {
  String nombre = '',
}) => showDialog<MaterialCatalogo>(
  context: context,
  builder: (_) => _CrearMaterial(nombre: nombre),
);

class _CrearMaterial extends StatefulWidget {
  final String nombre;
  const _CrearMaterial({required this.nombre});

  @override
  State<_CrearMaterial> createState() => _CrearMaterialState();
}

class _CrearMaterialState extends State<_CrearMaterial> {
  late final _nombre = TextEditingController(text: widget.nombre.trim());
  final _codigo = TextEditingController();
  String _unidad = 'Unidad';
  String _error = '';

  @override
  void dispose() {
    _nombre.dispose();
    _codigo.dispose();
    super.dispose();
  }

  void _guardar() {
    final n = _nombre.text.trim();
    if (n.isEmpty) {
      setState(() => _error = 'Escribe el nombre del material.');
      return;
    }
    var codigo = _codigo.text.trim().toUpperCase();
    if (codigo.isEmpty) {
      // Con la hora: dos técnicos no crean el mismo código para cosas distintas
      final t = DateTime.now().millisecondsSinceEpoch;
      codigo = 'PROPIO-${t.toRadixString(36).toUpperCase()}';
    }
    final m = MaterialCatalogo.deJson({
      'codigo': codigo,
      'nombre': n,
      'unidad': _unidad,
    });
    final error = PreferenciasService.instancia.agregarMaterial(m);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, m);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    title: const Text('Material nuevo'),
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const ValueKey('material_nombre'),
            controller: _nombre,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nombre'),
            onSubmitted: (_) => _guardar(),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('material_codigo'),
            controller: _codigo,
            decoration: const InputDecoration(labelText: 'Código (opcional)'),
            onSubmitted: (_) => _guardar(),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Se cuenta por'),
              for (final (u, t) in const [
                ('Unidad', 'Unidades'),
                ('Metros', 'Metros'),
              ])
                OpcionBoton(
                  texto: t,
                  nombre: t,
                  elegida: _unidad == u,
                  onTap: () => setState(() => _unidad = u),
                ),
            ],
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Etiqueta(_error, aviso: true),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _guardar, child: const Text('Crear')),
    ],
  );
}
