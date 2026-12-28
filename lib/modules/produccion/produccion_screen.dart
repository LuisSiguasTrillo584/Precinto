import 'package:flutter/material.dart';

import '../../services/catalogo_service.dart';
import '../../services/lote_service.dart';
import '../../services/preferencias_service.dart';
import '../../services/reglas_trabajo.dart';
import '../../services/resumen_cliente.dart';
import '../../services/tarifas.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editor_precios.dart';
import '../../widgets/piezas.dart';

/// Cuánto suma el lote, quién lo hizo y si lo cobrado cuadra con lo usado.
class ProduccionScreen extends StatelessWidget {
  final VoidCallback onVerPrecios;
  const ProduccionScreen({super.key, required this.onVerPrecios});

  static const _nombres = {
    'CERRADURA': 'Cerradura',
    'MEDIDOR': 'Medidor',
    'MICAS': 'Mica o visor',
    'TAPAS': 'Tapa',
    'TERMICO': 'Interruptor',
  };

  void _actualizar(BuildContext context) {
    final lote = LoteService.instancia;
    final antes = {for (final b in lote.boletas) b.id: b};
    lote.cambiarTodas(
      (b) => b.entrega == Entrega.entregada ? b.conPreciosDeHoy() : b,
    );
    avisar(
      context,
      'El lote usa los precios de hoy',
      deshacer: () => lote.cambiarTodas((b) => antes[b.id] ?? b),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      LoteService.instancia,
      PreferenciasService.instancia,
    ]),
    builder: (context, _) {
      final estilo = Theme.of(context).textTheme;
      final boletas = LoteService.instancia.deOficina;
      final c = CuentasLote(boletas);
      final viejas = boletas
          .where(
            (b) =>
                b.tarifa?.distinta(Tarifa.de(b.trabajo, b.contexto)) ?? false,
          )
          .length;
      final deEjemplo = {
        for (final b in boletas)
          for (final id in b.trabajo.baremos(b.contexto))
            if (CatalogoService.baremo(id) case final x?
                when CatalogoService.esDeEjemplo(x))
              id,
      }.isNotEmpty;
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 40),
        children: [
          Text('Producción', style: estilo.titleLarge),
          const SizedBox(height: 2),
          Text(
            'Lo que suma el lote del día. Solo se ve en oficina.',
            style: estilo.bodySmall,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 48,
            runSpacing: 14,
            children: [
              _cifra(
                context,
                'Mano de obra',
                soles(c.manoObra),
                'Precio base × ${CatalogoService.factorK}',
              ),
              _cifra(
                context,
                'Materiales usados',
                soles(c.materiales),
                'Va aparte: no se suma',
              ),
              _cifra(
                context,
                'Boletas',
                '${boletas.length}',
                '${c.tecnicos.fold<int>(0, (s, p) => s + p.noEfectivas)} '
                    'no efectivas',
              ),
            ],
          ),
          if (deEjemplo)
            _aviso(
              'Estos montos usan precios inventados. Carga los tuyos para '
                  'liquidar.',
              'Poner mis precios',
              onVerPrecios,
            ),
          if (c.sinPrecio.isNotEmpty)
            _aviso(
              'Falta el precio de ${c.sinPrecio.map(codigoBaremo).join(', ')}: no está sumado.',
              'Poner precio a ${codigoBaremo(c.sinPrecio.first)}',
              () => editarPrecio(
                context,
                clave: 'b:${c.sinPrecio.first}',
                nombre: nombreBaremo(c.sinPrecio.first),
                codigo: codigoBaremo(c.sinPrecio.first),
                precio: 0,
              ),
            ),
          if (viejas > 0)
            _aviso(
              viejas == 1
                  ? '1 boleta conserva el precio con el que se guardó.'
                  : '$viejas boletas conservan el precio con el que se '
                        'guardaron.',
              'Usar los precios de hoy',
              () => _actualizar(context),
            ),
          const SizedBox(height: 28),
          Text('Por técnico', style: estilo.titleMedium),
          const SizedBox(height: 6),
          if (c.tecnicos.isEmpty)
            const Text('Aparecerá cuando haya boletas en el lote.')
          else
            _tabla(
              context,
              const [
                'Técnico',
                'Empresa',
                'Efectivas',
                'No efectivas',
                'Total',
              ],
              [
                for (final p in c.tecnicos)
                  [
                    p.nombre.isEmpty
                        ? 'Sin técnico'
                        : ResumenCliente.sinGritar(p.nombre),
                    p.empresa,
                    '${p.efectivas}',
                    '${p.noEfectivas}',
                    soles(p.total),
                  ],
              ],
              numeros: const {2, 3, 4},
            ),
          const SizedBox(height: 28),
          Text('Lo cobrado y lo usado', style: estilo.titleMedium),
          const SizedBox(height: 2),
          Text(
            'Cada actividad cobrada debería tener su material. Si no cuadra, '
            'la diferencia queda marcada.',
            style: estilo.bodySmall,
          ),
          for (final t in tiposTrabajo)
            if (c.comparaciones.any(
              (x) =>
                  x.tipoTrabajo == t && (x.cobradas > 0 || x.conMaterial > 0),
            )) ...[
              const SizedBox(height: 14),
              Text(
                t == tiposTrabajo.first ? 'Mantenimiento ORM' : 'Deficiencias',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              _tabla(
                context,
                const ['Actividad', 'Cobradas', 'Con material', 'Diferencia'],
                [
                  for (final x in c.comparaciones)
                    if (x.tipoTrabajo == t)
                      [
                        _nombres[x.categoria]!,
                        '${x.cobradas}',
                        '${x.conMaterial}',
                        x.diferencia > 0
                            ? '+${x.diferencia}'
                            : '${x.diferencia}',
                      ],
                ],
                numeros: const {1, 2, 3},
                marcar: (f) => f.last != '0',
              ),
            ],
        ],
      );
    },
  );

  Widget _cifra(BuildContext context, String que, String cuanto, String nota) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(que),
          Text(
            cuanto,
            style: AppTheme.cifras.copyWith(
              fontSize: 30,
              fontWeight: FontWeight.w600,
              color: AppColors.tinta,
            ),
          ),
          Text(nota, style: Theme.of(context).textTheme.bodySmall),
        ],
      );

  Widget _aviso(String texto, String boton, VoidCallback onTap) => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    decoration: BoxDecoration(
      color: AppColors.crema,
      border: Border.all(color: AppColors.cremaBorde),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Text(texto),
        TextButton(onPressed: onTap, child: Text(boton)),
      ],
    ),
  );

  Widget _tabla(
    BuildContext context,
    List<String> titulos,
    List<List<String>> filas, {
    required Set<int> numeros,
    bool Function(List<String>)? marcar,
  }) {
    Widget celda(int i, Widget hijo) => Padding(
      padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 14, 9, 14, 9),
      child: Align(
        alignment: numeros.contains(i)
            ? Alignment.centerRight
            : Alignment.centerLeft,
        child: hijo,
      ),
    );
    const linea = BorderSide(color: AppColors.borde);
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: c.maxWidth < 860 ? c.maxWidth : 860,
          ),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: const TableBorder(horizontalInside: linea, bottom: linea),
            children: [
              TableRow(
                children: [
                  for (var i = 0; i < titulos.length; i++)
                    celda(
                      i,
                      Text(
                        titulos[i],
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
              for (final f in filas)
                TableRow(
                  children: [
                    for (var i = 0; i < f.length; i++)
                      celda(
                        i,
                        i == f.length - 1 && (marcar?.call(f) ?? false)
                            ? Etiqueta(f[i], aviso: true)
                            : Text(
                                f[i],
                                style: numeros.contains(i)
                                    ? AppTheme.cifras.copyWith(
                                        fontWeight: FontWeight.w600,
                                      )
                                    : null,
                              ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
