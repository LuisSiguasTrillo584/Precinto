import 'dart:io';

import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:precinto/models/catalogo.dart';
import 'package:precinto/services/catalogo_service.dart';
import 'package:precinto/services/ejemplos_service.dart';
import 'package:precinto/services/importador_precios.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/services/preferencias_service.dart';
import 'package:precinto/services/reglas_trabajo.dart';
import 'package:precinto/services/tarifas.dart';

/// Un Excel de tarifas inventado, con la forma de una liquidación.
List<int> excelDePrecios() {
  final l = xl.Excel.createExcel();
  void fila(String hoja, List<Object?> v) => l.appendRow(hoja, [
    for (final x in v)
      switch (x) {
        null => null,
        final num n => xl.DoubleCellValue(n.toDouble()),
        _ => xl.TextCellValue('$x'),
      },
  ]);
  fila('BAREMOS', [
    'COD_SCO ', 'DESCRIPCION', 'PRECIO UNITARIO  \nBASE LICITACION \nS/.', //
    'FACTOR K (0.90)', 'Prestación', 'Columna1',
  ]);
  fila('BAREMOS', [
    'ZZ01',
    'CAMBIO/REPOSICIÓN DE MEDIDOR MONOFÁSICO ELECTRÓNICO',
    200,
    180,
    'x',
    'MEDIDOR',
  ]);
  fila('BAREMOS', ['ZZ99', 'CABLEADO Y TENDIDO', 10, 9, 'x', null]);
  fila('MATRICULAS', [
    'MATRICULA ', 'MATERIAL', 'Unidad de Medida', 'PRECIO', //
    'Propietario de Material', 'Columna1',
  ]);
  fila('MATRICULAS', [
    700001,
    'TORNILLO AºGºAUTOROSC. #10 3/4"',
    'Unidad',
    0.5,
    'Contratista',
    null,
  ]);
  fila('MATRICULAS', [
    700002,
    'MEDIDOR LCD 3P.220V.15(120)A.3H.XX-01F - Seriado',
    'Unidad',
    300,
    'Distribuidora',
    'MEDIDOR',
  ]);
  fila('Otra hoja', ['no', 'importa']);
  return l.encode()!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final prefs = PreferenciasService.instancia;
  setUp(() async {
    LoteService.carpetaDePrueba = Directory.systemTemp.createTempSync(
      'precinto_precios',
    );
    await prefs.recargar();
  });

  test(
    'el costo es precio base por factor K, y el material va por cantidad',
    () {
      final b = EjemplosService.boletas()[0]; // MED, CER, MIC
      expect(b.costoManoObra, closeTo((50 + 20 + 15) * .88, .001));
      // 40 medidor + 1 precinto + 0,3 tornillos + 3 cerradura + 4 mica
      expect(b.costoMateriales, closeTo(48.3, .001));
      final visita = EjemplosService.boletas()[3];
      expect(visita.costoManoObra, closeTo(8.8, .001));
      expect(visita.costoMateriales, 0);
      expect(soles(1234567.5), 'S/\u00a01\u00a0234\u00a0567.50');
    },
  );

  test('las cuentas del lote cuadran con las filas del Excel', () {
    final lote = EjemplosService.boletas();
    final c = CuentasLote(lote);
    final deFilas = [
      for (final b in lote)
        for (final f in b.filasMO) (f[19] as num? ?? 0).toDouble(),
    ].fold<double>(0, (s, x) => s + x);
    expect(c.manoObra, closeTo(deFilas, .01));
    expect(c.tecnicos.single.boletas, 5);
    expect(c.tecnicos.single.noEfectivas, 1);
    expect(c.comparaciones.every((x) => x.diferencia == 0), isTrue);
    lote[2].trabajo.materiales.remove('MT-401');
    final d = CuentasLote(lote).comparaciones.where((x) => x.diferencia != 0);
    expect(d.single.categoria, 'CERRADURA');
    expect(d.single.tipoTrabajo, 'DEFICIENCIAS');
    expect(d.single.diferencia, -1);
  });

  test('lee precios por descripción y no mezcla los inventados', () async {
    final p = leerPreciosDeExcel(excelDePrecios());
    expect(p.factorK, .9);
    expect(p.baremos.length, 2);
    final volver = prefs.fotoDePrecios();
    final mensaje = await aplicarPrecios(p);
    expect(mensaje, contains('1 no estaban y se agregaron'));
    final med = CatalogoService.baremo('SRV01')!;
    expect((med.precio, med.codigoOficial), (200, 'ZZ01'));
    expect(CatalogoService.baremo('SRV06')!.precio, 0, reason: 'sin precio');
    expect(CatalogoService.baremo('ZZ99')!.precio, 10);
    expect(CatalogoService.material('MT-605')!.precioUnitario, .5);
    expect(CatalogoService.material('MT-604')!.precioUnitario, 0);
    expect(CatalogoService.material('MT-102')!.codigoOficial, '700002');

    final b = EjemplosService.boletas()[0];
    expect(b.filasMO.first[16], 'ZZ01');
    expect(b.filasMO.first[19], 180);
    expect(CuentasLote([b]).sinPrecio, ['SRV07', 'SRV09']);

    // Volver a cargar el mismo archivo no duplica nada
    final n = CatalogoService.obtenerBaremos().length;
    expect(await aplicarPrecios(p), isNot(contains('se agregaron')));
    expect(CatalogoService.obtenerBaremos().length, n);

    await Future<void>.delayed(const Duration(milliseconds: 100));
    await prefs.recargar();
    expect(CatalogoService.baremo('SRV01')!.precio, 200, reason: 'se recuerda');
    expect(CatalogoService.factorK, .9);
    volver();
    expect(CatalogoService.baremo('SRV01')!.precio, 50);
    expect(CatalogoService.baremo('ZZ99'), isNull);
    expect(CatalogoService.factorK, .88);
  });

  test('una boleta conserva su precio aunque cambie la tarifa', () async {
    final b = BoletaDigitada.fromJson(
      EjemplosService.boletas()[0].conPreciosDeHoy().toJson(),
    );
    final antes = b.costoManoObra;
    await prefs.ponerPrecios(
      ajustes: {'b:SRV01': const AjustePrecio(500)},
      factorK: 1,
    );
    expect(b.costoManoObra, antes);
    final hoy = Tarifa.de(b.trabajo, b.contexto);
    expect(b.tarifa!.distinta(hoy), isTrue);
    expect(b.conPreciosDeHoy().costoManoObra, 535);
    expect(hoy.conservando(b.tarifa).costoBaremo('SRV01'), 44);
  });

  test('el Excel trae PRODUCCION y RESUMEN', () {
    final lote = EjemplosService.boletas();
    final l = xl.Excel.decodeBytes(exportarLote(lote));
    final prod = l.tables['PRODUCCION']!, res = l.tables['RESUMEN']!;
    final c = CuentasLote(lote);
    expect(
      double.parse('${prod.rows.last.last!.value}'),
      closeTo(c.manoObra, .001),
    );
    expect('${res.rows.first.first!.value}', 'MANTENIMIENTO ORM');
    final cerr = res.rows[2].map((x) => '${x?.value}').take(4).toList();
    expect(cerr, ['CERRADURA', '3', '3', '0']);
    final bol = l.tables['BOLETAS']!;
    expect(bol.rows.first.length, bol.rows[1].length);
  });

  test('las medidas tienen que coincidir', () {
    expect(parecido('CABLE TW 1X4 MM2', 'CABLE TW 1X6 MM2'), 0);
    expect(parecido('MURETE', 'Murete.'), 1);
    expect(nombreBaremo('SRV11'), 'Murete');
  });
}
