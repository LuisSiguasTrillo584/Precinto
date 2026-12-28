import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/foundation.dart';

import '../models/catalogo.dart';
import 'catalogo_service.dart';
import 'importador_excel.dart';
import 'preferencias_service.dart';

class FilaPrecio {
  final String codigo, descripcion, categoria, unidad, propietario;
  final double precio;
  const FilaPrecio({
    required this.codigo,
    required this.descripcion,
    required this.precio,
    this.categoria = '',
    this.unidad = '',
    this.propietario = '',
  });
}

class PreciosLeidos {
  final List<FilaPrecio> baremos, materiales;
  final double? factorK;
  const PreciosLeidos(this.baremos, this.materiales, this.factorK);
}

/// Deja en el archivo solo las hojas de precios. Las demás pueden tener miles
/// de filas, y no hacen falta para esto.
List<int> _soloPrecios(List<int> bytes) {
  final zip = ZipDecoder().decodeBytes(normalizarXlsx(bytes));
  String texto(String n) {
    final f = zip.findFile(n);
    return f == null ? '' : utf8.decode(f.content as List<int>);
  }

  String? atributo(String etiqueta, String nombre) =>
      RegExp('\\s$nombre="([^"]*)"').firstMatch(etiqueta)?.group(1);
  final destino = {
    for (final m in RegExp(
      '<Relationship [^>]*>',
    ).allMatches(texto('xl/_rels/workbook.xml.rels')))
      atributo(m[0]!, 'Id'): atributo(m[0]!, 'Target'),
  };
  final vaciar = <String>{
    for (final m in RegExp(
      '<sheet [^>]*>',
    ).allMatches(texto('xl/workbook.xml')))
      if (!RegExp(
        r'^\s*(baremos|matr[ií]culas)\s*$',
        caseSensitive: false,
      ).hasMatch(atributo(m[0]!, 'name') ?? ''))
        'xl/${destino[atributo(m[0]!, 'r:id')]}',
  };
  final vacia = utf8.encode(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/'
    'main"><sheetData/></worksheet>',
  );
  final nuevo = Archive();
  for (final f in zip.files) {
    nuevo.addFile(
      vaciar.contains(f.name) ? ArchiveFile(f.name, vacia.length, vacia) : f,
    );
  }
  return ZipEncoder().encode(nuevo) ?? bytes;
}

/// Lee las hojas BAREMOS y MATRICULAS de la liquidación. Solo lee.
PreciosLeidos leerPreciosDeExcel(List<int> bytes) {
  final libro = xl.Excel.decodeBytes(_soloPrecios(bytes));
  final baremos = <FilaPrecio>[], materiales = <FilaPrecio>[];
  double? k;
  String texto(List<xl.Data?> f, int c) {
    if (c < 0 || c >= f.length) return '';
    final s = '${f[c]?.value ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();
    return RegExp(r'^\d+\.0$').hasMatch(s) ? s.substring(0, s.length - 2) : s;
  }

  for (final e in libro.tables.entries) {
    final nombre = _simple(e.key).join();
    final esBaremo = nombre == 'BAREMOS';
    if (!esBaremo && nombre != 'MATRICULAS') continue;
    final filas = e.value.rows;
    if (filas.isEmpty) continue;
    final enc = [
      for (var i = 0; i < filas.first.length; i++)
        _simple(texto(filas.first, i)).join(' '),
    ];
    int col(String que) => enc.indexWhere((h) => h.startsWith(que));
    final cCodigo = col(esBaremo ? 'COD' : 'MATRICULA');
    final cDesc = col(esBaremo ? 'DESCRIPCION' : 'MATERIAL');
    final cPrecio = col('PRECIO');
    if (cCodigo < 0 || cDesc < 0 || cPrecio < 0) continue;
    if (esBaremo) {
      final m = RegExp(r'factor\s*k\D*(\d+[.,]\d+)', caseSensitive: false)
          .firstMatch(
            [
              for (var i = 0; i < enc.length; i++) texto(filas.first, i),
            ].join('|'),
          );
      k = double.tryParse(m?.group(1)?.replaceAll(',', '.') ?? '');
    }
    for (final f in filas.skip(1)) {
      final codigo = texto(f, cCodigo), desc = texto(f, cDesc);
      if (codigo.isEmpty || desc.isEmpty) continue;
      (esBaremo ? baremos : materiales).add(
        FilaPrecio(
          codigo: codigo,
          descripcion: desc,
          precio: double.tryParse(texto(f, cPrecio).replaceAll(',', '.')) ?? 0,
          categoria: texto(f, col('COLUMNA')).toUpperCase(),
          unidad: texto(f, col('UNIDAD')),
          propietario: texto(f, col('PROPIETARIO')),
        ),
      );
    }
  }
  return PreciosLeidos(baremos, materiales, k);
}

List<String> _simple(String s) {
  const con = 'ÁÉÍÓÚÜÑ', sin = 'AEIOUUN';
  final t = s.toUpperCase().split('').map((c) {
    final i = con.indexOf(c);
    return i < 0 ? c : sin[i];
  }).join();
  return t.split(RegExp('[^A-Z0-9]+')).where((x) => x.isNotEmpty).toList();
}

/// Cuánto se parecen dos descripciones (0 a 1). Las medidas tienen que
/// coincidir: un tornillo de 1/2" no es uno de 3/4".
double parecido(String catalogo, String excel) {
  final a = _simple(catalogo), b = _simple(excel);
  Iterable<String> medidas(List<String> x) =>
      x.where((t) => t.contains(RegExp(r'\d')));
  if (!medidas(a).every(b.contains)) return 0;
  final sa = a.toSet(), sb = b.toSet();
  final todas = sa.union(sb).length;
  return todas == 0 ? 0 : sa.intersection(sb).length / todas;
}

/// Une cada fila del Excel con lo que ya hay en el catálogo: primero por
/// código y luego por descripción, de la más parecida a la menos.
Map<String, FilaPrecio> emparejar(
  Map<String, ({String codigo, String descripcion})> catalogo,
  List<FilaPrecio> filas,
) {
  final r = <String, FilaPrecio>{};
  final libres = [...filas];
  for (final e in catalogo.entries) {
    final i = libres.indexWhere(
      (f) => f.codigo.toUpperCase() == e.value.codigo.toUpperCase(),
    );
    if (i >= 0) r[e.key] = libres.removeAt(i);
  }
  final pares = [
    for (final e in catalogo.entries)
      if (!r.containsKey(e.key))
        for (final f in libres)
          (id: e.key, fila: f, p: parecido(e.value.descripcion, f.descripcion)),
  ]..sort((a, b) => b.p.compareTo(a.p));
  for (final x in pares) {
    if (x.p < .7) break;
    if (r.containsKey(x.id) || !libres.contains(x.fila)) continue;
    r[x.id] = x.fila;
    libres.remove(x.fila);
  }
  return r;
}

/// Pone los precios leídos. Lo que el Excel trae y el catálogo no, se agrega;
/// lo que el catálogo trae y el Excel no, queda sin precio: así nunca se
/// mezclan precios inventados con los de verdad.
Future<String> aplicarPrecios(PreciosLeidos p) async {
  final prefs = PreferenciasService.instancia;
  final baremos = emparejar({
    for (final b in CatalogoService.obtenerBaremos())
      b.codigo: (codigo: b.codigoOficial, descripcion: b.actividad),
  }, p.baremos);
  final materiales = emparejar({
    for (final m in CatalogoService.obtenerMateriales())
      m.matricula: (codigo: m.codigoOficial, descripcion: m.descripcion),
  }, p.materiales);
  final ajustes = {...CatalogoService.ajustes};
  void poner(
    String clave,
    FilaPrecio? f, {
    required bool hayHoja,
    required bool propio,
  }) {
    if (f != null) {
      ajustes[clave] = AjustePrecio(f.precio, f.codigo);
    } else if (hayHoja && !propio && !ajustes.containsKey(clave)) {
      ajustes[clave] = const AjustePrecio(0);
    }
  }

  for (final b in CatalogoService.obtenerBaremos()) {
    poner(
      'b:${b.codigo}',
      baremos[b.codigo],
      hayHoja: p.baremos.isNotEmpty,
      propio: CatalogoService.esBaremoPropio(b.codigo),
    );
  }
  for (final m in CatalogoService.obtenerMateriales()) {
    poner(
      'm:${m.matricula}',
      materiales[m.matricula],
      hayHoja: p.materiales.isNotEmpty,
      propio: CatalogoService.esPropio(m.matricula),
    );
  }
  final nuevosB = [
    for (final f in p.baremos)
      if (!baremos.containsValue(f) && CatalogoService.baremo(f.codigo) == null)
        BaremoCatalogo(
          id: f.codigo,
          codigo: f.codigo,
          actividad: f.descripcion.toUpperCase(),
          precio: f.precio,
          categoria: f.categoria.isEmpty ? 'OTROS' : f.categoria,
        ),
  ];
  final nuevosM = [
    for (final f in p.materiales)
      if (!materiales.containsValue(f) &&
          CatalogoService.material(f.codigo) == null)
        MaterialCatalogo(
          id: f.codigo,
          matricula: f.codigo,
          descripcion: f.descripcion,
          propietario: f.propietario,
          unidad: f.unidad.isEmpty ? 'Unidad' : f.unidad,
          precioUnitario: f.precio,
          categoria: f.categoria.isEmpty ? 'OTROS' : f.categoria,
        ),
  ];
  await prefs.ponerPrecios(
    ajustes: ajustes,
    factorK: p.factorK,
    baremos: nuevosB,
    materiales: nuevosM,
  );
  final nuevos = nuevosB.length + nuevosM.length;
  final sin = [
    ...p.baremos,
    ...p.materiales,
  ].where((f) => f.precio <= 0).length;
  return [
    'Precios cargados: ${p.baremos.length} baremos y '
        '${p.materiales.length} materiales',
    if (nuevos > 0) '$nuevos no estaban y se agregaron',
    if (sin > 0) '$sin no traen precio',
    if (p.factorK != null) 'factor K ${p.factorK}',
  ].join(' · ');
}

Future<String> importarPrecios(String ruta) async {
  final PreciosLeidos p;
  try {
    p = await compute(leerPreciosDeExcel, await File(ruta).readAsBytes());
  } catch (e) {
    return 'No se pudo leer el archivo: $e';
  }
  if (p.baremos.isEmpty && p.materiales.isEmpty) {
    return 'El archivo no tiene las hojas «BAREMOS» ni «MATRICULAS» con '
        'precios.';
  }
  return aplicarPrecios(p);
}
