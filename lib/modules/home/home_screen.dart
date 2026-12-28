import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/documento.dart';
import '../../services/document_loader.dart';
import '../../services/document_manager.dart';
import '../../services/ejemplos_service.dart';
import '../../services/importador_excel.dart';
import '../../services/lote_service.dart';
import '../../services/plantilla_service.dart';
import '../../services/preferencias_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/inspection_form_widget.dart';
import '../../widgets/logo_precinto.dart';
import '../../widgets/piezas.dart';
import '../../widgets/visor_boleta.dart';
import '../acerca/acerca_de.dart';
import '../campo/campo_screen.dart';
import '../campo/nueva_boleta_screen.dart';
import '../datos/datos_oficina_screen.dart';
import '../lote/lote_screen.dart';
import '../produccion/produccion_screen.dart';
import '../resumen/resumen_cliente_screen.dart';

class HomeScreen extends StatefulWidget {
  /// Carpeta de boletas que se abre al iniciar (se usa en las pruebas).
  final String? carpetaInicial;

  const HomeScreen({super.key, this.carpetaInicial});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String carpetaSeleccionada = "";
  final documentManager = DocumentManager();
  final _formKey = GlobalKey<InspectionFormWidgetState>();
  final _visorKey = GlobalKey<VisorBoletaState>();
  final _campoActivo = ValueNotifier('');
  final _lote = LoteService.instancia;
  final _prefs = PreferenciasService.instancia;
  final _ejemplos = EjemplosService.instancia;

  /// 0, 1, 2 y 5 son de oficina; 3 y 4, de campo.
  int _seccion = 0;

  /// La carpeta real que estaba abierta antes de entrar a los ejemplos.
  String _carpetaAntes = '';

  /// La boleta que se está corrigiendo, si hay una.
  BoletaDigitada? _corrigiendo;

  bool get _enCampo => _seccion == 3 || _seccion == 4;

  @override
  void initState() {
    super.initState();
    _lote.addListener(_marcarDigitadas);
    _lote.cargar();
    _prefs.cargar().then((_) {
      if (mounted && _prefs.modo == 'campo') setState(() => _seccion = 3);
    });
    if (_prefs.modo == 'campo') _seccion = 3;
    if (DatosOficina.instancia.ordenes.isEmpty &&
        DatosOficina.instancia.personal.isEmpty) {
      DatosOficina.instancia.cargar();
    }
    if (_ejemplos.activos && _ejemplos.carpetaEscaneos.isNotEmpty) {
      _cargarCarpeta(_ejemplos.carpetaEscaneos);
    }
    HardwareKeyboard.instance.addHandler(_atajosVisor);
    final inicial = widget.carpetaInicial;
    if (inicial != null) _cargarCarpeta(inicial);
  }

  void _cargarCarpeta(String ruta) {
    final documentos = DocumentLoader.cargarDesdeCarpeta(ruta)
      ..sort((a, b) => a.nombre.compareTo(b.nombre));
    setState(() {
      carpetaSeleccionada = ruta;
      documentManager.limpiar();
      documentManager.agregarDocumentos(documentos);
      _corrigiendo = null;
      _estados();
      _irAPendiente();
    });
  }

  /// Una boleta escaneada está digitada si su archivo ya está en el lote. Así
  /// se ve bien al volver a abrir la carpeta, al deshacer y al quitar.
  void _estados() {
    final listas = {
      for (final b in _lote.boletas) b.documento,
      ..._lote.documentosCerrados,
    };
    for (final d in documentManager.documentos) {
      d.estado = listas.contains(d.nombre)
          ? EstadoDocumento.digitado
          : EstadoDocumento.pendiente;
    }
  }

  void _marcarDigitadas() {
    if (mounted) setState(_estados);
  }

  /// Va a la siguiente sin digitar, desde donde está y dando la vuelta.
  void _irAPendiente() {
    final docs = documentManager.documentos;
    for (var k = 0; k < docs.length; k++) {
      final i = (documentManager.indiceActual + k) % docs.length;
      if (docs[i].estado == EstadoDocumento.pendiente) {
        documentManager.indiceActual = i;
        return;
      }
    }
  }

  /// Ctrl + AvPág / RePág cambian de boleta escaneada (solo en Digitar).
  bool _atajosVisor(KeyEvent e) {
    if (e is! KeyDownEvent || _seccion != 0 || !mounted) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (!HardwareKeyboard.instance.isControlPressed) return false;
    if (e.logicalKey == LogicalKeyboardKey.pageDown) {
      _irA(documentManager.indiceActual + 1);
      return true;
    }
    if (e.logicalKey == LogicalKeyboardKey.pageUp) {
      _irA(documentManager.indiceActual - 1);
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_atajosVisor);
    _lote.removeListener(_marcarDigitadas);
    _campoActivo.dispose();
    super.dispose();
  }

  Future<void> seleccionarCarpeta() async {
    final ruta = await getDirectoryPath();
    if (ruta == null) return;
    _cargarCarpeta(ruta);
  }

  void _irA(int i) {
    if (documentManager.totalDocumentos == 0) return;
    setState(() {
      documentManager.indiceActual = i.clamp(
        0,
        documentManager.totalDocumentos - 1,
      );
    });
  }

  void _alGuardar() => setState(() {
    _estados();
    _irAPendiente();
  });

  /// Al corregir, el papel de la izquierda debe ser el de esa boleta.
  void _alEditar(BoletaDigitada? b) => setState(() {
    _corrigiendo = b;
    if (b == null) return;
    final i = documentManager.documentos.indexWhere(
      (d) => d.nombre == b.documento,
    );
    if (i >= 0) {
      documentManager.indiceActual = i;
      _corrigiendo = null;
    }
  });

  void _cambiarModo(String modo) {
    if ((modo == 'campo') == _enCampo) return;
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    setState(() => _seccion = modo == 'campo' ? 3 : 0);
    _prefs.cambiar(modo: modo);
  }

  Future<void> _verEjemplos() async {
    if (_formKey.currentState?.tieneDatos ?? false) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Tienes una boleta sin guardar'),
          content: const Text(
            'Al abrir los ejemplos se borra lo que está escrito en el '
            'formulario. Tu lote guardado no se toca.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Abrir ejemplos'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Volver'),
            ),
          ],
        ),
      );
      if (seguir != true || !mounted) return;
    }
    if (!_ejemplos.activos) _carpetaAntes = carpetaSeleccionada;
    try {
      await _ejemplos.entrar();
      BorradorCampo.borrar();
    } catch (e) {
      if (mounted) avisar(context, 'No se abrieron los ejemplos: $e');
      return;
    }
    if (!mounted) return;
    _formKey.currentState?.empezarDeNuevo();
    _cargarCarpeta(_ejemplos.carpetaEscaneos);
  }

  Future<void> _salirEjemplos() async {
    final modo = _prefs.modo;
    await _ejemplos.salir();
    await _prefs.cambiar(modo: modo);
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    _formKey.currentState?.empezarDeNuevo();
    if (_carpetaAntes.isNotEmpty) {
      _cargarCarpeta(_carpetaAntes);
    } else {
      setState(() {
        carpetaSeleccionada = '';
        documentManager.limpiar();
      });
    }
  }

  Future<void> _cargarOrdenes() async {
    final r = await elegirYCargarDatos();
    if (r != null && mounted) avisar(context, r);
  }

  void _editarDesdeLote(BoletaDigitada b) {
    setState(() => _seccion = 0);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _formKey.currentState?.cargarBoleta(b),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _barra(context),
          const Divider(),
          if (_ejemplos.activos) _avisoEjemplos(),
          Expanded(
            child: IndexedStack(
              index: _seccion,
              sizing: StackFit.expand,
              children: [
                _ancho(_digitar(context)),
                _ancho(LoteScreen(onEditar: _editarDesdeLote)),
                const DatosOficinaScreen(),
                OrdenesScreen(onCargar: _cargarOrdenes),
                const MiTrabajoScreen(),
                ProduccionScreen(
                  onVerPrecios: () => setState(() => _seccion = 2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// La oficina necesita el papel y el formulario a la vez: en una ventana
  /// muy angosta se desliza de lado en vez de encimarse.
  Widget _ancho(Widget hijo) => LayoutBuilder(
    builder: (context, c) {
      final minimo = 900.0 * MediaQuery.textScalerOf(context).scale(1);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: c.maxWidth >= minimo
            ? const NeverScrollableScrollPhysics()
            : null,
        child: SizedBox(
          width: c.maxWidth < minimo ? minimo : c.maxWidth,
          height: c.maxHeight,
          child: hijo,
        ),
      );
    },
  );

  Widget _barra(BuildContext context) {
    final total = documentManager.totalDocumentos;
    final listas = documentManager.documentos
        .where((d) => d.estado != EstadoDocumento.pendiente)
        .length;
    final marca = [
      const LogoPrecinto(),
      const SizedBox(width: 8),
      Text(
        'Precinto',
        style: Theme.of(context).textTheme.titleLarge!.copyWith(fontSize: 21),
      ),
      const SizedBox(width: 18),
    ];
    final pestanas = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ListenableBuilder(
        listenable: _lote,
        builder: (_, _) {
          String con(String t, int n) => n == 0 ? t : '$t ($n)';
          return Row(
            children: _enCampo
                ? [
                    _pestana(3, 'Mis órdenes'),
                    _pestana(4, con('Mi trabajo', _lote.deCampo.length)),
                  ]
                : [
                    _pestana(0, 'Digitar'),
                    _pestana(1, con('Lote del día', _lote.deOficina.length)),
                    _pestana(5, 'Producción'),
                    _pestana(2, 'Datos de oficina'),
                  ],
          );
        },
      ),
    );
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LayoutBuilder(
        builder: (context, c) {
          final letra = MediaQuery.textScalerOf(context).scale(1);
          // En una ventana angosta, las pestañas van en su propia fila
          final angosta = c.maxWidth < 960 * letra;
          final avance = _seccion == 0 && total > 0
              ? [
                  Text('$listas de $total digitadas'),
                  const SizedBox(width: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SizedBox(
                      width: 90,
                      child: LinearProgressIndicator(
                        value: listas / total,
                        minHeight: 6,
                        color: AppColors.petroleo,
                        backgroundColor: AppColors.celeste,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ]
              : const <Widget>[];
          if (!angosta) {
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(
                children: [
                  ...marca,
                  _interruptor(),
                  const SizedBox(width: 14),
                  Expanded(child: pestanas),
                  ...avance,
                  _opciones(),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 6,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: marca),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _interruptor(),
                      const SizedBox(width: 4),
                      _opciones(),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: pestanas),
                  if (c.maxWidth > 640 * letra) ...avance,
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// Campo y oficina son trabajos distintos: cada uno ve solo lo suyo.
  Widget _interruptor() => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: AppColors.crema,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.cremaBorde),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (id, t) in const [
          ('campo', 'Campo'),
          ('oficina', 'Oficina'),
        ])
          Semantics(
            selected: (id == 'campo') == _enCampo,
            button: true,
            child: Material(
              color: (id == 'campo') == _enCampo
                  ? AppColors.petroleo
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              child: InkWell(
                key: ValueKey('modo_$id'),
                borderRadius: BorderRadius.circular(6),
                onTap: () => _cambiarModo(id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Text(
                    t,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: (id == 'campo') == _enCampo
                          ? Colors.white
                          : AppColors.tinta,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _avisoEjemplos() => Container(
    decoration: const BoxDecoration(
      color: AppColors.crema,
      border: Border(bottom: BorderSide(color: AppColors.cremaBorde)),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'Datos de ejemplo, inventados. Tus boletas están aparte.',
          ),
        ),
        const SizedBox(width: 12),
        TextButton(onPressed: _salirEjemplos, child: const Text('Salir')),
      ],
    ),
  );

  Widget _pestana(int i, String texto) {
    final activa = _seccion == i;
    return Semantics(
      selected: activa,
      child: InkWell(
        onTap: () => setState(() => _seccion = i),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 3,
                color: activa ? AppColors.petroleo : Colors.transparent,
              ),
            ),
          ),
          child: Text(
            texto,
            style: TextStyle(
              fontWeight: activa ? FontWeight.w600 : FontWeight.w400,
              color: activa ? AppColors.tinta : AppColors.tintaSuave,
            ),
          ),
        ),
      ),
    );
  }

  Widget _opciones() {
    return MenuAnchor(
      menuChildren: [
        if (_seccion == 0) ..._opcionesDigitar(_prefs),
        if (_enCampo) ...[
          MenuItemButton(
            onPressed: () => QuienEres.abrir(context),
            child: const Text('Tus datos y tu firma'),
          ),
          MenuItemButton(
            onPressed: _cargarOrdenes,
            child: const Text('Cargar órdenes desde Excel'),
          ),
          const Divider(),
        ],
        MenuItemButton(
          onPressed: _verEjemplos,
          child: Text(
            _ejemplos.activos
                ? 'Empezar los ejemplos de nuevo'
                : 'Ver con datos de ejemplo',
          ),
        ),
        MenuItemButton(
          onPressed: () => AcercaDe.abrir(context),
          child: const Text('Acerca de Precinto'),
        ),
      ],
      builder: (_, control, _) => TextButton(
        onPressed: () => control.isOpen ? control.close() : control.open(),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [Text('Opciones'), Icon(Icons.expand_more, size: 18)],
        ),
      ),
    );
  }

  /// Opciones que solo tienen sentido mientras se digita.
  List<Widget> _opcionesDigitar(PreferenciasService prefs) => [
    for (final p in PlantillaService.obtenerPlantillas())
      MenuItemButton(
        leadingIcon: Icon(
          _formKey.currentState?.plantillaActual.id == p.id
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked,
          size: 18,
        ),
        onPressed: () =>
            setState(() => _formKey.currentState?.cambiarPlantilla(p.id)),
        child: Text(p.nombre),
      ),
    const Divider(),
    ListenableBuilder(
      listenable: prefs,
      builder: (_, _) => CheckboxMenuButton(
        value: prefs.iluminar,
        onChanged: (v) => prefs.cambiar(iluminar: v),
        child: const Text('Iluminar el dato en el papel'),
      ),
    ),
    MenuItemButton(
      onPressed: documentManager.totalDocumentos == 0
          ? null
          : () => _visorKey.currentState?.empezarAjuste(),
      child: const Text('Ajustar el recuadro del formato'),
    ),
    const Divider(),
    MenuItemButton(
      onPressed: () => _formKey.currentState?.abrirPreferencias(),
      child: const Text('Preferencias de digitación'),
    ),
    MenuItemButton(
      onPressed: () => _formKey.currentState?.abrirMapeoExcel(),
      child: const Text('Configurar Excel'),
    ),
    const Divider(),
  ];

  Widget _digitar(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final letra = MediaQuery.textScalerOf(context).scale(1);
      final panel = (560 * (1 + (letra - 1) * .5)).clamp(0.0, c.maxWidth * .56);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _visor(context)),
          const VerticalDivider(width: 1, color: AppColors.borde),
          SizedBox(
            width: panel,
            child: InspectionFormWidget(
              key: _formKey,
              documentoActual: documentManager.documentoActual?.nombre ?? '',
              onGuardado: _alGuardar,
              onEdicion: _alEditar,
              activo: _seccion == 0,
              campoActivo: _campoActivo,
            ),
          ),
        ],
      );
    },
  );

  /// En lugar del escaneo, cuando la boleta que se corrige no tiene uno aquí.
  Widget _sinEscaneo(BuildContext context, BoletaDigitada b) => ColoredBox(
    color: AppColors.mesa,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            children: [
              const LogoPrecinto(alto: 56, color: AppColors.celesteBorde),
              const SizedBox(height: 14),
              Text(
                'Corrigiendo la boleta ${b.campos['boleta']}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                b.deCampo
                    ? 'Se hizo en campo, por eso no tiene escaneo. Si cambias '
                          'un dato, la firma dejará de mostrarse en la hoja '
                          'del cliente.'
                    : 'Su escaneo (${b.documento.isEmpty ? 'sin nombre' : b.documento}) '
                          'no está en la carpeta abierta.',
                textAlign: TextAlign.center,
              ),
              if (b.nota.isNotEmpty) ...[
                const SizedBox(height: 12),
                Etiqueta('El técnico avisa: ${b.nota}', aviso: true),
              ],
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => ResumenClienteScreen.abrir(context, [b]),
                child: const Text('Ver lo que recibió el cliente'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _visor(BuildContext context) {
    final corrige = _corrigiendo;
    if (corrige != null) return _sinEscaneo(context, corrige);
    final doc = documentManager.documentoActual;
    final total = documentManager.totalDocumentos;
    final i = documentManager.indiceActual;
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: carpetaSeleccionada,
                  child: Text(
                    doc?.nombre ?? 'Sin boletas abiertas',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              if (doc != null) ...[
                if (doc.estado != EstadoDocumento.pendiente)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Etiqueta('Digitada'),
                  ),
                IconButton(
                  tooltip: 'Alejar',
                  onPressed: () => _visorKey.currentState?.acercar(1 / 1.25),
                  icon: const Icon(Icons.remove),
                ),
                IconButton(
                  tooltip: 'Acercar',
                  onPressed: () => _visorKey.currentState?.acercar(1.25),
                  icon: const Icon(Icons.add),
                ),
                IconButton(
                  tooltip: 'Ajustar al ancho',
                  onPressed: () => _visorKey.currentState?.encajar(),
                  icon: const Icon(Icons.fit_screen_outlined, size: 20),
                ),
                IconButton(
                  tooltip: 'Primera',
                  onPressed: i == 0 ? null : () => _irA(0),
                  icon: const Icon(Icons.first_page),
                ),
                IconButton(
                  tooltip: 'Anterior (Ctrl + RePág)',
                  onPressed: i == 0 ? null : () => _irA(i - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('${i + 1} / $total', style: AppTheme.cifras),
                IconButton(
                  tooltip: 'Siguiente (Ctrl + AvPág)',
                  onPressed: i >= total - 1 ? null : () => _irA(i + 1),
                  icon: const Icon(Icons.chevron_right),
                ),
                IconButton(
                  tooltip: 'Última',
                  onPressed: i >= total - 1 ? null : () => _irA(total - 1),
                  icon: const Icon(Icons.last_page),
                ),
              ],
              TextButton(
                onPressed: seleccionarCarpeta,
                child: const Text('Carpeta'),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: ColoredBox(
            color: AppColors.mesa,
            child: ClipRect(
              child: VisorBoleta(
                key: _visorKey,
                documento: doc,
                campoActivo: _campoActivo,
                onElegirCarpeta: seleccionarCarpeta,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
