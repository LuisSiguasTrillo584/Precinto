import 'package:flutter/material.dart';

import '../services/preferencias_service.dart';
import '../services/reglas_trabajo.dart';
import '../theme/app_theme.dart';
import 'piezas.dart';

/// Candado para lo que se hace en casi todas las casas (rotulado, limpieza,
/// mica…): se marca solo en las siguientes boletas efectivas.
class TrabajosFijos extends StatelessWidget {
  final TrabajoRealizado trabajo;
  final bool grande;
  const TrabajosFijos({super.key, required this.trabajo, this.grande = false});

  static String nombre(String id) =>
      actividades.where((a) => a.id == id).firstOrNull?.etiqueta ?? id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PreferenciasService.instancia,
    builder: (context, _) {
      final p = PreferenciasService.instancia;
      final fijos = p.trabajosFijos;
      final marcados = trabajo.fijables;
      final iguales =
          fijos.length == marcados.length && fijos.containsAll(marcados);
      void poner(Set<String> nuevos, String aviso) {
        final antes = {...fijos};
        p.cambiar(trabajosFijos: nuevos);
        avisar(context, aviso, deshacer: () => p.cambiar(trabajosFijos: antes));
      }

      final alto = grande
          ? TextButton.styleFrom(minimumSize: const Size(0, 48))
          : null;
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Icon(
            fijos.isEmpty ? Icons.lock_open_outlined : Icons.lock,
            size: grande ? 22 : 16,
            color: fijos.isEmpty ? AppColors.tintaSuave : AppColors.petroleo,
          ),
          if (fijos.isNotEmpty)
            Text('Siempre: ${fijos.map(nombre).join(', ')}'),
          if (marcados.isNotEmpty && !iguales)
            TextButton(
              key: const ValueKey('fijar_trabajos'),
              style: alto,
              onPressed: () => poner(
                marcados,
                'Se marcará solo: ${marcados.map(nombre).join(', ')}',
              ),
              child: Text(
                fijos.isEmpty
                    ? 'Mantener lo marcado en las siguientes'
                    : 'Cambiar por lo marcado',
              ),
            ),
          if (fijos.isEmpty && marcados.isEmpty)
            const Text(
              'Marca lo que haces siempre para mantenerlo',
              style: TextStyle(color: AppColors.tintaSuave),
            ),
          if (fijos.isNotEmpty)
            TextButton(
              style: alto,
              onPressed: () => poner(const {}, 'Ya no se marca nada solo'),
              child: const Text('Soltar'),
            ),
        ],
      );
    },
  );
}

/// Lo que el técnico encontró y hay que reportar, como corriente en la tapa.
class EditorHallazgos extends StatefulWidget {
  final TrabajoRealizado trabajo;
  final VoidCallback onCambio;
  const EditorHallazgos({
    super.key,
    required this.trabajo,
    required this.onCambio,
  });

  @override
  State<EditorHallazgos> createState() => _EditorHallazgosState();
}

class _EditorHallazgosState extends State<EditorHallazgos> {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '¿Hay algo que reportar?',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final h in hallazgosComunes)
            OpcionBoton(
              texto: h,
              nombre: h,
              elegida: widget.trabajo.hallazgos.contains(h),
              onTap: () {
                widget.trabajo.alternarHallazgo(h);
                widget.onCambio();
              },
            ),
        ],
      ),
      const SizedBox(height: 8),
      OtroHallazgo(trabajo: widget.trabajo, onCambio: widget.onCambio),
    ],
  );
}

class OtroHallazgo extends StatefulWidget {
  final TrabajoRealizado trabajo;
  final VoidCallback onCambio;
  const OtroHallazgo({
    super.key,
    required this.trabajo,
    required this.onCambio,
  });

  @override
  State<OtroHallazgo> createState() => _OtroHallazgoState();
}

class _OtroHallazgoState extends State<OtroHallazgo> {
  late final _texto = TextEditingController(text: widget.trabajo.otroHallazgo);

  @override
  void didUpdateWidget(OtroHallazgo old) {
    super.didUpdateWidget(old);
    final x = widget.trabajo.otroHallazgo;
    if (_texto.text.trim() != x) _texto.text = x;
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: const ValueKey('otro_hallazgo'),
    controller: _texto,
    decoration: const InputDecoration(
      labelText: 'Otra observación',
      helperText: 'El cliente la verá en su resumen.',
    ),
    onChanged: (x) {
      widget.trabajo.otroHallazgo = x;
      widget.onCambio();
    },
  );
}
