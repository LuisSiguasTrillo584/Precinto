import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';

import 'package:excel/excel.dart' as xl;
import 'package:flutter/foundation.dart';

import 'lote_service.dart';

/// Datos de una orden de trabajo de la hoja «Órdenes».
class OrdenTrabajo {
  final String suministro;
  final String orden;
  final String tdc;
  final String fase;
  final String cliente;
  final String distrito;
  final String direccion;
  final String medidor;
  final String marca;
  final String modelo;
  final String sed;

  Map<String, String> toJson() => {
    'suministro': suministro, 'orden': orden, 'tdc': tdc, 'fase': fase, //
    'cliente': cliente, 'distrito': distrito, 'direccion': direccion,
    'medidor': medidor, 'marca': marca, 'modelo': modelo, 'sed': sed,
  };

  factory OrdenTrabajo.deJson(Map<String, dynamic> j) {
    String v(String k) => j[k] as String? ?? '';
    return OrdenTrabajo(
      suministro: v('suministro'),
      orden: v('orden'),
      tdc: v('tdc'), //
      fase: v('fase'),
      cliente: v('cliente'),
      distrito: v('distrito'),
      direccion: v('direccion'),
      medidor: v('medidor'),
      marca: v('marca'),
      modelo: v('modelo'),
      sed: v('sed'),
    );
  }

  const OrdenTrabajo({
    required this.suministro,
    this.orden = '',
    this.tdc = '',
    this.fase = '',
    this.cliente = '',
    this.distrito = '',
    this.direccion = '',
    this.medidor = '',
    this.marca = '',
    this.modelo = '',
    this.sed = '',
  });
}

class PersonaOperativa {
  final String dni;
  final String nombre;
  final String razonSocial;
  const PersonaOperativa(this.dni, this.nombre, this.razonSocial);
}

class DatosImportados {
  final Map<String, OrdenTrabajo> ordenes;
  final Map<String, PersonaOperativa> personal;
  final String archivo;
  const DatosImportados(this.ordenes, this.personal, this.archivo);
}

/// Quita tildes y signos para comparar encabezados aunque vengan dañados.
String _clave(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

String _texto(xl.Data? d) {
  final v = d?.value;
  if (v == null) return '';
  var s = v.toString().trim();
  if (RegExp(r'^\d+\.0$').hasMatch(s)) s = s.substring(0, s.length - 2);
  return s;
}

/// Algunos programas (Google Sheets, LibreOffice, Python) guardan las rutas
/// de las hojas como "/xl/worksheets/..." y la librería de Excel no las
/// encuentra. Aquí se dejan como las guarda Excel ("worksheets/...").
List<int> normalizarXlsx(List<int> bytes) {
  const rutaRels = 'xl/_rels/workbook.xml.rels';
  final zip = ZipDecoder().decodeBytes(bytes);
  final rels = zip.findFile(rutaRels);
  if (rels == null) return bytes;
  final texto = utf8.decode(rels.content as List<int>);
  if (!texto.contains('Target="/xl/')) return bytes;
  final corregido = utf8.encode(texto.replaceAll('Target="/xl/', 'Target="'));
  final nuevo = Archive();
  for (final f in zip.files) {
    if (f.name == rutaRels) {
      nuevo.addFile(ArchiveFile(f.name, corregido.length, corregido));
    } else {
      nuevo.addFile(f);
    }
  }
  return ZipEncoder().encode(nuevo) ?? bytes;
}

/// Lee las hojas «Órdenes» y «PERSONAL OPERATIVO» de un Excel de la
/// liquidación. Solo lee: nunca modifica el archivo.
DatosImportados leerDatosDeExcel(List<int> bytes, String nombreArchivo) {
  final libro = xl.Excel.decodeBytes(normalizarXlsx(bytes));
  final ordenes = <String, OrdenTrabajo>{};
  final personal = <String, PersonaOperativa>{};

  for (final entrada in libro.tables.entries) {
    final nombreHoja = _clave(entrada.key);
    final filas = entrada.value.rows;
    if (filas.isEmpty) continue;

    // La hoja de órdenes se reconoce por sus columnas, no por su nombre
    final enc = filas.first.map((d) => _clave(_texto(d))).toList();
    if (enc.contains('medidor') && enc.any((c) => c.contains('externo'))) {
      int col(bool Function(String) f) => enc.indexWhere(f);
      final cSum = col((h) => h.contains('cliente') && !h.contains('nombre'));
      final cOrden = col((h) => h.contains('externo'));
      final cTdc = col((h) => h.contains('tdc') && !h.contains('externo'));
      final cFase = col((h) => h == 'fase');
      final cNom = col((h) => h.contains('nombre'));
      final cZona = col((h) => h == 'zona');
      final cDir = col((h) => h.contains('direcci'));
      final cMed = col((h) => h == 'medidor');
      final cMarca = col((h) => h == 'marca');
      final cMod = col((h) => h == 'modelo');
      final cSed = col((h) => h == 'sed');
      if (cSum < 0) continue;
      String t(List<xl.Data?> f, int c) =>
          c >= 0 && c < f.length ? _texto(f[c]) : '';
      for (final f in filas.skip(1)) {
        final sum = t(f, cSum);
        if (sum.isEmpty) continue;
        ordenes[sum] = OrdenTrabajo(
          suministro: sum,
          orden: t(f, cOrden),
          tdc: t(f, cTdc),
          fase: t(f, cFase),
          cliente: t(f, cNom).replaceAll(RegExp(r'\s*\.\s*$'), ''),
          distrito: t(f, cZona),
          direccion: t(f, cDir).replaceAll(RegExp(r'\s+'), ' '),
          medidor: t(f, cMed),
          marca: t(f, cMarca),
          modelo: t(f, cMod),
          sed: t(f, cSed),
        );
      }
    }

    if (nombreHoja.contains('personaloperativo')) {
      final cDni = enc.indexOf('dni');
      final cNom = enc.indexWhere((h) => h.contains('operario'));
      final cRaz = enc.indexWhere((h) => h.contains('razonsocial'));
      if (cDni < 0 || cNom < 0) continue;
      for (final f in filas.skip(1)) {
        var dni = cDni < f.length ? _texto(f[cDni]) : '';
        if (dni.isEmpty) continue;
        dni = dni.padLeft(8, '0');
        personal[dni] = PersonaOperativa(
          dni,
          cNom < f.length ? _texto(f[cNom]) : '',
          cRaz >= 0 && cRaz < f.length ? _texto(f[cRaz]) : '',
        );
      }
    }
  }
  return DatosImportados(ordenes, personal, nombreArchivo);
}

/// Guarda en memoria las órdenes y el personal importados.
class DatosOficina extends ChangeNotifier {
  DatosOficina._();
  static final DatosOficina instancia = DatosOficina._();

  Map<String, OrdenTrabajo> ordenes = {};
  Map<String, PersonaOperativa> personal = {};
  String archivo = '';
  bool cargando = false;

  /// Hasta aquí se recuerdan al cerrar: son las órdenes de un día. Un listado
  /// más grande es el padrón completo y no conviene dejarlo guardado.
  static const maximoParaRecordar = 500;

  File get _archivo => File(
    '${LoteService.carpetaDatos()!.path}${Platform.pathSeparator}'
    'ordenes_del_dia.json',
  );

  /// El personal va aparte: se recuerda aunque el listado de órdenes sea
  /// grande y se olvide.
  File get _archivoPersonal => File(
    '${LoteService.carpetaDatos()!.path}${Platform.pathSeparator}'
    'personal.json',
  );

  Future<void> _guardarPersonal() async {
    try {
      final f = _archivoPersonal;
      final texto = jsonEncode([
        for (final p in personal.values) [p.dni, p.nombre, p.razonSocial],
      ]);
      await f.parent.create(recursive: true);
      await f.writeAsString(texto);
    } catch (e) {
      debugPrint('No se pudo guardar el personal: $e');
    }
  }

  /// Agrega a un técnico o cambia sus datos.
  void ponerPersona(PersonaOperativa p) {
    personal = {...personal, p.dni: p};
    notifyListeners();
    _guardarPersonal();
  }

  void quitarPersona(String dni) {
    personal = {...personal}..remove(dni);
    notifyListeners();
    _guardarPersonal();
  }

  bool get seRecuerdan =>
      ordenes.isNotEmpty && ordenes.length <= maximoParaRecordar;

  void usar(List<OrdenTrabajo> o, List<PersonaOperativa> p, String nombre) {
    ordenes = {for (final x in o) x.suministro: x};
    personal = {for (final x in p) x.dni: x};
    archivo = nombre;
    notifyListeners();
  }

  Future<void> guardar() async {
    await _guardarPersonal();
    try {
      if (!seRecuerdan) {
        if (await _archivo.exists()) await _archivo.delete();
        return;
      }
      await _archivo.parent.create(recursive: true);
      await _archivo.writeAsString(
        jsonEncode({
          'archivo': archivo,
          'ordenes': [for (final o in ordenes.values) o.toJson()],
        }),
      );
    } catch (e) {
      debugPrint('No se pudieron guardar las órdenes: $e');
    }
  }

  Future<void> cargar() async {
    try {
      final hayPersonal = await _archivoPersonal.exists();
      final j = await _archivo.exists()
          ? jsonDecode(await _archivo.readAsString()) as Map
          : const {};
      final gente = hayPersonal
          ? jsonDecode(await _archivoPersonal.readAsString()) as List
          : j['personal'] as List? ?? const [];
      usar(
        [
          for (final o in j['ordenes'] as List? ?? const [])
            OrdenTrabajo.deJson(o as Map<String, dynamic>),
        ],
        [
          for (final p in gente)
            PersonaOperativa('${(p as List)[0]}', '${p[1]}', '${p[2]}'),
        ],
        j['archivo'] as String? ?? '',
      );
    } catch (e) {
      debugPrint('No se pudieron leer las órdenes: $e');
    }
  }

  Future<String> importar(String ruta) async {
    cargando = true;
    notifyListeners();
    try {
      final bytes = await File(ruta).readAsBytes();
      final nombre = ruta.split(Platform.pathSeparator).last;
      final datos = await compute(
        (List<Object> a) => leerDatosDeExcel(a[0] as List<int>, a[1] as String),
        <Object>[bytes, nombre],
      );
      if (datos.ordenes.isEmpty && datos.personal.isEmpty) {
        return 'El archivo no tiene las hojas «Órdenes» ni «PERSONAL OPERATIVO».';
      }
      if (datos.ordenes.isNotEmpty) ordenes = datos.ordenes;
      if (datos.personal.isNotEmpty) {
        // Lo agregado a mano se conserva; el Excel actualiza al que se repite
        personal = {...personal, ...datos.personal};
      }
      archivo = datos.archivo;
      await guardar();
      return 'Listo: ${datos.ordenes.length} órdenes y '
          '${datos.personal.length} personas de $nombre.';
    } catch (e) {
      return 'No se pudo leer el archivo: $e';
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  OrdenTrabajo? orden(String suministro) => ordenes[suministro.trim()];

  PersonaOperativa? persona(String dni) => personal[dni.trim().padLeft(8, '0')];
}
