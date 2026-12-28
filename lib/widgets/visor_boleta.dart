import 'dart:io';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../models/documento.dart';
import '../services/preferencias_service.dart';
import '../theme/app_theme.dart';

/// La boleta escaneada (foto o PDF) en grande. Ilumina y acerca el dato que
/// se está escribiendo en el formulario.
class VisorBoleta extends StatefulWidget {
  final Documento? documento;
  final ValueNotifier<String> campoActivo;
  final VoidCallback onElegirCarpeta;

  const VisorBoleta({
    super.key,
    required this.documento,
    required this.campoActivo,
    required this.onElegirCarpeta,
  });

  @override
  State<VisorBoleta> createState() => VisorBoletaState();
}

class VisorBoletaState extends State<VisorBoleta>
    with SingleTickerProviderStateMixin {
  final _vista = TransformationController();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(_paso);
  Animation<Offset>? _mover;

  ImageProvider? _imagen;
  Size? _tamano;
  String _error = '';
  Size _pantalla = Size.zero;

  /// Ajuste del recuadro: 0 = apagado, 1 y 2 = esquina que falta tocar.
  int _ajuste = 0;
  Offset _esquina = Offset.zero;

  final _prefs = PreferenciasService.instancia;

  @override
  void initState() {
    super.initState();
    widget.campoActivo.addListener(_alCambiarCampo);
    _prefs.addListener(_redibujar);
    _cargar();
  }

  @override
  void didUpdateWidget(VisorBoleta o) {
    super.didUpdateWidget(o);
    if (o.documento?.ruta != widget.documento?.ruta) _cargar();
  }

  @override
  void dispose() {
    widget.campoActivo.removeListener(_alCambiarCampo);
    _prefs.removeListener(_redibujar);
    _anim.dispose();
    _vista.dispose();
    super.dispose();
  }

  void _redibujar() {
    if (mounted) setState(() {});
  }

  Future<void> _cargar() async {
    final d = widget.documento;
    setState(() {
      _imagen = null;
      _tamano = null;
      _error = '';
      _ajuste = 0;
    });
    if (d == null) return;
    try {
      ImageProvider img;
      if (d.extension == 'pdf') {
        final pagina = await Printing.raster(
          await File(d.ruta).readAsBytes(),
          pages: [0],
          dpi: 150,
        ).first;
        img = PdfRasterImage(pagina);
      } else {
        img = FileImage(File(d.ruta));
      }
      if (!mounted || widget.documento?.ruta != d.ruta) return;
      img
          .resolve(ImageConfiguration.empty)
          .addListener(
            ImageStreamListener((info, _) {
              if (!mounted || widget.documento?.ruta != d.ruta) return;
              final t = Size(
                info.image.width.toDouble(),
                info.image.height.toDouble(),
              );
              if (_tamano == t) return;
              setState(() {
                _imagen = img;
                _tamano = t;
              });
              WidgetsBinding.instance.addPostFrameCallback((_) => encajar());
            }, onError: (_, _) => _fallo(d)),
          );
    } catch (_) {
      _fallo(d);
    }
  }

  void _fallo(Documento d) {
    if (!mounted || widget.documento?.ruta != d.ruta) return;
    setState(() => _error = 'No se pudo abrir ${d.nombre}.');
  }

  double get _escala => _vista.value.getMaxScaleOnAxis();

  /// La boleta ocupa todo el ancho y se empieza a leer desde arriba.
  void encajar() {
    if (!mounted || _tamano == null || _pantalla.isEmpty) return;
    final e = (_pantalla.width - 32) / _tamano!.width;
    _vista.value = Matrix4.identity()
      ..translateByDouble(16, 16, 0, 1)
      ..scaleByDouble(e, e, e, 1);
    _alCambiarCampo();
  }

  void acercar(double factor) {
    if (_tamano == null) return;
    final centro = _pantalla.center(Offset.zero);
    final base = (_pantalla.width - 32) / _tamano!.width;
    final e = (_escala * factor).clamp(base * .4, base * 5);
    final p = _vista.toScene(centro);
    _vista.value = Matrix4.identity()
      ..translateByDouble(centro.dx - p.dx * e, centro.dy - p.dy * e, 0, 1)
      ..scaleByDouble(e, e, e, 1);
  }

  void empezarAjuste() {
    if (_tamano != null) setState(() => _ajuste = 1);
  }

  Rect? _zona(String id) {
    final p = PosicionDato.de(id), t = _tamano;
    if (p == null || t == null || !_prefs.iluminar) return null;
    final m = _prefs.marco;
    final ux = m.ancho * t.width / PosicionDato.anchoFormato;
    final uy = m.alto * t.height / PosicionDato.altoFormato;
    return Rect.fromLTWH(
      m.x * t.width + p.x * ux,
      m.y * t.height + (p.y - p.alto / 2) * uy,
      p.ancho * ux,
      p.alto * uy,
    );
  }

  /// Si el dato no se ve, mueve la boleta lo justo para mostrarlo.
  void _alCambiarCampo() {
    if (!mounted) return;
    setState(() {});
    final z = _zona(widget.campoActivo.value);
    if (z == null || _pantalla.isEmpty) return;
    final visto = MatrixUtils.transformRect(_vista.value, z);
    final libre = (Offset.zero & _pantalla).deflate(48);
    var dx = 0.0, dy = 0.0;
    if (visto.top < libre.top || visto.bottom > libre.bottom) {
      dy = _pantalla.height * .4 - visto.center.dy;
    }
    if (visto.width < libre.width &&
        (visto.left < 8 || visto.right > _pantalla.width - 8)) {
      dx = _pantalla.width / 2 - visto.center.dx;
    }
    if (dx == 0 && dy == 0) return;
    final t = _vista.value.getTranslation();
    final desde = Offset(t.x, t.y), hasta = desde + Offset(dx, dy);
    if (MediaQuery.disableAnimationsOf(context)) {
      _poner(hasta);
      return;
    }
    _mover = Tween(
      begin: desde,
      end: hasta,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward(from: 0);
  }

  void _paso() => _poner(_mover!.value);

  void _poner(Offset o) {
    _vista.value = _vista.value.clone()..setTranslationRaw(o.dx, o.dy, 0);
  }

  void _tocar(TapUpDetails d) {
    final t = _tamano;
    if (_ajuste == 0 || t == null) return;
    final p = _vista.toScene(d.localPosition);
    final n = Offset(p.dx / t.width, p.dy / t.height);
    if (_ajuste == 1) {
      setState(() {
        _esquina = n;
        _ajuste = 2;
      });
      return;
    }
    final r = Rect.fromPoints(_esquina, n);
    setState(() => _ajuste = 0);
    if (r.width < .1 || r.height < .1) return;
    _prefs.cambiar(marco: Rect4(r.left, r.top, r.width, r.height));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.documento == null) {
      return _Mensaje(
        texto: 'Elige la carpeta con las boletas escaneadas',
        accion: OutlinedButton.icon(
          onPressed: widget.onElegirCarpeta,
          icon: const Icon(Icons.folder_open),
          label: const Text('Elegir carpeta'),
        ),
      );
    }
    if (_error.isNotEmpty) return _Mensaje(texto: _error);
    final t = _tamano;
    if (t == null) return const Center(child: CircularProgressIndicator());
    final zona = _zona(widget.campoActivo.value);
    return LayoutBuilder(
      builder: (context, c) {
        if (_pantalla != c.biggest) {
          _pantalla = c.biggest;
          WidgetsBinding.instance.addPostFrameCallback((_) => encajar());
        }
        final e = (c.maxWidth - 32) / t.width;
        return Stack(
          children: [
            GestureDetector(
              onTapUp: _ajuste == 0 ? null : _tocar,
              child: InteractiveViewer(
                transformationController: _vista,
                constrained: false,
                boundaryMargin: const EdgeInsets.all(double.infinity),
                minScale: e * .4,
                maxScale: e * 5,
                onInteractionStart: (_) => _anim.stop(),
                child: SizedBox.fromSize(
                  size: t,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      boxShadow: [
                        BoxShadow(color: Color(0x3312303D), blurRadius: 12),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Image(
                            image: _imagen!,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.medium,
                            semanticLabel: 'Boleta escaneada',
                          ),
                        ),
                        if (zona != null)
                          Positioned.fromRect(
                            rect: zona,
                            child: DecoratedBox(
                              key: const ValueKey('dato_iluminado'),
                              decoration: BoxDecoration(
                                color: AppColors.petroleo.withValues(alpha: .1),
                                border: Border.all(
                                  color: AppColors.petroleo,
                                  width: 2.5 / e,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_ajuste > 0)
              Positioned(
                left: 16,
                right: 16,
                top: 16,
                child: Material(
                  color: AppColors.crema,
                  elevation: 2,
                  borderRadius: BorderRadius.circular(AppTheme.radio),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _ajuste == 1
                                ? 'Haz clic en la esquina de arriba a la '
                                      'izquierda del recuadro del formato.'
                                : 'Ahora, en la esquina de abajo a la derecha.',
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _ajuste = 0),
                          child: const Text('Cancelar'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Mensaje extends StatelessWidget {
  final String texto;
  final Widget? accion;
  const _Mensaje({required this.texto, this.accion});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            texto,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (accion != null) ...[const SizedBox(height: 16), accion!],
        ],
      ),
    ),
  );
}
