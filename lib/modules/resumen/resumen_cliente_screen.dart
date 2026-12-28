import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../services/hoja_cliente_pdf.dart';
import '../../services/lote_service.dart';
import '../../services/resumen_cliente.dart';
import '../../theme/app_theme.dart';
import '../../widgets/piezas.dart';

/// Muestra la hoja del cliente tal como saldrá en papel, para imprimirla o
/// guardarla en PDF.
class ResumenClienteScreen extends StatefulWidget {
  final List<BoletaDigitada> boletas;
  const ResumenClienteScreen({super.key, required this.boletas});

  static Future<void> abrir(BuildContext c, List<BoletaDigitada> b) {
    ScaffoldMessenger.maybeOf(c)?.hideCurrentSnackBar();
    return Navigator.push(
      c,
      MaterialPageRoute<void>(builder: (_) => ResumenClienteScreen(boletas: b)),
    );
  }

  @override
  State<ResumenClienteScreen> createState() => ResumenClienteScreenState();
}

class ResumenClienteScreenState extends State<ResumenClienteScreen> {
  FormatoHoja formato = FormatoHoja.a4;
  Uint8List? documento;
  List<PdfRaster> paginas = const [];
  String _error = '';
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  Future<void> _preparar() async {
    final f = formato;
    setState(() {
      documento = null;
      paginas = const [];
      _error = '';
    });
    try {
      final pdf = await hojaCliente(
        widget.boletas.map(ResumenCliente.deBoleta).toList(),
        f,
      );
      if (!mounted || f != formato) return;
      setState(() => documento = pdf);
      await for (final p in Printing.raster(
        pdf,
        dpi: f == FormatoHoja.a4 ? 130 : 200,
      )) {
        if (!mounted || f != formato) return;
        setState(() => paginas = [...paginas, p]);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'No se pudo mostrar la hoja. Detalle: $e');
      }
    }
  }

  String get _nombre => widget.boletas.length == 1
      ? 'Resumen_${(widget.boletas.first.campos['boleta'] ?? '').replaceAll(RegExp(r'[^\w-]'), '')}'
      : 'Resumenes_${widget.boletas.length}_clientes';

  void _aviso(String t) => avisar(context, t);

  Future<void> _imprimir() async {
    setState(() => _ocupado = true);
    try {
      final enviado = await Printing.layoutPdf(
        name: _nombre,
        format: formato.pagina,
        dynamicLayout: false,
        onLayout: (_) => documento!,
      );
      if (mounted && enviado) _aviso('Enviado a la impresora');
    } catch (e) {
      if (mounted) _aviso('No se pudo imprimir: $e');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _guardar() async {
    final destino = await getSaveLocation(
      suggestedName: '$_nombre.pdf',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PDF', extensions: ['pdf']),
      ],
    );
    if (destino == null || !mounted) return;
    try {
      var ruta = destino.path;
      if (!ruta.toLowerCase().endsWith('.pdf')) ruta = '$ruta.pdf';
      await File(ruta).writeAsBytes(documento!);
      if (mounted) _aviso('PDF guardado en $ruta');
    } catch (e) {
      if (mounted) _aviso('No se pudo guardar el PDF: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.boletas.length;
    final listo = documento != null && !_ocupado;
    return Scaffold(
      backgroundColor: AppColors.mesa,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 20, 10),
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Volver',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      n == 1
                          ? 'Resumen para el cliente'
                          : 'Resúmenes para $n clientes',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<FormatoHoja>(
                      showSelectedIcon: false,
                      segments: [
                        for (final f in FormatoHoja.values)
                          ButtonSegment(value: f, label: Text(f.etiqueta)),
                      ],
                      selected: {formato},
                      onSelectionChanged: (s) {
                        formato = s.first;
                        _preparar();
                      },
                    ),
                    OutlinedButton(
                      onPressed: listo ? _guardar : null,
                      child: const Text('Guardar PDF'),
                    ),
                    FilledButton.icon(
                      onPressed: listo ? _imprimir : null,
                      icon: const Icon(Icons.print_outlined),
                      label: const Text('Imprimir'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: _error.isNotEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(_error, textAlign: TextAlign.center),
                    ),
                  )
                : paginas.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.all(24),
                    itemCount: paginas.length,
                    itemBuilder: (_, i) => PdfRasterVisible(
                      pagina: paginas[i],
                      ancho: formato == FormatoHoja.a4 ? 760 : 400,
                      nombre: 'Hoja del cliente ${i + 1}',
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Una página tal como saldrá impresa.
class PdfRasterVisible extends StatelessWidget {
  final PdfRaster pagina;
  final double ancho;
  final String nombre;
  const PdfRasterVisible({
    super.key,
    required this.pagina,
    required this.ancho,
    required this.nombre,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.only(bottom: 24),
      width: ancho,
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x3312303D), blurRadius: 12)],
      ),
      child: Image(
        image: PdfRasterImage(pagina),
        fit: BoxFit.fitWidth,
        semanticLabel: nombre,
      ),
    ),
  );
}
