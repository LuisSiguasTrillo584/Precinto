import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:precinto/modules/home/home_screen.dart';
import 'package:precinto/modules/resumen/resumen_cliente_screen.dart';
import 'package:precinto/services/hoja_cliente_pdf.dart';
import 'package:precinto/services/resumen_cliente.dart';
import 'package:precinto/services/importador_excel.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/services/reglas_trabajo.dart';
import 'package:precinto/theme/app_theme.dart';
import 'package:precinto/widgets/inspection_form_widget.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Recorrido completo en la app real de Windows con datos inventados:
/// importar oficina → digitar 3 boletas → corregir desde el lote →
/// deshacer → exportar a Excel → revisar el archivo y el guardado.
const pruebas = 'docs/pruebas';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory carpetaLote;

  setUpAll(() {
    carpetaLote = Directory.systemTemp.createTempSync('precinto_integracion');
    LoteService.carpetaDePrueba = carpetaLote;
  });

  testWidgets('digitación completa hasta el Excel', (t) async {
    // 1. Datos de oficina
    final msg = await DatosOficina.instancia.importar(
      '$pruebas/oficina_ejemplo.xlsx'.replaceAll('/', '\\'),
    );
    expect(msg, contains('3 órdenes'));
    expect(
      DatosOficina.instancia.personal.keys,
      containsAll(['11111111', '02222222']),
    );

    await LoteService.instancia.vaciar();
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('captura'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.claro(),
          home: HomeScreen(carpetaInicial: '$pruebas/boletas_ejemplo'),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);

    InspectionFormWidgetState form() =>
        t.state<InspectionFormWidgetState>(find.byType(InspectionFormWidget));

    Future<void> escribir(String id, String valor, {bool enter = false}) async {
      final campo = find.byKey(ValueKey('campo_$id'));
      await t.ensureVisible(campo);
      await t.pumpAndSettle();
      await t.tap(campo);
      await t.enterText(campo, valor);
      if (enter) await t.testTextInput.receiveAction(TextInputAction.next);
      await t.pumpAndSettle();
    }

    Future<void> captura(String nombre) async {
      final ro = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('captura')),
      );
      final img = await ro.toImage(pixelRatio: 1);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(
        'docs/capturas/app_real_$nombre.png',
      ).writeAsBytesSync(png!.buffer.asUint8List());
    }

    /// Espera algo que llega del disco o de Windows (imagen, PDF).
    Future<void> esperar(Finder f) async {
      for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(f, findsWidgets);
    }

    String? enfocado() {
      final w = FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<TextField>();
      return (w?.key as ValueKey<String>?)?.value.replaceFirst('campo_', '');
    }

    Future<void> ctrl(LogicalKeyboardKey k) async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(k);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
    }

    Future<void> tocar(String texto) async {
      final f = find.text(texto).first;
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    // 2. Boleta 1: realizada, monofásica, se carga la orden y el técnico
    await escribir('boleta', '84451');
    await escribir('suministro', '10482', enter: true);
    expect(form().leerCampo('cliente'), 'ROSA EJEMPLO HUAMAN');
    expect(form().leerCampo('orden'), '8100000001');
    expect(form().leerCampo('distrito'), 'COMAS');
    expect(form().leerCampo('direccion'), 'AV. LOS PINOS 312');
    expect(form().leerCampo('medidor_encontrado'), '451208');
    expect(form().leerCampo('fase_encontrado'), 'MONOFASICO');
    // Enter salta lo que llenó la orden y va a lo que falta
    expect(enfocado(), 'fecha');
    await escribir('fecha', '13/12/2026', enter: true);
    expect(enfocado(), 'hora');
    await escribir('hora', '09:41', enter: true);
    expect(enfocado(), 'medidor_instalado');
    expect(
      find.byKey(const ValueKey('campo_boleta')),
      findsNothing,
      reason: 'Los datos de la orden se pliegan al pasar al medidor',
    );
    await escribir('medidor_instalado', '20042166');
    // El dato que se escribe se ilumina en la boleta escaneada
    await esperar(find.byKey(const ValueKey('dato_iluminado')));
    await t.pump(const Duration(milliseconds: 500));
    await t.ensureVisible(find.byKey(const ValueKey('grupo_cierre')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('grupo_cierre')));
    await t.pumpAndSettle();
    await escribir('usuario_nombre', 'ROSA EJEMPLO HUAMAN');
    await escribir('usuario_dni', 'nd', enter: true);
    expect(form().leerCampo('usuario_dni'), nd);
    await escribir('tecnico_dni', '11111111', enter: true);
    expect(form().leerCampo('tecnico_nombre'), 'Tecnico Ejemplo Uno');
    form()
      ..bloquear('fecha')
      ..bloquear('tecnico_dni')
      ..bloquear('tecnico_nombre')
      ..escribirCampo('estado_encontrado', '18250.0')
      ..escribirCampo('marca_instalado', 'HEX')
      ..escribirCampo('estado_instalado', '0')
      ..elegirValor('interruptor_tipo', 'BIP')
      ..elegirValor('interruptor_amperaje', '25')
      ..elegirValor('caja_conforme', 'SI');
    await t.pumpAndSettle();

    await ctrl(LogicalKeyboardKey.digit1);
    await ctrl(LogicalKeyboardKey.digit2);
    await ctrl(LogicalKeyboardKey.digit5);
    expect(
      form().trabajoActual.materiales.keys,
      containsAll(['MT-101', 'MT-401', 'MT-201']),
    );
    await t.ensureVisible(
      find.byKey(const ValueKey('campo_medidor_instalado')),
    );
    await t.tap(find.byKey(const ValueKey('campo_medidor_instalado')));
    await t.pumpAndSettle();
    await captura('digitar');
    await ctrl(LogicalKeyboardKey.keyO);
    expect(
      form().leerCampo('observaciones'),
      startsWith('Se cambió medidor monofásico 451208 CMP estado 18250.0'),
    );
    await ctrl(LogicalKeyboardKey.keyS);
    expect(LoteService.instancia.boletas, hasLength(1));
    expect(
      find.text('2 / 3'),
      findsOneWidget,
      reason: 'Después de guardar pasa a la siguiente boleta escaneada',
    );
    // Los datos con candado se mantienen; el resto se limpia
    expect(form().leerCampo('tecnico_dni'), '11111111');
    expect(form().leerCampo('fecha'), '13/12/2026');
    expect(form().leerCampo('cliente'), '');
    expect(form().trabajoActual.actividadesMarcadas, isEmpty);

    // 3. Boleta 2: no realizada
    await escribir('boleta', '84452');
    await escribir('suministro', '20915', enter: true);
    expect(form().leerCampo('cliente'), 'JORGE EJEMPLO QUISPE');
    await tocar('No efectivo');
    await tocar('Servicio ya normalizado');
    await ctrl(LogicalKeyboardKey.keyS);
    expect(LoteService.instancia.boletas, hasLength(2));

    // 4. Boleta 3: Deficiencias, trifásica, primero con número repetido
    await escribir('boleta', '84451');
    await escribir('suministro', '33107', enter: true);
    expect(form().leerCampo('fase_encontrado'), 'TRIFASICO');
    await ctrl(LogicalKeyboardKey.digit2);
    await ctrl(LogicalKeyboardKey.digit3);
    expect(
      form().trabajoActual.materiales.keys,
      containsAll(['MT-401', 'MT-402', 'MT-502']),
    );
    await ctrl(LogicalKeyboardKey.keyS);
    expect(find.text('Esta boleta ya está en el lote'), findsOneWidget);
    await t.tap(find.text('Revisar'));
    await t.pumpAndSettle();
    expect(LoteService.instancia.boletas, hasLength(2));
    await escribir('boleta', '84453');
    await ctrl(LogicalKeyboardKey.keyS);
    expect(LoteService.instancia.boletas, hasLength(3));

    // 5. Guardar sin datos obligatorios avisa y no guarda
    await ctrl(LogicalKeyboardKey.keyS);
    expect(find.textContaining('Falta:'), findsOneWidget);
    expect(LoteService.instancia.boletas, hasLength(3));

    // 6. Corregir la boleta 1 desde el lote (agregar mica)
    Future<void> abrirFila(String numero) async {
      await tocar('Lote del día (3)');
      await t.tap(find.byKey(ValueKey('fila_$numero')));
      await t.pumpAndSettle();
    }

    await abrirFila('84451');
    await captura('lote');
    await t.tap(find.text('Corregir').last);
    await t.pumpAndSettle();
    expect(form().leerCampo('cliente'), 'ROSA EJEMPLO HUAMAN');
    expect(find.text('Guardar cambios'), findsOneWidget);
    await ctrl(LogicalKeyboardKey.digit3);
    await ctrl(LogicalKeyboardKey.keyS);
    expect(LoteService.instancia.boletas, hasLength(3));
    final b1 = LoteService.instancia.boletas.firstWhere(
      (b) => b.campos['boleta'] == '84451',
    );
    expect(
      b1.documento,
      '01_84451.png',
      reason: 'Al corregir conserva su boleta escaneada',
    );
    expect(
      b1.observacion,
      contains('mica 110×85'),
      reason: 'La observación automática se actualiza al corregir',
    );
    expect(
      LoteService.instancia.boletas.first.campos['boleta'],
      '84451',
      reason: 'Al corregir se queda en su lugar de la lista',
    );
    expect(b1.trabajo.baremos(b1.contexto), [
      'SRV01',
      'SRV09',
      'SRV07',
      'SRV03',
    ]);

    // 7. Hoja del cliente: se ve en A4 y en ticket, y vuelve al lote
    await abrirFila('84451');
    if (find.text('Hoja del cliente').evaluate().length < 2) {
      await t.tap(find.byKey(const ValueKey('fila_84451')));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Hoja del cliente').last);
    await t.pump(const Duration(milliseconds: 400));
    await esperar(find.byType(PdfRasterVisible));
    await t.pump(const Duration(milliseconds: 600));
    final hoja = t.state<ResumenClienteScreenState>(
      find.byType(ResumenClienteScreen),
    );
    expect(hoja.paginas, hasLength(1));
    await captura('hoja_a4');
    File('$pruebas/Hoja_cliente_84451.pdf').writeAsBytesSync(hoja.documento!);
    await t.tap(find.text('Ticket 80 mm'));
    await t.pump(const Duration(milliseconds: 300));
    await esperar(find.byType(PdfRasterVisible));
    await t.pump(const Duration(milliseconds: 600));
    await captura('hoja_ticket');
    File('$pruebas/Ticket_84451.pdf').writeAsBytesSync(hoja.documento!);
    await t.tap(find.byTooltip('Volver'));
    await t.pumpAndSettle();

    // Quitar y deshacer
    await t.tap(find.byKey(const ValueKey('fila_84452')));
    await t.pumpAndSettle();
    await t.tap(find.text('Quitar del lote').last);
    await t.pumpAndSettle();
    expect(LoteService.instancia.boletas, hasLength(2));
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(LoteService.instancia.boletas, hasLength(3));

    // 8. Exportar y revisar el Excel
    final bytes = exportarLote(LoteService.instancia.boletas);
    final archivo = File('$pruebas/Digitacion_prueba.xlsx')
      ..writeAsBytesSync(bytes);
    final libro = xl.Excel.decodeBytes(archivo.readAsBytesSync());
    expect(
      libro.tables.keys,
      containsAll(['LIQUIDACION M.O', 'MATERIALES', 'BOLETAS']),
    );
    final mo = libro.tables['LIQUIDACION M.O']!;
    final mat = libro.tables['MATERIALES']!;
    final bol = libro.tables['BOLETAS']!;
    expect(mo.maxRows, 1 + 4 + 1 + 2);
    expect(mat.maxRows, 1 + 7 + 3);
    expect(bol.maxRows, 1 + 3);
    String c(xl.Sheet s, int fila, String columna) {
      final enc = s.rows.first.map((d) => d?.value.toString()).toList();
      return s.rows[fila][enc.indexOf(columna)]?.value.toString() ?? '';
    }

    expect(c(mo, 1, 'CLIENTE (SUMINISTRO)'), '10482');
    expect(c(mo, 1, 'RAZON SOCIAL'), 'CONTRATISTA DE PRUEBA SAC');
    expect(c(mo, 1, 'TDC'), '41000001');
    expect(c(mo, 1, 'SED'), '01001A');
    final filaNoRealizada = [
      for (var i = 1; i < mo.maxRows; i++)
        if (c(mo, i, 'BAREMO2') == 'SRV13') i,
    ].single;
    expect(
      mo.rows[1][4]?.value,
      isA<xl.IntCellValue>(),
      reason: 'El suministro va como número para que BUSCARV lo encuentre',
    );
    expect(mo.rows[1][9]?.value, isA<xl.DateCellValue>());
    expect(filaNoRealizada, 5);
    expect(c(mo, 1, 'BAREMO2'), 'SRV01');
    expect(c(mo, 5, 'EFECTIVO / NO EFECTIVO'), 'No Realizado');
    for (var i = 1; i < mo.maxRows; i++) {
      expect(c(mo, i, 'RAZON SOCIAL'), 'CONTRATISTA DE PRUEBA SAC');
    }
    expect(c(bol, 2, 'CLIENTE'), 'JORGE EJEMPLO QUISPE');
    expect(c(bol, 2, 'MOTIVO NO EFECTIVO'), 'Servicio ya normalizado');
    expect(c(bol, 1, 'CAJA CONFORME'), 'SI');
    expect(c(bol, 1, 'DOCUMENTO ESCANEADO'), '01_84451.png');
    expect(c(bol, 3, 'DOCUMENTO ESCANEADO'), '03_84453.png');
    expect(c(bol, 1, 'N° DE MEDIDOR INSTALADO'), '20042166');

    // 9. El lote quedó guardado en disco y se puede volver a leer
    final json = File('${carpetaLote.path}\\lote_actual.json');
    final leido = (jsonDecode(json.readAsStringSync()) as List)
        .map((e) => BoletaDigitada.fromJson(e as Map<String, dynamic>))
        .toList();
    expect(
      leido.map((b) => b.campos['boleta']),
      containsAll(['84451', '84452', '84453']),
    );
    expect(
      leido.firstWhere((b) => b.campos['boleta'] == '84452').trabajo.resultado,
      Resultado.noRealizado,
    );
  });

  testWidgets('las boletas en PDF también se ven', (t) async {
    final carpeta = Directory.systemTemp.createTempSync('precinto_pdf');
    final b = BoletaDigitada(
      id: '1',
      guardada: DateTime(2026),
      documento: '',
      campos: {'boleta': '1', 'suministro': '2'},
      trabajo: TrabajoRealizado(resultado: Resultado.realizado),
      trifasico: false,
      observacion: '',
      avisos: const [],
    );
    File('${carpeta.path}/1.pdf').writeAsBytesSync(
      await hojaCliente([ResumenCliente.deBoleta(b)], FormatoHoja.a4),
    );
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.claro(),
        home: HomeScreen(carpetaInicial: carpeta.path),
      ),
    );
    final imagen = find.bySemanticsLabel('Boleta escaneada');
    for (var i = 0; i < 60 && imagen.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(imagen, findsOneWidget);
    expect(find.textContaining('No se pudo abrir'), findsNothing);
  });
}
