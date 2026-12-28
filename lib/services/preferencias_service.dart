import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/catalogo.dart';
import '../models/firma.dart';
import 'catalogo_service.dart';
import 'lote_service.dart';

/// Preferencias que se recuerdan entre un día y otro.
class PreferenciasService extends ChangeNotifier {
  PreferenciasService._();
  static final PreferenciasService instancia = PreferenciasService._();

  /// Ilumina en la boleta escaneada el dato que se está escribiendo.
  bool iluminar = true;

  /// Dónde está el recuadro del formato dentro del escaneo (0 a 1):
  /// izquierda, arriba, ancho y alto.
  Rect4 marco = Rect4.porDefecto;

  /// 'campo', 'oficina' o vacío si aún no se eligió.
  String modo = '';

  /// Quién usa la app en campo. Se escribe una sola vez.
  String tecnicoDni = '';
  String tecnicoNombre = '';
  Firma? firmaTecnico;

  /// El número más alto que se usó en una boleta ya eliminada.
  String ultimoNumero = '';

  void recordarNumero(String n) {
    if ((int.tryParse(n) ?? 0) <= (int.tryParse(ultimoNumero) ?? 0)) return;
    ultimoNumero = n;
    _guardar();
  }

  /// Distrito con candado. Vacío si no hay.
  String distritoFijo = '';

  /// Trabajos que se marcan solos en cada boleta efectiva.
  Set<String> trabajosFijos = {};

  Future<void>? _carga;

  File get _archivo => File(
    '${LoteService.carpetaDatos()!.path}${Platform.pathSeparator}'
    'preferencias.json',
  );

  /// Lee una sola vez; quien la pida mientras tanto espera la misma lectura.
  Future<void> cargar() => _carga ??= _leer();

  Future<void> _leer() async {
    try {
      if (!await _archivo.exists()) return;
      final j = jsonDecode(await _archivo.readAsString()) as Map;
      iluminar = j['iluminar'] as bool? ?? true;
      modo = j['modo'] as String? ?? '';
      tecnicoDni = j['tecnicoDni'] as String? ?? '';
      tecnicoNombre = j['tecnicoNombre'] as String? ?? '';
      firmaTecnico = Firma.deJson(j['firmaTecnico']);
      ultimoNumero = j['ultimoNumero'] as String? ?? '';
      distritoFijo = j['distritoFijo'] as String? ?? '';
      trabajosFijos = Set<String>.from(j['trabajosFijos'] as List? ?? const []);
      CatalogoService.propios
        ..clear()
        ..addAll([
          for (final m in j['materiales'] as List? ?? const [])
            MaterialCatalogo.deJson(m as Map<String, dynamic>),
        ]);
      CatalogoService.factorK =
          (j['factorK'] as num?)?.toDouble() ?? CatalogoService.factorKSugerido;
      CatalogoService.ajustes
        ..clear()
        ..addAll({
          for (final e in (j['precios'] as Map? ?? const {}).entries)
            '${e.key}': AjustePrecio.deJson(e.value as Map<String, dynamic>),
        });
      CatalogoService.baremosPropios
        ..clear()
        ..addAll([
          for (final b in j['baremos'] as List? ?? const [])
            BaremoCatalogo.deJson(b as Map<String, dynamic>),
        ]);
      final v = [
        for (final e in j['marco'] as List? ?? const []) (e as num).toDouble(),
      ];
      if (v.length == 4) marco = Rect4(v[0], v[1], v[2], v[3]);
      notifyListeners();
    } catch (e) {
      debugPrint('No se pudieron leer las preferencias: $e');
    }
  }

  /// Vuelve a leer del disco (al entrar o salir de los ejemplos).
  Future<void> recargar() async {
    iluminar = true;
    marco = Rect4.porDefecto;
    tecnicoDni = tecnicoNombre = '';
    firmaTecnico = null;
    distritoFijo = '';
    ultimoNumero = '';
    trabajosFijos = {};
    CatalogoService.propios.clear();
    CatalogoService.baremosPropios.clear();
    CatalogoService.ajustes.clear();
    CatalogoService.factorK = CatalogoService.factorKSugerido;
    final m = modo;
    _carga = null;
    await cargar();
    modo = m;
    notifyListeners();
  }

  Future<void> cambiar({
    bool? iluminar,
    Rect4? marco,
    String? modo,
    String? tecnicoDni,
    String? tecnicoNombre,
    Firma? firmaTecnico,
    String? distritoFijo,
    Set<String>? trabajosFijos,
  }) {
    this.iluminar = iluminar ?? this.iluminar;
    this.marco = marco ?? this.marco;
    this.modo = modo ?? this.modo;
    this.tecnicoDni = tecnicoDni ?? this.tecnicoDni;
    this.tecnicoNombre = tecnicoNombre ?? this.tecnicoNombre;
    this.firmaTecnico = firmaTecnico ?? this.firmaTecnico;
    this.distritoFijo = distritoFijo ?? this.distritoFijo;
    this.trabajosFijos = trabajosFijos ?? this.trabajosFijos;
    return _guardar();
  }

  /// Agrega un material que no está en el catálogo. Devuelve un mensaje si no
  /// se puede.
  String? agregarMaterial(MaterialCatalogo m) {
    if (CatalogoService.material(m.matricula) != null) {
      return 'Ya existe un material con el código ${m.matricula}.';
    }
    CatalogoService.propios.add(m);
    _guardar();
    return null;
  }

  void quitarMaterial(String codigo) {
    CatalogoService.propios.removeWhere((m) => m.matricula == codigo);
    CatalogoService.ajustes.remove('m:$codigo');
    _guardar();
  }

  /// Agrega un baremo que no está en el catálogo. Devuelve un mensaje si no
  /// se puede.
  String? agregarBaremo(BaremoCatalogo b) {
    if (CatalogoService.baremo(b.codigo) != null) {
      return 'Ya existe un baremo con el código ${b.codigo}.';
    }
    CatalogoService.baremosPropios.add(b);
    _guardar();
    return null;
  }

  /// Cambia los precios. Lo que no se pasa, se queda igual.
  Future<void> ponerPrecios({
    Map<String, AjustePrecio>? ajustes,
    double? factorK,
    List<BaremoCatalogo> baremos = const [],
    List<MaterialCatalogo> materiales = const [],
  }) {
    if (ajustes != null) {
      CatalogoService.ajustes
        ..clear()
        ..addAll(ajustes);
    }
    CatalogoService.factorK = factorK ?? CatalogoService.factorK;
    CatalogoService.baremosPropios.addAll(baremos);
    CatalogoService.propios.addAll(materiales);
    return _guardar();
  }

  /// Recuerda los precios de este momento y devuelve cómo volver a ellos.
  VoidCallback fotoDePrecios() {
    final ajustes = {...CatalogoService.ajustes};
    final baremos = [...CatalogoService.baremosPropios];
    final materiales = [...CatalogoService.propios];
    final k = CatalogoService.factorK;
    return () {
      CatalogoService.baremosPropios.clear();
      CatalogoService.propios.clear();
      ponerPrecios(
        ajustes: ajustes,
        factorK: k,
        baremos: baremos,
        materiales: materiales,
      );
    };
  }

  void cambiarBaremo(BaremoCatalogo b) {
    CatalogoService.ajustes.remove('b:${b.codigo}');
    final l = CatalogoService.baremosPropios;
    final i = l.indexWhere((x) => x.codigo == b.codigo);
    if (i < 0) return;
    l[i] = b;
    _guardar();
  }

  void quitarBaremo(String codigo) {
    CatalogoService.baremosPropios.removeWhere((b) => b.codigo == codigo);
    CatalogoService.ajustes.remove('b:$codigo');
    _guardar();
  }

  Future<void> _guardar() async {
    notifyListeners();
    try {
      await _archivo.parent.create(recursive: true);
      await _archivo.writeAsString(
        jsonEncode({
          'iluminar': iluminar,
          'modo': modo,
          'tecnicoDni': tecnicoDni,
          'tecnicoNombre': tecnicoNombre,
          if (firmaTecnico != null) 'firmaTecnico': firmaTecnico!.toJson(),
          'materiales': [for (final m in CatalogoService.propios) m.toJson()],
          'ultimoNumero': ultimoNumero,
          'distritoFijo': distritoFijo,
          'trabajosFijos': trabajosFijos.toList(),
          'factorK': CatalogoService.factorK,
          'precios': {
            for (final e in CatalogoService.ajustes.entries)
              e.key: e.value.toJson(),
          },
          'baremos': [
            for (final b in CatalogoService.baremosPropios) b.toJson(),
          ],
          'marco': [marco.x, marco.y, marco.ancho, marco.alto],
        }),
      );
    } catch (e) {
      debugPrint('No se pudieron guardar las preferencias: $e');
    }
  }
}

class Rect4 {
  final double x, y, ancho, alto;
  const Rect4(this.x, this.y, this.ancho, this.alto);

  /// Márgenes de la boleta de ejemplo (página de 701 × 841 unidades).
  static const porDefecto = Rect4(26 / 701, 19 / 841, 645 / 701, 795 / 841);
}

/// Posición de cada dato en el formato «Notificación de inspección»:
/// izquierda, centro vertical y ancho, en un recuadro de 645 × 795 unidades.
/// Los datos que el formato no tiene no están aquí y no se iluminan.
class PosicionDato {
  final double x, y, ancho, alto;
  const PosicionDato(this.x, this.y, this.ancho, [this.alto = 16]);

  static const anchoFormato = 645.0, altoFormato = 795.0;

  static const _filas = {
    'serie': 184.0, 'medidor': 200.5, 'marca': 217.0, 'estado': 233.0, //
    'factor': 250.0, 'capacidad': 266.0, 'amperaje': 282.0,
    'tipo_modelo': 299.0, 'fase': 315.0, 'sellos': 332.0,
  };

  static const _sueltos = {
    'boleta': PosicionDato(371, 41, 264, 60),
    'suministro': PosicionDato(3, 58, 172),
    'cliente': PosicionDato(180, 58, 174),
    'direccion': PosicionDato(3, 75, 351),
    'distrito': PosicionDato(3, 92, 172),
    'orden': PosicionDato(3, 109, 172),
    'fecha': PosicionDato(3, 126, 172),
    'hora': PosicionDato(180, 126, 174),
    'interruptor_marca': PosicionDato(3, 367, 172),
    'interruptor_tipo': PosicionDato(180, 389, 174),
    'interruptor_amperaje': PosicionDato(3, 389, 172),
    'carga_r': PosicionDato(1, 425, 113),
    'carga_s': PosicionDato(116, 425, 127),
    'carga_t': PosicionDato(245, 425, 111),
    'aislamiento_valor': PosicionDato(112, 494, 120),
    'suministro_izq': PosicionDato(3, 531, 178),
    'suministro_der': PosicionDato(186, 531, 168),
    'medidor_izq': PosicionDato(3, 560, 178, 34),
    'medidor_der': PosicionDato(186, 560, 168, 34),
    'caja_conforme': PosicionDato(3, 611, 351, 20),
    'tapa_conforme': PosicionDato(3, 635, 351, 20),
    'cerradura_conforme': PosicionDato(3, 658, 351, 20),
    'caja_cerrada': PosicionDato(3, 682, 351, 20),
    'observaciones': PosicionDato(371, 190, 264, 190),
    'usuario_nombre': PosicionDato(371, 420, 264, 22),
    'usuario_dni': PosicionDato(371, 446, 264, 22),
    'parentesco': PosicionDato(371, 472, 264, 22),
    'tecnico_dni': PosicionDato(371, 600, 264, 22),
    'tecnico_nombre': PosicionDato(371, 574, 264, 22),
  };

  static PosicionDato? de(String id) {
    final suelto = _sueltos[id];
    if (suelto != null) return suelto;
    for (final (fin, x, ancho) in const [
      ('_encontrado', 104.0, 127.0),
      ('_instalado', 233.0, 123.0),
    ]) {
      if (!id.endsWith(fin)) continue;
      final y = _filas[id.substring(0, id.length - fin.length)];
      if (y != null) return PosicionDato(x, y, ancho);
    }
    return null;
  }
}
