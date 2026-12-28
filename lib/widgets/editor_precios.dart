import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../models/catalogo.dart';
import '../services/catalogo_service.dart';
import '../services/importador_precios.dart';
import '../services/preferencias_service.dart';
import '../services/tarifas.dart';
import '../theme/app_theme.dart';
import 'piezas.dart';

/// Cambia el precio y el código de un baremo («b:…») o material («m:…»).
Future<void> editarPrecio(
  BuildContext context, {
  required String clave,
  required String nombre,
  required String codigo,
  required double precio,
}) => showDialog<void>(
  context: context,
  builder: (_) => _EditarPrecio(clave, nombre, codigo, precio),
);

class _EditarPrecio extends StatefulWidget {
  final String clave, nombre, codigo;
  final double precio;
  const _EditarPrecio(this.clave, this.nombre, this.codigo, this.precio);

  @override
  State<_EditarPrecio> createState() => _EditarPrecioState();
}

class _EditarPrecioState extends State<_EditarPrecio> {
  late final _precio = TextEditingController(
    text: widget.precio <= 0
        ? ''
        : widget.precio.toString().replaceFirst(RegExp(r'\.0$'), ''),
  );
  late final _codigo = TextEditingController(text: widget.codigo);
  String _error = '';

  @override
  void dispose() {
    _precio.dispose();
    _codigo.dispose();
    super.dispose();
  }

  void _guardar() {
    final escrito = _precio.text.trim().replaceAll(',', '.');
    final precio = escrito.isEmpty ? 0.0 : double.tryParse(escrito);
    final codigo = _codigo.text.trim().toUpperCase();
    if (precio == null || !precio.isFinite || precio < 0 || codigo.isEmpty) {
      setState(
        () => _error = codigo.isEmpty
            ? 'Escribe el código.'
            : 'El precio debe ser un número.',
      );
      return;
    }
    PreferenciasService.instancia.ponerPrecios(
      ajustes: {
        ...CatalogoService.ajustes,
        widget.clave: AjustePrecio(precio, codigo),
      },
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    scrollable: true,
    title: Text(widget.nombre),
    content: SizedBox(
      width: 380,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('precio'),
            controller: _precio,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Precio en soles',
              helperText: widget.clave.startsWith('b:')
                  ? 'Precio base, antes del factor K.'
                  : 'Por unidad o por metro.',
            ),
            onSubmitted: (_) => _guardar(),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('precio_codigo'),
            controller: _codigo,
            decoration: const InputDecoration(
              labelText: 'Código en tu empresa',
            ),
            onSubmitted: (_) => _guardar(),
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
      FilledButton(onPressed: _guardar, child: const Text('Guardar')),
    ],
  );
}

/// El precio al costado de cada baremo o material.
class PrecioLista extends StatelessWidget {
  final double precio;
  final bool deEjemplo;
  const PrecioLista(this.precio, {super.key, this.deEjemplo = false});

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        if (deEjemplo && precio > 0)
          TextSpan(
            text: 'de ejemplo  ',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        TextSpan(
          text: precio > 0 ? soles(precio) : 'Sin precio',
          style: AppTheme.cifras.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: precio > 0 ? AppColors.tinta : AppColors.tintaSuave,
          ),
        ),
      ],
    ),
  );
}

/// Cargar los precios desde Excel y el factor K.
class PanelPrecios extends StatefulWidget {
  const PanelPrecios({super.key});

  @override
  State<PanelPrecios> createState() => _PanelPreciosState();
}

class _PanelPreciosState extends State<PanelPrecios> {
  late final _k = TextEditingController(text: '${CatalogoService.factorK}');
  final _foco = FocusNode();
  bool _leyendo = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _foco.addListener(() {
      if (!_foco.hasFocus) _guardarK();
    });
  }

  @override
  void dispose() {
    _k.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _guardarK() {
    final k = double.tryParse(_k.text.trim().replaceAll(',', '.'));
    if (k == null || k <= 0 || k > 5) {
      setState(() => _error = 'El factor K es un número como 0.88.');
      return;
    }
    if (_error.isNotEmpty) setState(() => _error = '');
    if (k == CatalogoService.factorK) return;
    final volver = PreferenciasService.instancia.fotoDePrecios();
    PreferenciasService.instancia.ponerPrecios(factorK: k);
    avisar(context, 'Factor K: $k', deshacer: volver);
  }

  Future<void> _cargar() async {
    final archivo = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Excel', extensions: ['xlsx']),
      ],
    );
    if (archivo == null || !mounted) return;
    setState(() => _leyendo = true);
    final volver = PreferenciasService.instancia.fotoDePrecios();
    final r = await importarPrecios(archivo.path);
    if (!mounted) return;
    setState(() => _leyendo = false);
    avisar(
      context,
      r,
      deshacer: r.startsWith('Precios cargados') ? volver : null,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PreferenciasService.instancia,
    builder: (context, _) {
      if (!_foco.hasFocus && _error.isEmpty) {
        final k = '${CatalogoService.factorK}';
        if (_k.text != k) _k.text = k;
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Precios', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'El costo de cada baremo es su precio base por el factor K. Tus '
            'precios se quedan en esta computadora y no se ven en campo ni en '
            'la hoja del cliente.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 130 * MediaQuery.textScalerOf(context).scale(1),
                child: TextField(
                  key: const ValueKey('factor_k'),
                  controller: _k,
                  focusNode: _foco,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Factor K'),
                  onSubmitted: (_) => _guardarK(),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _leyendo ? null : _cargar,
                icon: const Icon(Icons.upload_file, size: 18),
                label: Text(
                  _leyendo ? 'Leyendo…' : 'Cargar precios desde Excel',
                ),
              ),
              Text(
                'Lee las hojas BAREMOS y MATRICULAS.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Etiqueta(_error, aviso: true),
            ),
        ],
      );
    },
  );
}
