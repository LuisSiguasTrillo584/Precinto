import 'package:flutter/material.dart';

import '../models/catalogo.dart';
import '../services/catalogo_service.dart';
import '../services/preferencias_service.dart';
import '../services/reglas_trabajo.dart';
import '../theme/app_theme.dart';
import 'piezas.dart';

/// Baremos que no salen de una actividad marcada (murete, cambio de caja…) y
/// los que creó la persona. Los de las actividades se ponen solos.
class EditorBaremos extends StatelessWidget {
  final TrabajoRealizado trabajo;
  final VoidCallback onCambio;
  final bool grande;

  const EditorBaremos({
    super.key,
    required this.trabajo,
    required this.onCambio,
    this.grande = false,
  });

  @override
  Widget build(BuildContext context) {
    final puestos = trabajo.baremosExtra.toList()..sort();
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
              puestos.isEmpty
                  ? 'Otros trabajos'
                  : 'Otros trabajos (${puestos.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            OutlinedButton.icon(
              style: grande
                  ? OutlinedButton.styleFrom(minimumSize: const Size(0, 52))
                  : null,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) =>
                    _ElegirBaremo(trabajo: trabajo, onCambio: onCambio),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Agregar baremo'),
            ),
          ],
        ),
        for (final codigo in puestos)
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.borde)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${codigoBaremo(codigo)} · ${nombreBaremo(codigo)}',
                    style: grande ? const TextStyle(fontSize: 16) : null,
                  ),
                ),
                IconButton(
                  tooltip: 'Quitar ${codigoBaremo(codigo)}',
                  iconSize: grande ? 24 : 18,
                  constraints: grande
                      ? const BoxConstraints(minWidth: 48, minHeight: 48)
                      : null,
                  visualDensity: grande ? null : VisualDensity.compact,
                  onPressed: () {
                    trabajo.baremosExtra.remove(codigo);
                    onCambio();
                    avisar(
                      context,
                      'Quitaste el baremo ${codigoBaremo(codigo)}',
                      deshacer: () {
                        trabajo.baremosExtra.add(codigo);
                        onCambio();
                      },
                    );
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ElegirBaremo extends StatefulWidget {
  final TrabajoRealizado trabajo;
  final VoidCallback onCambio;
  const _ElegirBaremo({required this.trabajo, required this.onCambio});

  @override
  State<_ElegirBaremo> createState() => _ElegirBaremoState();
}

class _ElegirBaremoState extends State<_ElegirBaremo> {
  String _busca = '';

  void _alternar(String codigo) {
    final s = widget.trabajo.baremosExtra;
    setState(() => s.remove(codigo) ? null : s.add(codigo));
    widget.onCambio();
  }

  @override
  Widget build(BuildContext context) {
    final q = _busca.trim().toLowerCase();
    final lista = CatalogoService.obtenerBaremos()
        .where(
          (b) =>
              !baremosAutomaticos.contains(b.codigo) &&
              '${b.codigoOficial} ${b.actividad}'.toLowerCase().contains(q),
        )
        .toList();
    return AlertDialog(
      backgroundColor: Colors.white,
      title: const Text('Agregar baremo'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('buscar_baremo'),
                onChanged: (x) => setState(() => _busca = x),
                decoration: const InputDecoration(
                  hintText: 'Busca por código o trabajo',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Los de medidor, cerradura, mica, tapa, interruptor y reja se '
                'ponen solos al marcar el trabajo.',
                style: TextStyle(color: AppColors.tintaSuave),
              ),
              const SizedBox(height: 8),
              for (final b in lista)
                CasillaPrecinto(
                  key: ValueKey('baremo_${b.codigo}'),
                  texto: '${b.codigoOficial} · ${nombreBaremo(b.codigo)}',
                  marcada: widget.trabajo.baremosExtra.contains(b.codigo),
                  onTap: () => _alternar(b.codigo),
                ),
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Ninguno coincide. Puedes crearlo.'),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final b = await editarBaremo(context, actividad: _busca);
            if (b != null && mounted) _alternar(b.codigo);
          },
          child: const Text('Crear baremo'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}

/// Crea un baremo, o cambia uno propio si se pasa [actual].
Future<BaremoCatalogo?> editarBaremo(
  BuildContext context, {
  BaremoCatalogo? actual,
  String actividad = '',
}) => showDialog<BaremoCatalogo>(
  context: context,
  builder: (_) => _EditarBaremo(actual: actual, actividad: actividad),
);

class _EditarBaremo extends StatefulWidget {
  final BaremoCatalogo? actual;
  final String actividad;
  const _EditarBaremo({this.actual, required this.actividad});

  @override
  State<_EditarBaremo> createState() => _EditarBaremoState();
}

class _EditarBaremoState extends State<_EditarBaremo> {
  late final _codigo = TextEditingController(text: widget.actual?.codigo);
  late final _trabajo = TextEditingController(
    text: widget.actual?.actividad ?? widget.actividad.trim(),
  );
  late final _precio = TextEditingController(
    text: switch (widget.actual?.precio ?? 0) {
      0 => '',
      final p when p == p.roundToDouble() => '${p.toInt()}',
      final p => '$p',
    },
  );
  String _error = '';

  @override
  void dispose() {
    _codigo.dispose();
    _trabajo.dispose();
    _precio.dispose();
    super.dispose();
  }

  void _guardar() {
    final codigo = _codigo.text.trim().toUpperCase();
    final trabajo = _trabajo.text.trim();
    final escrito = _precio.text.trim().replaceAll(',', '.');
    final precio = escrito.isEmpty ? 0.0 : double.tryParse(escrito);
    final error = codigo.isEmpty
        ? 'Escribe el código.'
        : trabajo.isEmpty
        ? 'Escribe qué trabajo es.'
        : precio == null || !precio.isFinite || precio < 0
        ? 'El precio debe ser un número.'
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final b = BaremoCatalogo(
      id: codigo,
      codigo: codigo,
      actividad: trabajo.toUpperCase(),
      precio: precio!,
      categoria: widget.actual?.categoria ?? 'OTROS',
    );
    final p = PreferenciasService.instancia;
    if (widget.actual != null) {
      p.cambiarBaremo(b);
    } else {
      final repetido = p.agregarBaremo(b);
      if (repetido != null) {
        setState(() => _error = repetido);
        return;
      }
    }
    Navigator.pop(context, b);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    scrollable: true,
    title: Text(widget.actual == null ? 'Baremo nuevo' : 'Cambiar baremo'),
    content: SizedBox(
      width: 400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('baremo_codigo'),
            controller: _codigo,
            enabled: widget.actual == null,
            autofocus: widget.actual == null,
            decoration: const InputDecoration(labelText: 'Código'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('baremo_trabajo'),
            controller: _trabajo,
            maxLines: null,
            decoration: const InputDecoration(labelText: 'Trabajo'),
          ),
          // Los montos son de la oficina: en campo no se piden ni se ven
          if (PreferenciasService.instancia.modo != 'campo') ...[
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('baremo_precio'),
              controller: _precio,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Precio (opcional)',
                helperText: 'Precio base, antes del factor K.',
              ),
              onSubmitted: (_) => _guardar(),
            ),
          ],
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
      FilledButton(
        onPressed: _guardar,
        child: Text(widget.actual == null ? 'Crear' : 'Guardar'),
      ),
    ],
  );
}
