import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../models/catalogo.dart';

import '../../services/catalogo_service.dart';
import '../../services/importador_excel.dart';
import '../../services/lote_service.dart';
import '../../services/preferencias_service.dart';
import '../../services/reglas_trabajo.dart';
import '../../theme/app_theme.dart';
import '../../widgets/editor_baremos.dart';
import '../../widgets/editor_materiales.dart';
import '../../widgets/editor_precios.dart';
import '../../widgets/personal_tecnico.dart';
import '../../widgets/piezas.dart';

/// Elige un Excel y carga órdenes y personal. Devuelve el resultado, o null
/// si se canceló.
Future<String?> elegirYCargarDatos() async {
  final archivo = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(label: 'Excel', extensions: ['xlsx']),
    ],
  );
  return archivo == null ? null : DatosOficina.instancia.importar(archivo.path);
}

/// Importa órdenes (hoja Órdenes) y personal (PERSONAL OPERATIVO) para que
/// el formulario se llene solo al escribir el suministro o el DNI.
class DatosOficinaScreen extends StatefulWidget {
  const DatosOficinaScreen({super.key});

  @override
  State<DatosOficinaScreen> createState() => _DatosOficinaScreenState();
}

class _DatosOficinaScreenState extends State<DatosOficinaScreen> {
  final datos = DatosOficina.instancia;
  String _mensaje = '';

  Future<void> _importar() async {
    setState(() => _mensaje = '');
    final r = await elegirYCargarDatos();
    if (r != null && mounted) setState(() => _mensaje = r);
  }

  void _quitarMaterial(MaterialCatalogo m) {
    final usado = LoteService.instancia.boletas.any(
      (b) => (b.trabajo.materiales[m.matricula] ?? 0) > 0,
    );
    if (usado) {
      avisar(context, '${m.nombre} está en una boleta guardada: se queda.');
      return;
    }
    PreferenciasService.instancia.quitarMaterial(m.matricula);
    avisar(
      context,
      '${m.nombre} quitado de la lista',
      deshacer: () => PreferenciasService.instancia.agregarMaterial(m),
    );
  }

  void _quitarBaremo(BaremoCatalogo b) {
    final usado = LoteService.instancia.boletas.any(
      (x) => x.trabajo.baremosExtra.contains(b.codigo),
    );
    if (usado) {
      avisar(context, '${b.codigo} está en una boleta guardada: se queda.');
      return;
    }
    PreferenciasService.instancia.quitarBaremo(b.codigo);
    avisar(
      context,
      'Baremo ${b.codigo} quitado',
      deshacer: () => PreferenciasService.instancia.agregarBaremo(b),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([datos, PreferenciasService.instancia]),
    builder: (context, _) {
      final materiales = CatalogoService.obtenerMateriales();
      final baremos = CatalogoService.obtenerBaremos();
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        children: [
          Text(
            'Datos de oficina',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Con las órdenes cargadas, al escribir el suministro se llenan '
            'orden, cliente, dirección, distrito y medidor. Con el personal, '
            'eliges al técnico de una lista o escribes su DNI.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          datos.ordenes.isEmpty && datos.personal.isEmpty
                              ? 'Sin datos cargados'
                              : '${datos.ordenes.length} órdenes · '
                                    '${datos.personal.length} personas',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          datos.cargando
                              ? 'Leyendo el Excel… con archivos grandes '
                                    'puede tardar uno o dos minutos.'
                              : datos.archivo.isEmpty
                              ? 'Elige el Excel de la liquidación que '
                                    'tiene la hoja «Órdenes».'
                              : 'Desde: ${datos.archivo}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (_mensaje.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            _mensaje,
                            style: const TextStyle(color: AppColors.petroleo),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (datos.cargando)
                    const Padding(
                      padding: EdgeInsets.only(right: 16),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: datos.cargando ? null : _importar,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Cargar Excel'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Se quedan solo en esta computadora. Hasta '
            '${DatosOficina.maximoParaRecordar} órdenes se recuerdan al '
            'cerrar; un listado más grande se olvida, para no dejar guardado '
            'el padrón completo. El Excel original no se modifica.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          const PanelPrecios(),
          const SizedBox(height: 28),
          const ListaPersonal(),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                'Catálogo de materiales (${materiales.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              OutlinedButton.icon(
                onPressed: () => crearMaterial(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Crear material'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final m in materiales)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    title: Text(m.nombre),
                    subtitle: Text('${m.codigoOficial} · ${m.descripcion}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PrecioLista(
                          m.precioUnitario,
                          deEjemplo:
                              !CatalogoService.esPropio(m.matricula) &&
                              !CatalogoService.ajustes.containsKey(
                                'm:${m.matricula}',
                              ),
                        ),
                        const SizedBox(width: 6),
                        TextButton(
                          key: ValueKey('cambiar_${m.matricula}'),
                          onPressed: () => editarPrecio(
                            context,
                            clave: 'm:${m.matricula}',
                            nombre: m.nombre,
                            codigo: m.codigoOficial,
                            precio: m.precioUnitario,
                          ),
                          child: const Text('Cambiar'),
                        ),
                        if (CatalogoService.esPropio(m.matricula))
                          TextButton(
                            onPressed: () => _quitarMaterial(m),
                            child: const Text('Quitar'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                'Baremos (${baremos.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              OutlinedButton.icon(
                onPressed: () => editarBaremo(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Crear baremo'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final b in baremos)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Text(
                      b.codigoOficial,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    title: Text(b.actividad),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PrecioLista(
                          b.precio,
                          deEjemplo: CatalogoService.esDeEjemplo(b),
                        ),
                        const SizedBox(width: 6),
                        TextButton(
                          key: ValueKey('cambiar_${b.codigo}'),
                          onPressed: () =>
                              CatalogoService.esBaremoPropio(b.codigo)
                              ? editarBaremo(context, actual: b)
                              : editarPrecio(
                                  context,
                                  clave: 'b:${b.codigo}',
                                  nombre: nombreBaremo(b.codigo),
                                  codigo: b.codigoOficial,
                                  precio: b.precio,
                                ),
                          child: const Text('Cambiar'),
                        ),
                        if (CatalogoService.esBaremoPropio(b.codigo))
                          TextButton(
                            onPressed: () => _quitarBaremo(b),
                            child: const Text('Quitar'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
