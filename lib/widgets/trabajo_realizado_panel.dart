import 'package:flutter/material.dart';

import '../services/preferencias_service.dart';
import '../services/reglas_trabajo.dart';
import '../theme/app_theme.dart';
import 'editor_baremos.dart';
import 'editor_materiales.dart';
import 'otro_motivo.dart';
import 'piezas.dart';
import 'trabajos_fijos.dart';

/// Trabajo realizado: tipo, resultado, actividades (cada una agrega su juego
/// de materiales), materiales y avisos.
class TrabajoRealizadoPanel extends StatefulWidget {
  final TrabajoRealizado trabajo;
  final ContextoTrabajo contexto;
  final List<String> avisos;
  final VoidCallback onCambio;
  final void Function(String actividadId) onAlternarActividad;

  const TrabajoRealizadoPanel({
    super.key,
    required this.trabajo,
    required this.contexto,
    required this.avisos,
    required this.onCambio,
    required this.onAlternarActividad,
  });

  @override
  State<TrabajoRealizadoPanel> createState() => _TrabajoRealizadoPanelState();
}

class _TrabajoRealizadoPanelState extends State<TrabajoRealizadoPanel> {
  TrabajoRealizado get t => widget.trabajo;

  Widget _dosColumnas(List<Widget> hijos) => LayoutBuilder(
    builder: (context, c) {
      final dos = c.maxWidth > 400 * MediaQuery.textScalerOf(context).scale(1);
      return Wrap(
        spacing: 20,
        children: [
          for (final h in hijos)
            SizedBox(width: dos ? (c.maxWidth - 20) / 2 : c.maxWidth, child: h),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borde)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Trabajo realizado', style: estilo.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              SegmentedButton<Resultado>(
                showSelectedIcon: false,
                emptySelectionAllowed: true,
                segments: const [
                  ButtonSegment(
                    value: Resultado.realizado,
                    label: Text('Efectivo'),
                  ),
                  ButtonSegment(
                    value: Resultado.noRealizado,
                    label: Text(noEfectivo),
                  ),
                ],
                selected: {if (t.resultado != null) t.resultado!},
                onSelectionChanged: (s) {
                  t.resultado = s.isEmpty ? null : s.first;
                  if (t.resultado == Resultado.realizado) {
                    t.aplicarFijos(
                      PreferenciasService.instancia.trabajosFijos,
                      widget.contexto,
                    );
                  }
                  widget.onCambio();
                },
              ),
            ],
          ),
          if (t.resultado == Resultado.realizado && t.tieneTrabajo)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Etiqueta(t.clasificacion),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      t.actividadesMarcadas.contains('MED')
                          ? 'Porque se cambió el medidor'
                          : 'Porque no se cambió el medidor',
                      style: estilo.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          if (t.resultado == Resultado.noRealizado)
            _motivos(estilo)
          else ...[
            _dosColumnas([
              for (final a in actividades)
                Tooltip(
                  message: codigoBaremo(baremoDe(a.id, widget.contexto)),
                  child: CasillaPrecinto(
                    texto: a.etiqueta,
                    marcada: t.actividadesMarcadas.contains(a.id),
                    atajo: 'Ctrl ${a.tecla}',
                    onTap: () => widget.onAlternarActividad(a.id),
                  ),
                ),
              for (final a in trabajosAdicionales)
                CasillaPrecinto(
                  texto: a,
                  marcada: t.adicionales.contains(a),
                  onTap: () {
                    t.resultado ??= Resultado.realizado;
                    t.alternarAdicional(a);
                    widget.onCambio();
                  },
                ),
            ]),
            const SizedBox(height: 4),
            TrabajosFijos(trabajo: t),
            if (widget.avisos.isNotEmpty) ...[
              const SizedBox(height: 8),
              _avisos(),
            ],
            const SizedBox(height: 10),
            EditorBaremos(
              trabajo: t,
              onCambio: () {
                t.resultado ??= Resultado.realizado;
                widget.onCambio();
              },
            ),
            const SizedBox(height: 10),
            EditorMateriales(
              trabajo: t,
              onCambio: () {
                t.resultado ??= Resultado.realizado;
                widget.onCambio();
              },
            ),
          ],
          const SizedBox(height: 14),
          EditorHallazgos(trabajo: t, onCambio: widget.onCambio),
        ],
      ),
    );
  }

  /// Un motivo escrito por la persona.
  bool get _esOtro =>
      t.motivo.isNotEmpty &&
      (t.motivo == motivoOtro || !motivosNoRealizado.contains(t.motivo));

  Widget _motivos(TextTheme estilo) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 4),
      Text('No se hizo ningún trabajo. ¿Por qué? *', style: estilo.bodySmall),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final m in motivosNoRealizado)
            OpcionBoton(
              texto: m,
              nombre: m,
              elegida: m == motivoOtro ? _esOtro : t.motivo == m,
              onTap: () {
                t.motivo = t.motivo == m || (m == motivoOtro && _esOtro)
                    ? ''
                    : m;
                widget.onCambio();
              },
            ),
        ],
      ),
      if (_esOtro) OtroMotivo(trabajo: t, onCambio: widget.onCambio),
      const SizedBox(height: 10),
      Text('La visita era por', style: estilo.bodySmall),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          for (final (id, nombre) in const [
            (tipoOrm, mantenimientoOrm),
            (tipoDeficiencias, deficiencias),
          ])
            OpcionBoton(
              texto: nombre,
              nombre: nombre,
              elegida: t.tipoTrabajo == id,
              onTap: () {
                t.tipoTrabajo = id;
                widget.onCambio();
              },
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Se registra como visita sin actuación (${codigoBaremo('SRV13')}).',
        style: estilo.bodySmall,
      ),
    ],
  );

  Widget _avisos() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.naranjaCrema,
      borderRadius: BorderRadius.circular(AppTheme.radio),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.info_outline,
            size: 18,
            color: AppColors.naranjaTexto,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            widget.avisos.join('\n'),
            style: const TextStyle(color: AppColors.naranjaTexto),
          ),
        ),
      ],
    ),
  );
}
