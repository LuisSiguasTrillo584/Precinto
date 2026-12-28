import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/catalogo.dart';
import '../models/plantilla_formulario.dart';
import '../services/catalogo_service.dart';
import '../services/plantilla_service.dart';
import '../services/preferencias_service.dart';
import '../modules/settings/template_excel_mapping_screen.dart';
import '../services/importador_excel.dart';
import '../services/lote_service.dart';
import '../services/reglas_trabajo.dart';
import '../services/resumen_cliente.dart';
import '../services/tarifas.dart';
import '../modules/resumen/resumen_cliente_screen.dart';
import 'personal_tecnico.dart';
import 'piezas.dart';
import 'trabajo_realizado_panel.dart';

part 'inspeccion_vista.dart';

class InspectionFormWidget extends StatefulWidget {
  /// Nombre del documento escaneado que se está digitando.
  final String documentoActual;

  /// Se llama después de guardar una boleta en el lote.
  final VoidCallback? onGuardado;

  /// Avisa qué boleta se está corrigiendo (null al terminar), para mostrar
  /// su escaneo y no el de otra.
  final ValueChanged<BoletaDigitada?>? onEdicion;

  /// Avisa qué dato se está escribiendo, para iluminarlo en el papel.
  final ValueNotifier<String>? campoActivo;

  /// Los atajos de teclado solo funcionan cuando está a la vista.
  final bool activo;

  const InspectionFormWidget({
    super.key,
    this.documentoActual = '',
    this.onGuardado,
    this.onEdicion,
    this.activo = true,
    this.campoActivo,
  });

  @override
  State<InspectionFormWidget> createState() => InspectionFormWidgetState();
}

class InspectionFormWidgetState extends State<InspectionFormWidget> {
  final List<PlantillaFormularioConfig> plantillas =
      PlantillaService.obtenerPlantillas();

  List<MaterialCatalogo> get materialesCatalogo =>
      CatalogoService.obtenerMateriales();

  late PlantillaFormularioConfig plantillaActual;

  final Map<String, TextEditingController> _controllers = {};
  final Map<String, TextEditingController> _cantidadMaterialControllers = {};

  final Map<String, dynamic> _valores = {};
  final Map<String, bool> _bloqueados = {};
  final Map<String, bool> _cantidadesBloqueadas = {};
  final Map<String, bool> _candadoVisiblePorCampo = {};

  final Map<String, FocusNode> _focusNodes = {};
  final List<String> _ordenFocos = [];

  final List<MaterialCatalogo> _materialesSeleccionados = [];

  TextEditingController? _materialBusquedaController;

  String _proyectoActual = "DEFICIENCIAS";
  int _columnasChecklist = 3;

  bool _enterAvanza = true;
  bool _flechaAbajoAvanza = true;
  bool _mostrarCandadoCantidad = true;
  bool _mostrarMaterialesClasico = false;

  TrabajoRealizado _trabajo = TrabajoRealizado();
  String? _editandoId;
  String _documentoEditando = '';

  /// La boleta tal como estaba antes de corregirla (quién la hizo, firmas).
  BoletaDigitada? _original;

  /// Última observación escrita por la app. Si el texto sigue igual al
  /// guardar, se vuelve a escribir con los datos actuales; si la persona la
  /// cambió a mano, se respeta.
  String _ultimaObsAuto = '';

  /// Partes abiertas de la vista de inspección.
  bool _ordenAbierta = true;
  bool _verTodoMedidor = false;
  final Set<String> _abiertos = {};

  /// Datos que llenó la orden de trabajo (Enter los salta).
  final Set<String> _deOrden = {};

  void _cambiar(VoidCallback f) => setState(f);

  bool get _esInspeccion => plantillaActual.id == "inspeccion_electrica";

  /// Datos de la orden que no se ven en el formulario (TDC, SED).
  final Map<String, String> _extra = {};

  @override
  void initState() {
    super.initState();
    plantillaActual = plantillas.first;
    _registrarCandadosDePlantilla(plantillaActual);
    HardwareKeyboard.instance.addHandler(_atajos);
    PreferenciasService.instancia.cargar().then((_) {
      if (mounted) setState(_ponerDistritoFijo);
    });
  }

  /// El distrito con candado se recuerda aunque se cierre el programa.
  void _ponerDistritoFijo() {
    final d = PreferenciasService.instancia.distritoFijo;
    if (d.isEmpty || !_esInspeccion || _editandoId != null) return;
    if (_texto('distrito').isEmpty) _controller('distrito').text = d;
    _bloqueados['distrito'] = true;
  }

  void _recordarDistrito() {
    final d = _estaBloqueado('distrito') ? _texto('distrito') : '';
    final p = PreferenciasService.instancia;
    if (d != p.distritoFijo) p.cambiar(distritoFijo: d);
  }

  /// Atajos de teclado. Funcionan aunque el foco no esté en un campo
  /// (por ejemplo, después de hacer clic en un botón), pero solo en la
  /// pantalla Digitar y sin ventanas abiertas encima.
  bool _atajos(KeyEvent e) {
    if (e is! KeyDownEvent || !mounted || !widget.activo) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    final teclado = HardwareKeyboard.instance;
    if (!teclado.isControlPressed || teclado.isAltPressed) return false;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.keyS) {
      guardarEnLote();
      return true;
    }
    if (k == LogicalKeyboardKey.keyO) {
      _escribirObservacion();
      return true;
    }
    if (k == LogicalKeyboardKey.keyP) {
      verResumen();
      return true;
    }
    if (k == LogicalKeyboardKey.keyL) {
      for (final n in _focusNodes.entries) {
        if (n.value.hasFocus) _alternarBloqueo(n.key);
      }
      return true;
    }
    for (final a in actividades) {
      final digito = LogicalKeyboardKey(0x00000000030 + a.tecla);
      final numpad = LogicalKeyboardKey(0x00200000030 + a.tecla);
      if (k == digito || k == numpad) {
        _alternarActividad(a.id);
        return true;
      }
    }
    return false;
  }

  void _registrarCandadosDePlantilla(PlantillaFormularioConfig plantilla) {
    for (final seccion in plantilla.secciones) {
      if (seccion.tipo == PlantillaSeccionTipo.normal) {
        for (final campo in seccion.campos) {
          _candadoVisiblePorCampo.putIfAbsent(campo.id, () => true);
        }
      }

      if (seccion.tipo == PlantillaSeccionTipo.tablaDoble) {
        for (final fila in seccion.filasTabla) {
          _candadoVisiblePorCampo.putIfAbsent(fila.encontradoId, () => true);

          _candadoVisiblePorCampo.putIfAbsent(fila.instaladoId, () => true);
        }
      }
    }
  }

  TextEditingController _controller(String id) {
    if (!_controllers.containsKey(id)) {
      _controllers[id] = TextEditingController();
    }

    return _controllers[id]!;
  }

  TextEditingController _cantidadController(String materialId) {
    if (!_cantidadMaterialControllers.containsKey(materialId)) {
      _cantidadMaterialControllers[materialId] = TextEditingController(
        text: "1.00",
      );
    }

    return _cantidadMaterialControllers[materialId]!;
  }

  FocusNode _focusNode(String id) {
    if (!_focusNodes.containsKey(id)) {
      final nodo = FocusNode();
      nodo.addListener(() {
        if (nodo.hasFocus) {
          widget.campoActivo?.value = id;
          return;
        }
        // "nd" es una forma rápida de escribir "n.d."
        final c = _controllers[id];
        if (c != null && c.text.trim().toLowerCase() == 'nd') c.text = nd;
        if (id == 'suministro') _cargarOrden();
        if (id == 'tecnico_dni') _cargarTecnico();
      });
      _focusNodes[id] = nodo;
    }

    if (!_ordenFocos.contains(id)) {
      _ordenFocos.add(id);
    }

    return _focusNodes[id]!;
  }

  void _eliminarFocus(String id) {
    _focusNodes[id]?.dispose();
    _focusNodes.remove(id);
    _ordenFocos.remove(id);
  }

  void _alPresionarEnter(String id) {
    if (id == 'suministro') _cargarOrden();
    if (id == 'tecnico_dni') _cargarTecnico();
    if (_enterAvanza) _moverAlSiguienteCampo(id);
  }

  /// Lleva el cursor a un dato y abre la parte donde está, si hace falta.
  void _enfocar(String id) {
    setState(() {
      if (_idsOrden.contains(id)) _ordenAbierta = true;
      for (final g in _idsGrupo.entries) {
        if (g.value.contains(id)) _abiertos.add(g.key);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nodo = _focusNodes[id];
      nodo?.requestFocus();
      final c = nodo?.context;
      if (c != null) {
        Scrollable.ensureVisible(
          c,
          alignment: .4,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
        );
      }
    });
  }

  void _moverAlSiguienteCampo(String idActual) {
    if (_esInspeccion) {
      final orden = _ordenLogico();
      for (var i = orden.indexOf(idActual) + 1; i < orden.length; i++) {
        final id = orden[i];
        if (_deOrden.contains(id) && _texto(id).isNotEmpty) continue;
        if (_estaBloqueado(id) && _texto(id).isNotEmpty) continue;
        // Al pasar al medidor, los datos de la orden se pliegan
        if (_idsOrden.contains(idActual) &&
            !_idsOrden.contains(id) &&
            _ordenCompleta) {
          setState(() => _ordenAbierta = false);
        }
        _enfocar(id);
        return;
      }
      return;
    }

    final indiceActual = _ordenFocos.indexOf(idActual);

    if (indiceActual == -1) return;

    for (int i = indiceActual + 1; i < _ordenFocos.length; i++) {
      final siguienteId = _ordenFocos[i];
      final siguienteFocus = _focusNodes[siguienteId];

      if (siguienteFocus != null) {
        FocusScope.of(context).requestFocus(siguienteFocus);
        return;
      }
    }
  }

  Widget _conAtajosDeCampo({required String idCampo, required Widget child}) {
    return Focus(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }

        if (_flechaAbajoAvanza &&
            event.logicalKey == LogicalKeyboardKey.arrowDown) {
          _moverAlSiguienteCampo(idCampo);
          return KeyEventResult.handled;
        }

        return KeyEventResult.ignored;
      },
      child: child,
    );
  }

  Widget _textFieldConAtajos({
    required String idCampo,
    required TextEditingController controller,
    required InputDecoration decoration,
    TextInputType? keyboardType,
    int maxLines = 1,
    bool enterAvanza = true,
  }) {
    return _conAtajosDeCampo(
      idCampo: idCampo,
      child: TextField(
        controller: controller,
        focusNode: _focusNode(idCampo),
        keyboardType: keyboardType,
        maxLines: maxLines,
        textInputAction: enterAvanza
            ? TextInputAction.next
            : TextInputAction.newline,
        onSubmitted: (_) {
          if (idCampo == 'suministro') _cargarOrden();
          if (idCampo == 'tecnico_dni') _cargarTecnico();
          if (_enterAvanza && enterAvanza) {
            _moverAlSiguienteCampo(idCampo);
          }
        },
        decoration: decoration,
      ),
    );
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_atajos);
    for (final controller in _controllers.values) {
      controller.dispose();
    }

    for (final controller in _cantidadMaterialControllers.values) {
      controller.dispose();
    }

    for (final focusNode in _focusNodes.values) {
      focusNode.dispose();
    }

    super.dispose();
  }

  bool _campoPermiteCandado(String id) {
    return _candadoVisiblePorCampo[id] ?? true;
  }

  bool _estaBloqueado(String id) {
    return _campoPermiteCandado(id) && _bloqueados[id] == true;
  }

  void _alternarBloqueo(String id) {
    if (!_campoPermiteCandado(id)) return;

    setState(() {
      _bloqueados[id] = !_estaBloqueado(id);
    });
    if (id == 'distrito') _recordarDistrito();
  }

  bool _cantidadEstaBloqueada(String materialId) {
    return _mostrarCandadoCantidad && _cantidadesBloqueadas[materialId] == true;
  }

  void _alternarBloqueoCantidad(String materialId) {
    if (!_mostrarCandadoCantidad) return;

    setState(() {
      _cantidadesBloqueadas[materialId] = !_cantidadEstaBloqueada(materialId);
    });
  }

  void cambiarPlantilla(String? plantillaId) {
    if (plantillaId == null) return;

    final nuevaPlantilla = plantillas.firstWhere(
      (plantilla) => plantilla.id == plantillaId,
    );

    setState(() {
      for (final controller in _controllers.values) {
        controller.dispose();
      }

      for (final controller in _cantidadMaterialControllers.values) {
        controller.dispose();
      }

      for (final focusNode in _focusNodes.values) {
        focusNode.dispose();
      }

      _controllers.clear();
      _cantidadMaterialControllers.clear();
      _focusNodes.clear();
      _ordenFocos.clear();

      _valores.clear();
      _bloqueados.clear();
      _cantidadesBloqueadas.clear();
      _materialesSeleccionados.clear();
      _candadoVisiblePorCampo.clear();

      plantillaActual = nuevaPlantilla;

      _registrarCandadosDePlantilla(plantillaActual);
    });
  }

  void _limpiarFormulario() {
    setState(() {
      for (final entry in _controllers.entries) {
        if (!_estaBloqueado(entry.key)) {
          entry.value.clear();
        }
      }

      _valores.removeWhere((key, value) => !_estaBloqueado(key));

      _trabajo = TrabajoRealizado();
      _extra.clear();
      _deOrden.clear();
      _abiertos.clear();
      _ordenAbierta = true;
      _verTodoMedidor = false;
      _editandoId = null;
      _original = null;
      _documentoEditando = '';
      _ultimaObsAuto = '';

      _materialesSeleccionados.clear();

      final cantidadesParaEliminar = <String>[];

      for (final entry in _cantidadMaterialControllers.entries) {
        final materialId = entry.key;

        _eliminarFocus("cantidad_$materialId");

        if (!_cantidadEstaBloqueada(materialId)) {
          entry.value.dispose();
          cantidadesParaEliminar.add(materialId);
        }
      }

      for (final materialId in cantidadesParaEliminar) {
        _cantidadMaterialControllers.remove(materialId);
      }
    });
    widget.onEdicion?.call(null);
  }

  /// Deja el formulario vacío (al entrar o salir de los ejemplos).
  void empezarDeNuevo() {
    _bloqueados.clear();
    _cantidadesBloqueadas.clear();
    _limpiarFormulario();
    setState(_ponerDistritoFijo);
  }

  /// Hay algo escrito que se perdería.
  bool get tieneDatos =>
      _trabajo.resultado != null ||
      _controllers.entries.any(
        (e) => !_estaBloqueado(e.key) && e.value.text.trim().isNotEmpty,
      );

  void _agregarMaterial(MaterialCatalogo material) {
    final existe = _materialesSeleccionados.any((m) => m.id == material.id);

    if (existe) return;

    setState(() {
      _materialesSeleccionados.add(material);
      _cantidadController(material.id);
    });
  }

  void _quitarMaterial(String materialId) {
    setState(() {
      _materialesSeleccionados.removeWhere(
        (material) => material.id == materialId,
      );

      _eliminarFocus("cantidad_$materialId");

      if (!_cantidadEstaBloqueada(materialId)) {
        _cantidadMaterialControllers[materialId]?.dispose();
        _cantidadMaterialControllers.remove(materialId);
      }
    });
  }

  bool _materialEstaSeleccionado(String materialId) {
    return _materialesSeleccionados.any(
      (material) => material.id == materialId,
    );
  }

  Map<String, dynamic> _obtenerDatosFormulario() {
    final datos = <String, dynamic>{};

    for (final entry in _controllers.entries) {
      datos[entry.key] = entry.value.text;
    }

    for (final entry in _valores.entries) {
      datos[entry.key] = entry.value;
    }

    datos["proyecto"] = _proyectoActual;

    datos["materiales"] = _materialesSeleccionados.map((material) {
      return {
        "matricula": material.matricula,
        "descripcion": material.descripcion,
        "propietario": material.propietario,
        "unidad": material.unidad,
        "precio_unitario": material.precioUnitario,
        "cantidad": _cantidadController(material.id).text,
        "cantidad_bloqueada": _cantidadEstaBloqueada(material.id),
      };
    }).toList();

    datos["campos_bloqueados"] = _bloqueados.entries
        .where((entry) => entry.value == true)
        .map((entry) => entry.key)
        .toList();

    return datos;
  }

  void _guardarTemporal() {
    _imprimirDatos();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Datos capturados temporalmente. Revisa la consola."),
      ),
    );
  }

  /// Muestra los datos capturados en la consola (solo para revisar).
  void _imprimirDatos() {
    final datos = _obtenerDatosFormulario();

    debugPrint("===== PLANTILLA =====");
    debugPrint(plantillaActual.nombre);

    debugPrint("===== DATOS CAPTURADOS =====");

    datos.forEach((clave, valor) {
      debugPrint("$clave: $valor");
    });
  }

  void abrirMapeoExcel() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TemplateExcelMappingScreen(plantilla: plantillaActual),
      ),
    );
  }

  void abrirPreferencias() {
    final campos = _camposConfigurablesCandado();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Preferencias de digitación"),
              content: SizedBox(
                width: 520,
                height: 520,
                child: Column(
                  children: [
                    SwitchListTile(
                      value: _enterAvanza,
                      title: const Text("Enter pasa al siguiente campo"),
                      onChanged: (valor) {
                        setDialogState(() {
                          _enterAvanza = valor;
                        });

                        setState(() {});
                      },
                    ),

                    SwitchListTile(
                      value: _flechaAbajoAvanza,
                      title: const Text("Flecha abajo pasa al siguiente campo"),
                      onChanged: (valor) {
                        setDialogState(() {
                          _flechaAbajoAvanza = valor;
                        });

                        setState(() {});
                      },
                    ),

                    SwitchListTile(
                      value: _mostrarCandadoCantidad,
                      title: const Text(
                        "Mostrar candado en cantidad de materiales",
                      ),
                      onChanged: (valor) {
                        setDialogState(() {
                          _mostrarCandadoCantidad = valor;

                          if (!valor) {
                            _cantidadesBloqueadas.clear();
                          }
                        });

                        setState(() {});
                      },
                    ),

                    SwitchListTile(
                      value: _mostrarMaterialesClasico,
                      title: const Text(
                        "Mostrar también el módulo de materiales clásico",
                      ),
                      onChanged: (valor) {
                        setDialogState(() {
                          _mostrarMaterialesClasico = valor;
                        });

                        setState(() {});
                      },
                    ),

                    const Divider(),

                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Campos con candado",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.petroleo,
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Expanded(
                      child: ListView.builder(
                        itemCount: campos.length,
                        itemBuilder: (context, index) {
                          final campo = campos[index];
                          final visible =
                              _candadoVisiblePorCampo[campo.id] ?? true;

                          return CheckboxListTile(
                            dense: true,
                            value: visible,
                            title: Text(campo.etiqueta),
                            subtitle: Text(campo.seccion),
                            onChanged: (valor) {
                              final nuevoValor = valor ?? false;

                              setDialogState(() {
                                _candadoVisiblePorCampo[campo.id] = nuevoValor;

                                if (!nuevoValor) {
                                  _bloqueados[campo.id] = false;
                                }
                              });

                              setState(() {});
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text("Cerrar"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<_CampoCandadoConfig> _camposConfigurablesCandado() {
    final lista = <_CampoCandadoConfig>[];

    for (final seccion in plantillaActual.secciones) {
      if (seccion.tipo == PlantillaSeccionTipo.normal) {
        for (final campo in seccion.campos) {
          lista.add(
            _CampoCandadoConfig(
              id: campo.id,
              etiqueta: campo.etiqueta,
              seccion: seccion.titulo,
            ),
          );
        }
      }

      if (seccion.tipo == PlantillaSeccionTipo.tablaDoble) {
        for (final fila in seccion.filasTabla) {
          lista.add(
            _CampoCandadoConfig(
              id: fila.encontradoId,
              etiqueta: "${fila.concepto} - Encontrado",
              seccion: seccion.titulo,
            ),
          );

          lista.add(
            _CampoCandadoConfig(
              id: fila.instaladoId,
              etiqueta: "${fila.concepto} - Instalado",
              seccion: seccion.titulo,
            ),
          );
        }
      }
    }

    return lista;
  }

  Widget? _iconosSufijos({required String idCampo, IconData? icono}) {
    final permiteCandado = _campoPermiteCandado(idCampo);
    final bloqueado = _estaBloqueado(idCampo);

    if (icono == null && !permiteCandado) {
      return null;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icono != null) Icon(icono, size: 18, color: Colors.grey.shade600),
        if (permiteCandado)
          IconButton(
            tooltip: bloqueado
                ? "Dato fijo para siguientes registros"
                : "Bloquear dato",
            onPressed: () {
              _alternarBloqueo(idCampo);
            },
            icon: Icon(
              bloqueado ? Icons.lock : Icons.lock_open_outlined,
              size: 18,
              color: bloqueado ? AppColors.petroleo : Colors.grey.shade600,
            ),
          ),
      ],
    );
  }

  InputDecoration _decoracionCampo(
    String etiqueta, {
    required String idCampo,
    bool obligatorio = false,
    IconData? icono,
  }) {
    final bloqueado = _estaBloqueado(idCampo);

    return InputDecoration(
      labelText: obligatorio ? "$etiqueta *" : etiqueta,
      border: const OutlineInputBorder(),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(
          color: bloqueado ? AppColors.petroleo : Colors.grey.shade500,
        ),
      ),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      suffixIcon: _iconosSufijos(idCampo: idCampo, icono: icono),
    );
  }

  InputDecoration _decoracionTablaCampo(String idCampo) {
    final bloqueado = _estaBloqueado(idCampo);

    return InputDecoration(
      border: const OutlineInputBorder(),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(
          color: bloqueado ? AppColors.petroleo : Colors.grey.shade500,
        ),
      ),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      suffixIcon: _iconosSufijos(idCampo: idCampo),
    );
  }

  Widget _campoFormulario(PlantillaCampoConfig campo) {
    switch (campo.tipo) {
      case PlantillaCampoTipo.texto:
        return _textFieldConAtajos(
          idCampo: campo.id,
          controller: _controller(campo.id),
          decoration: _decoracionCampo(
            campo.etiqueta,
            idCampo: campo.id,
            obligatorio: campo.obligatorio,
          ),
        );

      case PlantillaCampoTipo.numero:
        return _textFieldConAtajos(
          idCampo: campo.id,
          controller: _controller(campo.id),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _decoracionCampo(
            campo.etiqueta,
            idCampo: campo.id,
            obligatorio: campo.obligatorio,
          ),
        );

      case PlantillaCampoTipo.fecha:
        return _textFieldConAtajos(
          idCampo: campo.id,
          controller: _controller(campo.id),
          decoration: _decoracionCampo(
            campo.etiqueta,
            idCampo: campo.id,
            obligatorio: campo.obligatorio,
            icono: Icons.calendar_month,
          ),
        );

      case PlantillaCampoTipo.hora:
        return _textFieldConAtajos(
          idCampo: campo.id,
          controller: _controller(campo.id),
          decoration: _decoracionCampo(
            campo.etiqueta,
            idCampo: campo.id,
            obligatorio: campo.obligatorio,
            icono: Icons.access_time,
          ),
        );

      case PlantillaCampoTipo.multilinea:
        return _textFieldConAtajos(
          idCampo: campo.id,
          controller: _controller(campo.id),
          maxLines: 4,
          enterAvanza: false,
          decoration: _decoracionCampo(
            campo.etiqueta,
            idCampo: campo.id,
            obligatorio: campo.obligatorio,
          ),
        );

      case PlantillaCampoTipo.lista:
        final valorActual = _valores[campo.id];

        return DropdownButtonFormField<String>(
          value: campo.opciones.contains(valorActual) ? valorActual : null,
          items: campo.opciones.map((opcion) {
            return DropdownMenuItem<String>(value: opcion, child: Text(opcion));
          }).toList(),
          onChanged: (valor) {
            setState(() {
              _valores[campo.id] = valor;
            });
          },
          decoration: InputDecoration(
            labelText: campo.obligatorio
                ? "${campo.etiqueta} *"
                : campo.etiqueta,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        );

      case PlantillaCampoTipo.siNo:
        final valorActual = _valores[campo.id];

        return DropdownButtonFormField<String>(
          value: ["SI", "NO"].contains(valorActual) ? valorActual : null,
          items: const [
            DropdownMenuItem(value: "SI", child: Text("SI")),
            DropdownMenuItem(value: "NO", child: Text("NO")),
          ],
          onChanged: (valor) {
            setState(() {
              _valores[campo.id] = valor;
            });
          },
          decoration: InputDecoration(
            labelText: campo.etiqueta,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        );

      case PlantillaCampoTipo.check:
        final marcado = _valores[campo.id] == true;

        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade400),
            borderRadius: BorderRadius.circular(4),
          ),
          child: CheckboxListTile(
            dense: true,
            value: marcado,
            title: Text(campo.etiqueta),
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (valor) {
              setState(() {
                _valores[campo.id] = valor ?? false;
              });
            },
          ),
        );
    }
  }

  Widget _seccionNormal(PlantillaSeccionConfig seccion) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloSeccion(seccion.titulo),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final ancho = constraints.maxWidth;
                final anchoCampo = ancho > 620 ? (ancho - 12) / 2 : ancho;

                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: seccion.campos.map((campo) {
                    return SizedBox(
                      width: campo.anchoCompleto ? ancho : anchoCampo,
                      child: _campoFormulario(campo),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _seccionTablaDoble(PlantillaSeccionConfig seccion) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloSeccion(seccion.titulo),
            const SizedBox(height: 12),
            Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              border: TableBorder.all(color: Colors.grey.shade400),
              columnWidths: const {
                0: FlexColumnWidth(1.5),
                1: FlexColumnWidth(1.4),
                2: FlexColumnWidth(1.4),
              },
              children: [
                const TableRow(
                  decoration: BoxDecoration(color: AppColors.celeste),
                  children: [
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        "Concepto",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        "Registrado",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        "Instalado",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                ...seccion.filasTabla.map((fila) {
                  return TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          fila.concepto,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: _textFieldConAtajos(
                          idCampo: fila.encontradoId,
                          controller: _controller(fila.encontradoId),
                          decoration: _decoracionTablaCampo(fila.encontradoId),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: _textFieldConAtajos(
                          idCampo: fila.instaladoId,
                          controller: _controller(fila.instaladoId),
                          decoration: _decoracionTablaCampo(fila.instaladoId),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _moduloMateriales() {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloSeccion("MATERIALES UTILIZADOS"),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _proyectoActual,
                    items: const [
                      DropdownMenuItem(
                        value: "DEFICIENCIAS",
                        child: Text("DEFICIENCIAS"),
                      ),
                      DropdownMenuItem(
                        value: "MANTENIMIENTO ORM",
                        child: Text("MANTENIMIENTO ORM"),
                      ),
                    ],
                    onChanged: (valor) {
                      if (valor == null) return;

                      setState(() {
                        _proyectoActual = valor;
                      });
                    },
                    decoration: const InputDecoration(
                      labelText: "Proyecto",
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<int>(
                    value: _columnasChecklist,
                    items: const [
                      DropdownMenuItem(value: 1, child: Text("1 columna")),
                      DropdownMenuItem(value: 2, child: Text("2 columnas")),
                      DropdownMenuItem(value: 3, child: Text("3 columnas")),
                      DropdownMenuItem(value: 4, child: Text("4 columnas")),
                    ],
                    onChanged: (valor) {
                      if (valor == null) return;

                      setState(() {
                        _columnasChecklist = valor;
                      });
                    },
                    decoration: const InputDecoration(
                      labelText: "Checklist",
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Autocomplete<MaterialCatalogo>(
              displayStringForOption: (material) {
                return material.descripcion;
              },
              optionsBuilder: (TextEditingValue textEditingValue) {
                final texto = textEditingValue.text.toLowerCase().trim();

                if (texto.isEmpty) {
                  return const Iterable<MaterialCatalogo>.empty();
                }

                return materialesCatalogo.where((material) {
                  return material.descripcion.toLowerCase().contains(texto) ||
                      material.matricula.toLowerCase().contains(texto) ||
                      material.categoria.toLowerCase().contains(texto);
                });
              },
              fieldViewBuilder:
                  (
                    context,
                    textEditingController,
                    focusNode,
                    onFieldSubmitted,
                  ) {
                    _materialBusquedaController = textEditingController;

                    return TextField(
                      controller: textEditingController,
                      focusNode: focusNode,
                      decoration: const InputDecoration(
                        labelText:
                            "Buscar material por descripción, matrícula o categoría",
                        border: OutlineInputBorder(),
                        isDense: true,
                        prefixIcon: Icon(Icons.search),
                      ),
                    );
                  },
              onSelected: (material) {
                _agregarMaterial(material);
                _materialBusquedaController?.clear();
              },
            ),

            const SizedBox(height: 12),

            Text(
              "Selección rápida",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade700,
              ),
            ),

            const SizedBox(height: 8),

            LayoutBuilder(
              builder: (context, constraints) {
                const espacio = 8.0;

                final anchoDisponible = constraints.maxWidth;
                final anchoItem =
                    (anchoDisponible - espacio * (_columnasChecklist - 1)) /
                    _columnasChecklist;

                return Wrap(
                  spacing: espacio,
                  runSpacing: 8,
                  children: materialesCatalogo.map((material) {
                    return SizedBox(
                      width: anchoItem,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: CheckboxListTile(
                          dense: true,
                          value: _materialEstaSeleccionado(material.id),
                          title: Text(
                            material.nombre,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            material.matricula,
                            overflow: TextOverflow.ellipsis,
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (seleccionado) {
                            if (seleccionado == true) {
                              _agregarMaterial(material);
                            } else {
                              _quitarMaterial(material.id);
                            }
                          },
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            const SizedBox(height: 12),

            _tablaMaterialesSeleccionados(),
          ],
        ),
      ),
    );
  }

  Widget _tablaMaterialesSeleccionados() {
    if (_materialesSeleccionados.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: const Text("Todavía no hay materiales seleccionados."),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: [
          Container(
            color: AppColors.celeste,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    "Material",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(
                  width: 145,
                  child: Text(
                    "Cantidad",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(
                  width: 70,
                  child: Text(
                    "Precio",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(width: 40),
              ],
            ),
          ),
          ..._materialesSeleccionados.map((material) {
            final cantidadBloqueada = _cantidadEstaBloqueada(material.id);

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey.shade300)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          material.descripcion,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "${material.matricula} · ${material.propietario} · ${material.unidad}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 145,
                    child: _textFieldConAtajos(
                      idCampo: "cantidad_${material.id}",
                      controller: _cantidadController(material.id),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        border: const OutlineInputBorder(),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: cantidadBloqueada
                                ? AppColors.petroleo
                                : Colors.grey.shade500,
                          ),
                        ),
                        suffixIcon: _mostrarCandadoCantidad
                            ? IconButton(
                                tooltip: cantidadBloqueada
                                    ? "Cantidad fija"
                                    : "Bloquear cantidad",
                                icon: Icon(
                                  cantidadBloqueada
                                      ? Icons.lock
                                      : Icons.lock_open_outlined,
                                  size: 18,
                                  color: cantidadBloqueada
                                      ? AppColors.petroleo
                                      : Colors.grey.shade600,
                                ),
                                onPressed: () {
                                  _alternarBloqueoCantidad(material.id);
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 70,
                    child: Text(material.precioUnitario.toStringAsFixed(2)),
                  ),
                  SizedBox(
                    width: 40,
                    child: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () {
                        _quitarMaterial(material.id);
                      },
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _tituloSeccion(String titulo) {
    return Row(
      children: [
        const Icon(
          Icons.view_module_outlined,
          size: 18,
          color: AppColors.petroleo,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            titulo,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.petroleo,
            ),
          ),
        ),
      ],
    );
  }

  Widget _selectorPlantilla() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: plantillaActual.descripcion,
              child: DropdownButtonFormField<String>(
                value: plantillaActual.id,
                items: plantillas.map((plantilla) {
                  return DropdownMenuItem<String>(
                    value: plantilla.id,
                    child: Text(plantilla.nombre),
                  );
                }).toList(),
                onChanged: cambiarPlantilla,
                decoration: const InputDecoration(
                  labelText: "Plantilla",
                  prefixIcon: Icon(Icons.description_outlined, size: 18),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: "Preferencias de digitación",
            onPressed: abrirPreferencias,
            icon: const Icon(Icons.tune),
          ),
          const SizedBox(width: 6),
          IconButton.outlined(
            tooltip: "Configurar Excel",
            onPressed: abrirMapeoExcel,
            icon: const Icon(Icons.table_chart_outlined),
          ),
        ],
      ),
    );
  }

  Widget _accionesFormulario() {
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _limpiarFormulario,
                icon: const Icon(Icons.cleaning_services_outlined),
                label: const Text("Limpiar"),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        Tooltip(
          message: "Ctrl + S",
          child: FilledButton.icon(
            onPressed: guardarEnLote,
            icon: const Icon(Icons.save_outlined),
            label: Text(
              _editandoId == null ? "Guardar y siguiente" : "Guardar cambios",
            ),
          ),
        ),
      ],
    );
  }

  Widget _seccion(PlantillaSeccionConfig seccion) {
    switch (seccion.tipo) {
      case PlantillaSeccionTipo.normal:
        return _seccionNormal(seccion);

      case PlantillaSeccionTipo.tablaDoble:
        return _seccionTablaDoble(seccion);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_esInspeccion) return _vistaInspeccion(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            plantillaActual.nombre,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
          _selectorPlantilla(),
          Expanded(
            child: ListView(
              children: plantillaActual.secciones.map(_seccion).toList(),
            ),
          ),
          const SizedBox(height: 10),
          _accionesFormulario(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Digitación de oficina: orden, técnico, observación y lote
  // ---------------------------------------------------------------

  String _texto(String id) => _controllers[id]?.text.trim() ?? '';

  bool _esTrifasico() {
    final f =
        (_texto('fase_instalado').isNotEmpty && _texto('fase_instalado') != nd)
        ? _texto('fase_instalado')
        : _texto('fase_encontrado');
    final u = f.toUpperCase();
    return u.contains('TRI') || u.startsWith('3');
  }

  ContextoTrabajo _contexto() => ContextoTrabajo(
    trifasico: _esTrifasico(),
    tipoInterruptor: '${_valores['interruptor_tipo'] ?? ''}',
    amperajeInterruptor: '${_valores['interruptor_amperaje'] ?? ''}',
    tipoTrabajo: _trabajo.tipoTrabajo,
  );

  bool _seInstaloMedidor() {
    final m = _texto('medidor_instalado');
    return m.isNotEmpty && m != nd;
  }

  List<String> _avisos() => [
    ...revisarCoherencia(
      _trabajo,
      _contexto(),
      seInstaloMedidor: _seInstaloMedidor(),
    ),
    ...revisarMedidor(_campos(), _trabajo),
    if (_trabajo.resultado != null && _texto('tecnico_nombre').isEmpty)
      'No tiene técnico encargado.',
  ];

  void _alternarActividad(String id) {
    if (plantillaActual.id != "inspeccion_electrica") return;
    setState(() {
      if (_trabajo.resultado == null) {
        _trabajo.resultado = Resultado.realizado;
        _trabajo.aplicarFijos(
          PreferenciasService.instancia.trabajosFijos,
          _contexto(),
        );
        // Si era de los fijos, ya quedó marcada
        if (_trabajo.actividadesMarcadas.contains(id)) return;
      }
      _trabajo.alternarActividad(id, _contexto());
    });
  }

  /// Todos los datos del formulario como texto.
  Map<String, String> _campos() {
    final datos = <String, String>{};
    for (final e in _controllers.entries) {
      datos[e.key] = e.value.text.trim();
    }
    for (final e in _valores.entries) {
      final v = e.value;
      datos[e.key] = v is bool ? (v ? 'SI' : '') : '${v ?? ''}';
    }
    datos.addAll(_extra);
    // La razón social sale del DNI del técnico, aunque el DNI esté fijo
    if ((datos['razon_social'] ?? '').isEmpty) {
      final p = DatosOficina.instancia.persona(datos['tecnico_dni'] ?? '');
      if (p != null && p.razonSocial.isNotEmpty) {
        datos['razon_social'] = p.razonSocial;
      }
    }
    return datos;
  }

  void _poner(String id, String valor, Map<String, String> antes) {
    if (valor.isEmpty || _estaBloqueado(id)) return;
    final c = _controller(id);
    antes[id] = c.text;
    c.text = valor;
  }

  void _cargarOrden() {
    final o = DatosOficina.instancia.orden(_texto('suministro'));
    if (o == null) return;
    if (_texto('orden') == o.orden && _texto('cliente').isNotEmpty) return;
    final antes = <String, String>{};
    setState(() {
      _poner('orden', o.orden, antes);
      _poner('cliente', o.cliente, antes);
      _poner('direccion', o.direccion, antes);
      _poner('distrito', o.distrito, antes);
      _poner('medidor_encontrado', o.medidor, antes);
      _poner('marca_encontrado', o.marca, antes);
      _poner('tipo_modelo_encontrado', o.modelo, antes);
      _poner('fase_encontrado', o.fase, antes);
      _deOrden.addAll(antes.keys);
      _extra['tdc'] = o.tdc;
      _extra['sed'] = o.sed;
      _extra['medidor_orden'] = o.medidor;
      _extra['distrito_orden'] = o.distrito;
    });
    _aviso(
      'Orden ${o.orden} cargada: ${o.cliente}',
      deshacer: () => setState(() {
        antes.forEach((k, v) => _controller(k).text = v);
        _deOrden.removeAll(antes.keys);
        _extra.remove('tdc');
        _extra.remove('sed');
        _extra.remove('medidor_orden');
        _extra.remove('distrito_orden');
      }),
    );
  }

  void _cargarTecnico() {
    final p = DatosOficina.instancia.persona(_texto('tecnico_dni'));
    if (p == null || _estaBloqueado('tecnico_nombre')) return;
    if (_texto('tecnico_nombre') == p.nombre) return;
    setState(() {
      _controller('tecnico_nombre').text = p.nombre;
      _extra['razon_social'] = p.razonSocial;
    });
  }

  Future<void> _elegirTecnico() async {
    final p = await elegirTecnico(context);
    if (p == null || !mounted) return;
    setState(() {
      _controller('tecnico_dni').text = p.dni;
      _controller('tecnico_nombre').text = p.nombre;
      _extra['razon_social'] = p.razonSocial;
    });
  }

  void _escribirObservacion() {
    if (plantillaActual.id != "inspeccion_electrica") return;
    final c = _controller('observaciones');
    final antes = c.text;
    final nueva = observacionAutomatica(
      t: _trabajo,
      campos: _campos(),
      c: _contexto(),
    );
    if (nueva.isEmpty) {
      _aviso('Faltan datos del medidor o del trabajo para escribirla.');
      return;
    }
    setState(() => c.text = _ultimaObsAuto = nueva);
    _aviso(
      'Observación escrita con los datos de la boleta',
      deshacer: () => setState(() => c.text = antes),
    );
  }

  void _aviso(String texto, {VoidCallback? deshacer}) =>
      avisar(context, texto, deshacer: deshacer);

  /// Lo que falta para poder guardar (en el orden en que aparece).
  List<MapEntry<String, String>> _faltantes() {
    final falta = <MapEntry<String, String>>[];
    for (final s in plantillaActual.secciones) {
      for (final c in s.campos) {
        if (!c.obligatorio) continue;
        final lleno =
            _texto(c.id).isNotEmpty || '${_valores[c.id] ?? ''}'.isNotEmpty;
        if (!lleno) falta.add(MapEntry(c.id, c.etiqueta));
      }
    }
    if (plantillaActual.id == "inspeccion_electrica") {
      if (_trabajo.resultado == null) {
        falta.add(const MapEntry('', 'Si fue efectivo o no'));
      } else if (_trabajo.resultado == Resultado.realizado &&
          !_trabajo.tieneTrabajo) {
        falta.add(const MapEntry('', 'Marcar el trabajo realizado'));
      } else if (_trabajo.faltaMotivo) {
        falta.add(const MapEntry('', 'Motivo por el que no fue efectivo'));
      }
      final dni = _texto('tecnico_dni');
      if (dni.isNotEmpty && dni.length != 8) {
        falta.add(const MapEntry('tecnico_dni', 'DNI del técnico (8 números)'));
      }
    }
    return falta;
  }

  BoletaDigitada _boletaActual() {
    final campos = _campos();
    final o = _original;
    return BoletaDigitada(
      id: _editandoId ?? DateTime.now().microsecondsSinceEpoch.toString(),
      guardada: DateTime.now(),
      documento: _editandoId != null
          ? _documentoEditando
          : widget.documentoActual,
      campos: campos,
      trabajo: _trabajo.copia(),
      trifasico: _esTrifasico(),
      observacion: campos['observaciones'] ?? '',
      avisos: _avisos(),
      origen: o?.origen ?? Origen.oficina,
      entrega: o?.entrega ?? Entrega.entregada,
      firmaCliente: o?.firmaCliente,
      firmaTecnico: o?.firmaTecnico,
      nota: o?.nota ?? '',
      tarifa: Tarifa.de(_trabajo, _contexto()).conservando(o?.tarifa),
      corregida:
          o != null &&
          (o.corregida || (o.firmaCliente != null && _cambio(o, campos))),
    );
  }

  /// Si lo escrito ya no es lo que el cliente firmó.
  bool _cambio(BoletaDigitada o, Map<String, String> campos) {
    String v(Map<String, String> m, String k) =>
        (m[k] ?? '') == 'NO' ? '' : (m[k] ?? '');
    return {
          ...o.campos.keys,
          ...campos.keys,
        }.any((k) => k != 'razon_social' && v(o.campos, k) != v(campos, k)) ||
        '${o.trabajo.resultado}${o.trabajo.motivo}${o.trabajo.tipoTrabajo}' !=
            '${_trabajo.resultado}${_trabajo.motivo}${_trabajo.tipoTrabajo}' ||
        !setEquals(
          o.trabajo.actividadesMarcadas,
          _trabajo.actividadesMarcadas,
        ) ||
        !setEquals(o.trabajo.adicionales, _trabajo.adicionales) ||
        !setEquals(o.trabajo.baremosExtra, _trabajo.baremosExtra) ||
        !setEquals(o.trabajo.hallazgos, _trabajo.hallazgos) ||
        !mapEquals(o.trabajo.materiales, _trabajo.materiales);
  }

  /// Hoja para el cliente con lo que hay escrito, sin guardar la boleta.
  void verResumen() {
    if (!_esInspeccion) return;
    final falta = _faltantes();
    if (falta.isNotEmpty) {
      _aviso(
        'Para armar la hoja falta: ${falta.map((e) => e.value).join(', ')}',
      );
      if (falta.first.key.isNotEmpty) _enfocar(falta.first.key);
      return;
    }
    ResumenClienteScreen.abrir(context, [_boletaActual()]);
  }

  void _limpiarConDeshacer() {
    final antes = _boletaActual();
    final editando = _editandoId;
    _limpiarFormulario();
    _aviso(
      'Formulario limpio',
      deshacer: () {
        cargarBoleta(antes);
        setState(() => _editandoId = editando);
        if (editando == null) widget.onEdicion?.call(null);
      },
    );
  }

  Future<void> guardarEnLote() async {
    if (plantillaActual.id != "inspeccion_electrica") {
      _guardarTemporal();
      return;
    }
    final falta = _faltantes();
    if (falta.isNotEmpty) {
      _aviso('Falta: ${falta.map((e) => e.value).join(', ')}');
      final primero = falta.firstWhere(
        (e) => e.key.isNotEmpty,
        orElse: () => const MapEntry('', ''),
      );
      if (primero.key.isNotEmpty) _enfocar(primero.key);
      return;
    }
    final lote = LoteService.instancia;
    final numero = _texto('boleta');
    if (lote.yaExisteBoleta(numero, exceptoId: _editandoId)) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Esta boleta ya está en el lote'),
          content: Text(
            'La boleta $numero ya fue guardada hoy. ¿Guardarla otra vez?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Revisar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Guardar igual'),
            ),
          ],
        ),
      );
      if (seguir != true) return;
    }
    final obsActual = _texto('observaciones');
    if (obsActual.isEmpty ||
        (_ultimaObsAuto.isNotEmpty && obsActual == _ultimaObsAuto.trim())) {
      _controller('observaciones').text = observacionAutomatica(
        t: _trabajo,
        campos: _campos(),
        c: _contexto(),
      );
    }
    final eraEdicion = _editandoId != null;
    // Al corregirla, lo que avisó el técnico ya quedó atendido
    final b = eraEdicion ? _boletaActual().con(nota: '') : _boletaActual();
    if (b.trabajo.resultado == Resultado.noRealizado) {
      b.trabajo.dejarSinTrabajo();
    }
    final campos = b.campos;
    if (kDebugMode) _imprimirDatos();
    final indice = lote.boletas.indexWhere((x) => x.id == b.id);
    final previa = indice < 0 ? null : lote.boletas[indice];
    if (!eraEdicion) _recordarDistrito();
    unawaited(lote.agregar(b));
    if (!mounted) return;
    _limpiarFormulario();
    _aviso(
      'Boleta ${campos['boleta']} ${eraEdicion ? 'actualizada' : 'guardada en el lote'}'
      '${b.avisos.isEmpty ? '' : ' (con ${b.avisos.length} aviso${b.avisos.length == 1 ? '' : 's'})'}',
      deshacer: () async {
        if (previa != null) {
          await lote.agregar(previa);
        } else {
          await lote.quitar(b.id);
        }
        if (mounted) cargarBoleta(b);
      },
    );
    if (!eraEdicion) widget.onGuardado?.call();
    _enfocar('boleta');
  }

  // Accesos para las pruebas automáticas (celdas de tabla sin etiqueta,
  // listas desplegables y candados).
  @visibleForTesting
  void escribirCampo(String id, String valor) =>
      setState(() => _controller(id).text = valor);

  @visibleForTesting
  String leerCampo(String id) => _controllers[id]?.text ?? '';

  @visibleForTesting
  void elegirValor(String id, Object? valor) =>
      setState(() => _valores[id] = valor);

  @visibleForTesting
  void bloquear(String id) {
    if (!_estaBloqueado(id)) _alternarBloqueo(id);
  }

  @visibleForTesting
  TrabajoRealizado get trabajoActual => _trabajo;

  /// Carga una boleta del lote en el formulario para corregirla.
  void cargarBoleta(BoletaDigitada b) {
    if (plantillaActual.id != "inspeccion_electrica") {
      cambiarPlantilla("inspeccion_electrica");
    }
    setState(() {
      for (final s in plantillaActual.secciones) {
        for (final c in s.campos) {
          final v = b.campos[c.id] ?? '';
          switch (c.tipo) {
            case PlantillaCampoTipo.lista:
            case PlantillaCampoTipo.siNo:
              if (v.isEmpty) {
                _valores.remove(c.id);
              } else {
                _valores[c.id] = v;
              }
            case PlantillaCampoTipo.check:
              _valores[c.id] = v == 'SI';
            default:
              _controller(c.id).text = v;
          }
        }
        for (final f in s.filasTabla) {
          _controller(f.encontradoId).text = b.campos[f.encontradoId] ?? '';
          _controller(f.instaladoId).text = b.campos[f.instaladoId] ?? '';
        }
      }
      _extra
        ..clear()
        ..addAll({
          for (final k in [
            'tdc',
            'sed',
            'razon_social',
            'medidor_orden',
            'distrito_orden',
          ])
            if ((b.campos[k] ?? '').isNotEmpty) k: b.campos[k]!,
        });
      _trabajo = b.trabajo.copia();
      _editandoId = b.id;
      _original = b;
      _deOrden.clear();
      _abiertos.clear();
      _ordenAbierta = !_ordenCompleta;
      _documentoEditando = b.documento;
      final auto = observacionAutomatica(
        t: b.trabajo,
        campos: b.campos,
        c: b.contexto,
      );
      _ultimaObsAuto = auto == b.observacion ? auto : '';
    });
    widget.onEdicion?.call(b);
  }
}

class _CampoCandadoConfig {
  final String id;
  final String etiqueta;
  final String seccion;

  const _CampoCandadoConfig({
    required this.id,
    required this.etiqueta,
    required this.seccion,
  });
}
