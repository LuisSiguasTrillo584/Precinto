import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:precinto/models/catalogo.dart';
import 'package:precinto/models/firma.dart';
import 'package:precinto/modules/lote/lote_screen.dart';
import 'package:precinto/services/catalogo_service.dart';
import 'package:precinto/services/ejemplos_service.dart';
import 'package:precinto/services/importador_excel.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/services/preferencias_service.dart';
import 'package:precinto/services/reglas_trabajo.dart';
import 'package:precinto/services/resumen_cliente.dart';
import 'package:precinto/theme/app_theme.dart';
import 'package:precinto/widgets/inspection_form_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lote = LoteService.instancia;
  final prefs = PreferenciasService.instancia;
  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('precinto_campo');
    LoteService.carpetaDePrueba = dir;
    LoteService.enEjemplos = false;
    await lote.recargar();
    await prefs.recargar();
  });
  tearDown(() async {
    LoteService.enEjemplos = false;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('la firma se guarda y se lee igual', () {
    final f = EjemplosService.firma(1);
    expect(f.vacia, isFalse);
    expect(Firma.deJson(f.toJson())!.toJson(), f.toJson());
    expect(Firma.deJson('basura'), isNull);
  });

  test('los números de campo no chocan entre técnicos', () async {
    await prefs.cambiar(tecnicoDni: '11111123');
    expect(lote.siguienteNumero(), '9123001');
    await prefs.cambiar(tecnicoDni: '11111456');
    expect(lote.siguienteNumero(), '9456001');
    await prefs.cambiar(tecnicoDni: '11111111');
    await lote.reemplazar(EjemplosService.boletas());
    expect(lote.siguienteNumero(), '9111006');
  });

  test('el número de una boleta eliminada no se repite', () async {
    await prefs.cambiar(tecnicoDni: '11111111');
    await lote.reemplazar(EjemplosService.boletas());
    prefs.recordarNumero('9111005');
    await lote.quitar(lote.boletas.last.id);
    expect(lote.siguienteNumero(), '9111006');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await prefs.recargar();
    expect(prefs.ultimoNumero, '9111005');
  });

  test('entregar, cerrar lote y conservar el trabajo del técnico', () async {
    await lote.reemplazar(EjemplosService.boletas());
    expect(lote.deOficina.length, 2);
    expect(lote.sinEntregar.length, 3);
    await lote.cerrarLote();
    expect(lote.deOficina, isEmpty);
    expect(lote.deCampo.length, 5);
    await lote.recargar();
    expect(lote.deCampo.length, 5, reason: 'queda en el disco');
  });

  test('un archivo de campo llega completo y no repite', () async {
    final m = MaterialCatalogo.deJson({
      'codigo': 'PROPIO-X',
      'nombre': 'Canaleta',
      'unidad': 'Metro',
    });
    prefs.agregarMaterial(m);
    final texto = empaquetar(EjemplosService.boletas());
    prefs.quitarMaterial('PROPIO-X');
    final r = await recibirDeCampo(texto);
    expect(r.nuevas.length, 5);
    expect(lote.deOficina.length, 5);
    expect(lote.deOficina.first.firmaCliente, isNotNull);
    expect(CatalogoService.material('PROPIO-X')?.nombre, 'Canaleta');
    final otra = await recibirDeCampo(texto);
    expect(otra.nuevas, isEmpty);
    expect(lote.boletas.length, 5);
    expect(() => desempaquetar('hola'), throwsFormatException);
    expect(
      () => desempaquetar('{"precinto":1,"boletas":[{}]}'),
      throwsFormatException,
    );
  });

  test('clasifica según lo que se hizo', () {
    final c = [
      for (final b in EjemplosService.boletas()) b.trabajo.clasificacion,
    ];
    expect(c, [
      mantenimientoOrm,
      mantenimientoOrm,
      deficiencias,
      noEfectivo,
      mantenimientoOrm,
    ]);
    expect(TrabajoRealizado().clasificacion, '');
  });

  test(
    'un baremo propio se cobra, viaja con el archivo y se recuerda',
    () async {
      const nuevo = BaremoCatalogo(
        id: 'X1',
        codigo: 'X1',
        actividad: 'TRASLADO',
        precio: 33.5,
        categoria: 'OTROS',
      );
      expect(prefs.agregarBaremo(nuevo), isNull);
      expect(prefs.agregarBaremo(nuevo), contains('Ya existe'));
      final b = EjemplosService.boletas()[2];
      b.trabajo.baremosExtra.add('X1');
      expect(b.filasMO.last, containsAll(['X1', 'TRASLADO', 29.48]));
      expect(b.filasMO.last.length, columnasManoObra.length);
      final copia = BoletaDigitada.fromJson(b.toJson());
      expect(copia.trabajo.baremosExtra, {'SRV12', 'X1'});
      final texto = empaquetar([b]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await prefs.recargar();
      expect(CatalogoService.baremo('X1')?.precio, 33.5);
      prefs.quitarBaremo('X1');
      await recibirDeCampo(texto);
      expect(CatalogoService.baremo('X1')?.actividad, 'TRASLADO');
    },
  );

  test('el tipo sale de si se cambió el medidor, con sus materiales', () {
    const c = ContextoTrabajo();
    final t = TrabajoRealizado(resultado: Resultado.realizado);
    t.alternarActividad('CER', c);
    expect(t.tipoTrabajo, tipoDeficiencias);
    expect(t.materiales.keys, containsAll(['MT-401', 'MT-402']));
    t.alternarActividad('MED', c.conTipo(t.tipoTrabajo));
    expect(t.tipoTrabajo, tipoOrm);
    expect(t.materiales.containsKey('MT-402'), isFalse);
    t.alternarActividad('MED', c.conTipo(t.tipoTrabajo));
    expect(t.tipoTrabajo, tipoDeficiencias);
    expect(t.materiales.keys.toSet(), {'MT-401', 'MT-402'});
  });

  test('lo fijo se marca solo y se recuerda', () async {
    final t = TrabajoRealizado(resultado: Resultado.realizado)
      ..alternarAdicional('Rotulado')
      ..alternarAdicional('Limpieza')
      ..alternarActividad('MIC', const ContextoTrabajo())
      ..alternarActividad('MED', const ContextoTrabajo());
    expect(t.fijables, {'MIC', 'Rotulado', 'Limpieza'});
    await prefs.cambiar(trabajosFijos: t.fijables, distritoFijo: 'COMAS');
    await prefs.recargar();
    expect(prefs.distritoFijo, 'COMAS');
    final otra = TrabajoRealizado(resultado: Resultado.realizado)
      ..aplicarFijos(prefs.trabajosFijos, const ContextoTrabajo());
    expect(otra.fijables, t.fijables);
    expect(otra.tipoTrabajo, tipoDeficiencias);
    expect(otra.materiales['MT-501'], 1);
    // Si ya hay algo marcado, no se mete
    final mia = TrabajoRealizado(resultado: Resultado.realizado)
      ..alternarAdicional('Pintado')
      ..aplicarFijos(prefs.trabajosFijos, const ContextoTrabajo());
    expect(mia.fijables, {'Pintado'});
  });

  test('avisa si el distrito fijo no es el de la orden', () {
    final a = revisarMedidor({
      'distrito': 'COMAS',
      'distrito_orden': 'LOS OLIVOS',
    }, TrabajoRealizado());
    expect(a.single, contains('LOS OLIVOS'));
  });

  test('la corriente en la tapa viaja, sale en el Excel y al cliente', () {
    final b = BoletaDigitada.fromJson(EjemplosService.boletas()[2].toJson());
    expect(b.trabajo.hallazgos, {corrienteEnTapa});
    expect(b.observacion, contains('Reportar: Corriente en la tapa.'));
    expect(filasReporte([b])[1], containsAll([corrienteEnTapa, '41090']));
    final r = ResumenCliente.deBoleta(b);
    expect(r.medidor, 'Marca SNX · Monofásico · N.º\u00a0612290');
    expect(r.observaciones.single, contains('no la toques'));
    b.trabajo.otroHallazgo = 'Poste inclinado';
    b.trabajo.otroHallazgo = 'Poste muy inclinado';
    expect(b.trabajo.hallazgos, {corrienteEnTapa, 'Poste muy inclinado'});
  });

  test('una limpieza sola avisa que no lleva baremo', () {
    final t = TrabajoRealizado(resultado: Resultado.realizado)
      ..alternarAdicional('Limpieza');
    List<String> avisos() =>
        revisarCoherencia(t, const ContextoTrabajo(), seInstaloMedidor: false);
    expect(avisos().single, contains('no lleva baremo'));
    t.baremosExtra.add('SRV12');
    expect(avisos(), isEmpty);
  });

  test('las boletas de la versión anterior se leen bien', () {
    final j = EjemplosService.boletas()[3].toJson();
    final tr = j['trabajo'] as Map<String, dynamic>;
    tr
      ..remove('baremos')
      ..['motivo'] = 'El cliente no permitió el trabajo';
    final b = BoletaDigitada.fromJson(j);
    expect(b.trabajo.motivo, 'El cliente no autorizó el trabajo');
    expect(motivosNoRealizado, contains(b.trabajo.motivo));
  });

  test('el personal se recuerda aunque las órdenes no', () async {
    final d = DatosOficina.instancia;
    d.usar(const [], const [], '');
    d.ponerPersona(const PersonaOperativa('04444444', 'ANA EJEMPLO', 'X'));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    d.usar(const [], const [], '');
    await d.cargar();
    expect(d.persona('4444444')?.nombre, 'ANA EJEMPLO');
    d.quitarPersona('04444444');
    expect(d.personal, isEmpty);
  });

  test('avisa cuando el medidor no es el de la orden', () {
    final b = EjemplosService.boletas();
    expect(b[0].avisos, isEmpty);
    expect(b[1].avisos, isEmpty);
    expect(b[2].avisos, isEmpty);
    expect(b[3].avisos, isEmpty);
    expect(b[4].avisos.single, contains('no es el de la orden'));
  });

  test('los ejemplos no tocan los datos reales', () async {
    final real = EjemplosService.boletas().first;
    await prefs.cambiar(tecnicoDni: '87654321', tecnicoNombre: 'REAL');
    await lote.reemplazar([real]);
    await EjemplosService.instancia.entrar();
    expect(lote.boletas.length, 5);
    expect(prefs.tecnicoNombre, isNot('REAL'));
    expect(DatosOficina.instancia.ordenes.length, 9);
    expect(
      Directory(EjemplosService.instancia.carpetaEscaneos).listSync().length,
      3,
    );
    await lote.vaciar();
    await EjemplosService.instancia.salir();
    expect(lote.boletas.length, 1);
    expect(prefs.tecnicoNombre, 'REAL');
    expect(DatosOficina.instancia.ordenes, isEmpty);
  });

  testWidgets('no efectiva es sin ningún trabajo, aunque se haya marcado', (
    t,
  ) async {
    t.view.physicalSize = const Size(900, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final b = EjemplosService.boletas()[2];
    await t.runAsync(() => lote.reemplazar([b]));
    final k = GlobalKey<InspectionFormWidgetState>();
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.claro(),
        home: Scaffold(body: InspectionFormWidget(key: k)),
      ),
    );
    k.currentState!.cargarBoleta(b);
    k.currentState!.trabajoActual
      ..resultado = Resultado.noRealizado
      ..motivo = 'Reja soldada';
    await t.pump();
    await t.runAsync(() => k.currentState!.guardarEnLote());
    await t.pump();
    final r = lote.boletas.single;
    expect(r.trabajo.tieneTrabajo, isFalse);
    expect(r.trabajo.materiales, isEmpty);
    expect(r.trabajo.hallazgos, {corrienteEnTapa}, reason: 'se reporta igual');
    final cols = columnasBoleta();
    final fila = filaBoleta(r, cols);
    expect(fila[cols.length + columnasTrabajo.indexOf('MATERIALES')], '');
    expect(fila[cols.length + columnasTrabajo.indexOf('ADICIONALES')], '');
    await t.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('corregir en oficina respeta lo que el cliente firmó', (t) async {
    t.view.physicalSize = const Size(900, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final b = EjemplosService.boletas()[1];
    await t.runAsync(() => lote.reemplazar([b]));
    final k = GlobalKey<InspectionFormWidgetState>();
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.claro(),
        home: Scaffold(body: InspectionFormWidget(key: k)),
      ),
    );
    k.currentState!.cargarBoleta(b);
    await t.pump();
    await t.runAsync(() => k.currentState!.guardarEnLote());
    await t.pump();
    var r = lote.boletas.single;
    expect(r.deCampo, isTrue);
    expect(r.firmaCliente, isNotNull);
    expect(r.corregida, isFalse, reason: 'no cambió nada');

    k.currentState!.cargarBoleta(r);
    k.currentState!.escribirCampo('estado_encontrado', '118407');
    await t.runAsync(() => k.currentState!.guardarEnLote());
    await t.pump();
    r = lote.boletas.single;
    expect(r.corregida, isTrue);
    expect(r.trabajo.resultado, Resultado.realizado);
    await t.pumpAndSettle(const Duration(seconds: 1));
  });
}
