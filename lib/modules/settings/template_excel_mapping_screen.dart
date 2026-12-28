import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

import '../../models/plantilla_formulario.dart';

class TemplateExcelMappingScreen extends StatefulWidget {
  final PlantillaFormularioConfig plantilla;

  const TemplateExcelMappingScreen({super.key, required this.plantilla});

  @override
  State<TemplateExcelMappingScreen> createState() =>
      _TemplateExcelMappingScreenState();
}

class _TemplateExcelMappingScreenState
    extends State<TemplateExcelMappingScreen> {
  final Map<String, String> _modoPorCampo = {};

  final Map<String, TextEditingController> _hojaControllers = {};
  final Map<String, TextEditingController> _encabezadoControllers = {};
  final Map<String, TextEditingController> _columnaControllers = {};
  final Map<String, TextEditingController> _celdaControllers = {};

  final filaEncabezadosController = TextEditingController(text: "1");
  final primeraFilaDatosController = TextEditingController(text: "2");

  late List<_CampoMapeo> camposMapeo;

  @override
  void initState() {
    super.initState();

    camposMapeo = _obtenerCamposDePlantilla();

    for (final campo in camposMapeo) {
      _modoPorCampo[campo.id] = "columna";

      _hojaControllers[campo.id] = TextEditingController(text: "Hoja1");

      _encabezadoControllers[campo.id] = TextEditingController(
        text: campo.encabezadoSugerido,
      );

      _columnaControllers[campo.id] = TextEditingController();

      _celdaControllers[campo.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    filaEncabezadosController.dispose();
    primeraFilaDatosController.dispose();

    for (final controller in _hojaControllers.values) {
      controller.dispose();
    }

    for (final controller in _encabezadoControllers.values) {
      controller.dispose();
    }

    for (final controller in _columnaControllers.values) {
      controller.dispose();
    }

    for (final controller in _celdaControllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  List<_CampoMapeo> _obtenerCamposDePlantilla() {
    final lista = <_CampoMapeo>[];

    for (final seccion in widget.plantilla.secciones) {
      if (seccion.tipo == PlantillaSeccionTipo.normal) {
        for (final campo in seccion.campos) {
          lista.add(
            _CampoMapeo(
              id: campo.id,
              etiqueta: campo.etiqueta,
              seccion: seccion.titulo,
              encabezadoSugerido: campo.etiqueta.toUpperCase(),
            ),
          );
        }
      }

      if (seccion.tipo == PlantillaSeccionTipo.tablaDoble) {
        for (final fila in seccion.filasTabla) {
          lista.add(
            _CampoMapeo(
              id: fila.encontradoId,
              etiqueta: "${fila.concepto} - Encontrado",
              seccion: seccion.titulo,
              encabezadoSugerido: "${fila.concepto} ENCONTRADO".toUpperCase(),
            ),
          );

          lista.add(
            _CampoMapeo(
              id: fila.instaladoId,
              etiqueta: "${fila.concepto} - Instalado",
              seccion: seccion.titulo,
              encabezadoSugerido: "${fila.concepto} INSTALADO".toUpperCase(),
            ),
          );
        }
      }
    }

    return lista;
  }

  void _guardarConfiguracionTemporal() {
    debugPrint("===== CONFIGURACIÓN EXCEL =====");
    debugPrint("Plantilla: ${widget.plantilla.nombre}");
    debugPrint("Fila encabezados: ${filaEncabezadosController.text}");
    debugPrint("Primera fila datos: ${primeraFilaDatosController.text}");

    for (final campo in camposMapeo) {
      debugPrint("--------------------------------");
      debugPrint("Campo: ${campo.etiqueta}");
      debugPrint("ID: ${campo.id}");
      debugPrint("Sección: ${campo.seccion}");
      debugPrint("Modo: ${_modoPorCampo[campo.id]}");
      debugPrint("Hoja: ${_hojaControllers[campo.id]!.text}");
      debugPrint("Encabezado: ${_encabezadoControllers[campo.id]!.text}");
      debugPrint("Columna: ${_columnaControllers[campo.id]!.text}");
      debugPrint("Celda: ${_celdaControllers[campo.id]!.text}");
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          "Configuración Excel guardada temporalmente. Revisa la consola.",
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    );
  }

  Widget _campoGeneral({
    required String label,
    required TextEditingController controller,
    double width = 180,
  }) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        decoration: _inputDecoration(label),
      ),
    );
  }

  Widget _tarjetaCampo(_CampoMapeo campo) {
    final modo = _modoPorCampo[campo.id] ?? "columna";

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    campo.etiqueta,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.celeste,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    campo.seccion,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.petroleo,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 140,
                  child: DropdownButtonFormField<String>(
                    value: modo,
                    decoration: _inputDecoration("Modo"),
                    items: const [
                      DropdownMenuItem(
                        value: "columna",
                        child: Text("Columna"),
                      ),
                      DropdownMenuItem(
                        value: "celda",
                        child: Text("Celda fija"),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;

                      setState(() {
                        _modoPorCampo[campo.id] = value;
                      });
                    },
                  ),
                ),

                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _hojaControllers[campo.id],
                    decoration: _inputDecoration("Hoja"),
                  ),
                ),

                SizedBox(
                  width: 220,
                  child: TextField(
                    controller: _encabezadoControllers[campo.id],
                    decoration: _inputDecoration("Encabezado"),
                  ),
                ),

                SizedBox(
                  width: 110,
                  child: TextField(
                    enabled: modo == "columna",
                    controller: _columnaControllers[campo.id],
                    textCapitalization: TextCapitalization.characters,
                    decoration: _inputDecoration("Columna"),
                  ),
                ),

                SizedBox(
                  width: 110,
                  child: TextField(
                    enabled: modo == "celda",
                    controller: _celdaControllers[campo.id],
                    textCapitalization: TextCapitalization.characters,
                    decoration: _inputDecoration("Celda"),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _panelConfiguracionGeneral() {
    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 12),

      child: Padding(
        padding: const EdgeInsets.all(14),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const Text(
              "CONFIGURACIÓN GENERAL DE EXCEL",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.petroleo,
              ),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _campoGeneral(
                  label: "Fila de encabezados",
                  controller: filaEncabezadosController,
                ),
                _campoGeneral(
                  label: "Primera fila de datos",
                  controller: primeraFilaDatosController,
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              "Modo columna: el campo se guarda en una columna y cada documento ocupa una nueva fila.\n"
              "Modo celda fija: el campo se guarda en una celda exacta, por ejemplo B4.",
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),

      appBar: AppBar(
        title: const Text("Mapeo Excel"),
        backgroundColor: AppColors.petroleo,
        foregroundColor: Colors.white,
      ),

      body: Padding(
        padding: const EdgeInsets.all(14),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              widget.plantilla.nombre,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 4),

            Text(
              widget.plantilla.descripcion,
              style: TextStyle(color: Colors.grey.shade700),
            ),

            const SizedBox(height: 12),

            _panelConfiguracionGeneral(),

            Expanded(
              child: ListView.builder(
                itemCount: camposMapeo.length,
                itemBuilder: (context, index) {
                  return _tarjetaCampo(camposMapeo[index]);
                },
              ),
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.arrow_back),
                  label: const Text("Volver"),
                ),

                const Spacer(),

                ElevatedButton.icon(
                  onPressed: _guardarConfiguracionTemporal,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text("Guardar configuración"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.petroleo,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CampoMapeo {
  final String id;
  final String etiqueta;
  final String seccion;
  final String encabezadoSugerido;

  const _CampoMapeo({
    required this.id,
    required this.etiqueta,
    required this.seccion,
    required this.encabezadoSugerido,
  });
}
