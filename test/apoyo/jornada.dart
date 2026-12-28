import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:precinto/modules/datos/datos_oficina_screen.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/services/reglas_trabajo.dart';
import 'package:precinto/services/tarifas.dart';
import 'package:precinto/widgets/lienzo_firma.dart';

/// Una jornada de campo con toques de verdad, partiendo de los ejemplos:
/// una boleta con cambio de medidor, una visita, avisar a la oficina,
/// entregar y recibir en oficina. La usan las capturas y la app real.
Future<void> jornadaDeCampo(
  WidgetTester t,
  Future<void> Function(String nombre) captura,
) async {
  final lote = LoteService.instancia;

  // Deja que terminen las escrituras a disco y las animaciones
  Future<void> calma() async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> toca(Finder f) async {
    expect(f, findsWidgets);
    await t.ensureVisible(f.first);
    await calma();
    await t.tap(f.first);
    await calma();
  }

  Future<void> clave(String k) => toca(find.byKey(ValueKey(k)));
  Future<void> texto(String x) => toca(find.text(x));
  Future<void> escribe(String id, String v) async {
    final f = find.byKey(ValueKey('campo_$id'));
    await t.ensureVisible(f);
    await calma();
    // Como una persona: toca el campo y escribe. En la app real, si la
    // ventana pierde el foco un instante, Windows no entrega el texto.
    String escrito() => t.widget<TextField>(f).controller!.text;
    for (var i = 0; i < 4; i++) {
      await t.tap(f);
      await calma();
      await t.enterText(f, v);
      await calma();
      if (escrito() == v) break;
    }
    expect(escrito(), v);
  }

  expect(find.text('5 de 9 atendidas'), findsOneWidget);
  await captura('campo_1_ordenes');

  // Orden 1: cambio de medidor, cerradura y visor
  await clave('orden_10482');
  await clave('siguiente');
  expect(find.textContaining('Falta si se puede'), findsOneWidget);
  await clave('se_puede');
  await captura('campo_2_llegada');
  await clave('siguiente');
  await clave('coincide');
  await escribe('estado_encontrado', '23710');
  await clave('hallazgo_$corrienteEnTapa');
  await captura('campo_3_medidor');
  await clave('siguiente');
  await clave('adi_Rotulado');
  await clave('adi_Limpieza');
  expect(find.text(deficiencias), findsWidgets);
  await clave('fijar_trabajos');
  expect(find.text('Siempre: Rotulado, Limpieza'), findsOneWidget);
  await clave('act_MED');
  await clave('act_CER');
  await clave('act_MIC');
  await clave('siguiente');
  expect(find.textContaining('el número del medidor nuevo'), findsOneWidget);
  await escribe('medidor_instalado', '20051003');
  await escribe('marca_instalado', 'HEX');

  // Se cierra a la mitad y se retoma donde quedó
  await toca(find.byTooltip('Dejar para después'));
  expect(find.text('Continuar'), findsOneWidget);
  await texto('Continuar');
  expect(find.text('20051003'), findsOneWidget);
  await captura('campo_4_trabajo');

  // Un baremo que no estaba en el catálogo
  await texto('Agregar baremo');
  expect(find.byKey(const ValueKey('baremo_SRV11')), findsOneWidget);
  expect(find.byKey(const ValueKey('baremo_SRV01')), findsNothing);
  await texto('Crear baremo');
  await t.enterText(find.byKey(const ValueKey('baremo_codigo')), 'SRV01');
  await t.enterText(
    find.byKey(const ValueKey('baremo_trabajo')),
    'Fijar canaleta',
  );
  expect(
    find.byKey(const ValueKey('baremo_precio')),
    findsNothing,
    reason: 'en campo no se ven montos',
  );
  await texto('Crear');
  expect(find.textContaining('Ya existe un baremo'), findsOneWidget);
  await t.enterText(find.byKey(const ValueKey('baremo_codigo')), 'SRV20');
  await texto('Crear');
  await texto('Listo');
  expect(find.text('SRV20 · Fijar canaleta'), findsOneWidget);
  expect(find.text(mantenimientoOrm), findsWidgets);
  await captura('campo_4b_baremos');
  await clave('siguiente');

  // Materiales: agregar uno del catálogo y uno que no está
  await texto('Agregar material');
  await t.enterText(find.byKey(const ValueKey('buscar_material')), 'canaleta');
  await calma();
  await texto('No está en la lista: crearlo');
  await texto('Crear');
  await texto('Listo');
  await captura('campo_5_materiales');
  await clave('siguiente');

  // Conformidad y firma
  await clave('chk_caja_conforme');
  await clave('chk_tapa_conforme');
  await clave('chk_cerradura_conforme');
  await clave('chk_caja_cerrada');
  await clave('atendio_titular');
  final lienzo = find.byType(LienzoFirma);
  await t.ensureVisible(lienzo);
  await calma();
  final centro = t.getCenter(lienzo);
  final g = await t.startGesture(centro - const Offset(90, 0));
  for (final d in const [
    Offset(20, -30),
    Offset(20, 45),
    Offset(25, -45),
    Offset(25, 40),
    Offset(30, -20),
    Offset(35, 12),
  ]) {
    await g.moveBy(d);
    await t.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await calma();
  await captura('campo_6_firma');
  await clave('siguiente');
  expect(find.text('Boleta 9111006 guardada'), findsOneWidget);
  await captura('campo_7_lista');
  final hecha = lote.boletas.last;
  expect(hecha.avisos, isEmpty);
  expect(hecha.firmaCliente, isNotNull);
  expect(hecha.entrega, Entrega.enCampo);
  expect(hecha.trabajo.clasificacion, mantenimientoOrm);
  expect(hecha.trabajo.baremosExtra, {'SRV20'});
  expect(hecha.tarifa, isNull);
  expect(hecha.trabajo.materiales.length, greaterThan(5));
  await texto('Volver a mis órdenes');
  expect(find.text('6 de 9 atendidas'), findsOneWidget);
  expect(find.text('Continuar'), findsNothing);

  // Orden 2: no se pudo
  await clave('orden_20915');
  await clave('no_se_puede');
  await texto(motivoOtro);
  await clave('siguiente');
  expect(find.textContaining('Falta el motivo'), findsOneWidget);
  await t.enterText(
    find.byKey(const ValueKey('otro_motivo')),
    'Calle cerrada por obras',
  );
  await calma();
  await captura('campo_2b_no_efectivo');
  await clave('siguiente');
  await clave('siguiente');
  await clave('siguiente');
  expect(lote.boletas.last.trabajo.resultado, Resultado.noRealizado);
  expect(lote.boletas.last.trabajo.motivo, 'Calle cerrada por obras');
  expect(lote.boletas.last.avisos, isEmpty);
  await texto('Volver a mis órdenes');

  // Mi trabajo: consultar, avisar a la oficina y entregar
  await toca(find.textContaining('Mi trabajo ('));
  await clave('mia_9111006');
  expect(find.text('Guardar y siguiente'), findsNothing);

  // Editar sin recorrer los pasos: la firma ya no respalda lo escrito
  await captura('campo_9_editar_o_eliminar');
  await clave('editar_9111006');
  expect(find.textContaining('Editando la boleta 9111006'), findsOneWidget);
  await clave('siguiente');
  await escribe('estado_encontrado', '');
  await clave('guardar_ya');
  expect(find.textContaining('Falta la lectura'), findsOneWidget);
  await escribe('estado_encontrado', '23711');
  await captura('campo_10_editando');
  await toca(find.byTooltip('Salir'));
  await texto('Seguir editando');
  await clave('guardar_ya');
  BoletaDigitada la6() =>
      lote.boletas.firstWhere((b) => b.campos['boleta'] == '9111006');
  expect(la6().campos['estado_encontrado'], '23711');
  expect(la6().corregida, isTrue);
  expect(la6().observacion, contains('23711'));
  expect('Se cambió'.allMatches(la6().observacion).length, 1);
  await texto('Deshacer');
  expect(la6().campos['estado_encontrado'], '23710');
  expect(la6().corregida, isFalse);

  // Eliminar pregunta dos veces y se puede deshacer
  await clave('eliminar_9111006');
  await texto('No, conservarla');
  expect(lote.deCampo.length, 7);
  await clave('eliminar_9111006');
  await toca(find.widgetWithText(TextButton, 'Eliminar').last);
  expect(lote.deCampo.length, 7);
  await captura('campo_11_confirmar');
  await texto('Sí, eliminar la 9111006');
  expect(lote.deCampo.length, 6);
  await texto('Deshacer');
  expect(lote.deCampo.length, 7);
  await texto('Algo está mal: avisar a la oficina');
  await t.enterText(
    find.byKey(const ValueKey('nota_oficina')),
    'La lectura era 23 701',
  );
  await texto('Guardar aviso');
  await t.ensureVisible(find.text('Mi trabajo').last);
  await calma();
  await captura('campo_8_mi_trabajo');
  await texto('Entregar 5 a la oficina');
  expect(lote.sinEntregar, isEmpty);
  await texto('Deshacer');
  expect(lote.sinEntregar.length, 5);
  await texto('Entregar 5 a la oficina');

  // Oficina: ya las tiene en su lote. Es un trabajo de escritorio
  if (t.view.physicalSize.width / t.view.devicePixelRatio < 900) return;
  await clave('modo_oficina');
  await texto('Lote del día (7)');
  await texto('$noEfectivo (2)');
  await captura('oficina_0_no_efectivo');
  await texto('Por revisar (2)');
  await clave('fila_9111006');
  expect(find.textContaining('La lectura era 23 701'), findsOneWidget);
  await captura('oficina_1_lote');
  await toca(find.text('Corregir'));
  expect(find.text('Corrigiendo la boleta 9111006'), findsOneWidget);
  await captura('oficina_2_corregir');

  // El técnico se agrega y se elige de una lista
  await clave('grupo_cierre');
  await texto('Elegir técnico de la lista');
  await texto('Agregar técnico');
  await t.enterText(find.byKey(const ValueKey('persona_dni')), '03333333');
  await t.enterText(
    find.byKey(const ValueKey('persona_nombre')),
    'Hugo Ejemplo Paz',
  );
  await texto('Guardar');
  expect(find.text('HUGO EJEMPLO PAZ'), findsOneWidget);
  await captura('oficina_3_tecnico');
  expect(find.textContaining('S/'), findsNothing);

  // Producción: avisa del baremo sin precio y se le pone
  await texto('Producción');
  expect(find.textContaining('Falta el precio de SRV20'), findsOneWidget);
  await texto('Poner precio a SRV20');
  await t.enterText(find.byKey(const ValueKey('precio')), '12,5');
  await texto('Guardar');
  expect(find.textContaining('Falta el precio'), findsNothing);
  final antes = CuentasLote(lote.deOficina).manoObra;
  expect(find.text(soles(antes)), findsWidgets);
  await captura('oficina_5_produccion');

  // Cambia una tarifa: lo guardado se queda hasta que la oficina lo pida
  await texto('Datos de oficina');
  await t.scrollUntilVisible(
    find.byKey(const ValueKey('cambiar_SRV01')),
    400,
    scrollable: find
        .descendant(
          of: find.byType(DatosOficinaScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await captura('oficina_6_precios');
  await clave('cambiar_SRV01');
  await t.enterText(find.byKey(const ValueKey('precio')), '100');
  await t.enterText(find.byKey(const ValueKey('precio_codigo')), 'ZZ01');
  await texto('Guardar');
  final luego = CuentasLote(lote.deOficina).manoObra;
  await texto('Producción');
  await captura('oficina_7_precio_anterior');
  await toca(find.text('Usar los precios de hoy'));
  expect(CuentasLote(lote.deOficina).manoObra, greaterThan(luego));
  await texto('Datos de oficina');
  await t.scrollUntilVisible(
    find.text('Personal técnico (3)'),
    -400,
    scrollable: find
        .descendant(
          of: find.byType(DatosOficinaScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await captura('oficina_4_datos');
  await texto('Digitar');
}
