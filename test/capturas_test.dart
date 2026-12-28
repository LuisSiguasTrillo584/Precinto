@Tags(['capturas'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:precinto/modules/home/home_screen.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/theme/app_theme.dart';
import 'package:precinto/widgets/inspection_form_widget.dart';

import 'hoja_cliente_test.dart' show boleta;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Genera capturas de las pantallas con las fuentes reales de Windows.
/// Uso: flutter test --tags capturas test/capturas_test.dart
const salida = 'docs/capturas';

Future<void> _fuente(String familia, List<String> rutas) async {
  final l = FontLoader(familia);
  for (final r in rutas) {
    if (File(r).existsSync()) {
      l.addFont(Future.value(ByteData.sublistView(File(r).readAsBytesSync())));
    }
  }
  await l.load();
}

Future<void> guardarCaptura(WidgetTester t, String nombre) async {
  final ro = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('captura')),
  );
  await t.runAsync(() async {
    final img = await ro.toImage(pixelRatio: 1);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$salida/$nombre.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> prepararCapturas() async {
  LoteService.carpetaDePrueba = Directory.systemTemp.createTempSync(
    'precinto_capturas',
  );
  Directory(salida).createSync(recursive: true);
  await _fuente('Segoe UI', [
    'C:/Windows/Fonts/segoeui.ttf',
    'C:/Windows/Fonts/seguisb.ttf',
    'C:/Windows/Fonts/segoeuib.ttf',
  ]);
  await _fuente('Bahnschrift', ['C:/Windows/Fonts/bahnschrift.ttf']);
  await _fuente('MaterialIcons', [
    '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  ]);
}

void main() {
  setUpAll(prepararCapturas);

  Future<void> abrir(WidgetTester t, double escala) async {
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() => LoteService.instancia.vaciar());
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('captura'),
        child: MediaQuery(
          data: MediaQueryData(
            size: const Size(1440, 900),
            textScaler: TextScaler.linear(escala),
          ),
          child: MaterialApp(
            useInheritedMediaQuery: true,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.claro(),
            home: const HomeScreen(
              carpetaInicial: 'docs/pruebas/boletas_ejemplo',
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  for (final escala in [1.0, 1.5]) {
    final sufijo = escala == 1.0 ? '' : '_letra_grande';
    testWidgets('capturas con letra x$escala', (t) async {
      await abrir(t, escala);
      await guardarCaptura(t, '1_boleta_nueva$sufijo');
      final form = t.state<InspectionFormWidgetState>(
        find.byType(InspectionFormWidget),
      );
      final b = boleta('monofasico');
      form.cargarBoleta(
        BoletaDigitada(
          id: 'x',
          guardada: b.guardada,
          documento: '01_84451.png',
          campos: {
            ...b.campos,
            'orden': '8100000001',
            'marca_encontrado': 'CMP',
            'marca_instalado': 'HEX',
            'factor_encontrado': '1',
            'factor_instalado': '1',
            'capacidad_encontrado': '5-1',
            'capacidad_instalado': '6-1',
            'fase_encontrado': 'MONOFASICO',
            'suministro_izq': '10481',
            'suministro_der': '10483',
          },
          trabajo: b.trabajo,
          trifasico: false,
          observacion: '',
          avisos: const [],
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('campo_medidor_instalado')));
      await t.pumpAndSettle();
      await guardarCaptura(t, '2_digitar$sufijo');
      await t.ensureVisible(find.byKey(const ValueKey('grupo_interruptor')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('grupo_interruptor')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const ValueKey('grupo_vecinos')));
      await t.pumpAndSettle();
      await guardarCaptura(t, '3_mas_datos$sufijo');

      // Lote con varias boletas inventadas
      final casos = ['monofasico', 'trifasico', 'limpieza', 'visita'];
      final calles = [
        'AV. LOS PINOS 312', 'AV. UNIVERSITARIA 2010', //
        'JR. LAS GARDENIAS 145', 'CALLE SIETE 41', 'PSJE. SOL 203',
      ];
      await t.runAsync(() async {
        for (var i = 0; i < 11; i++) {
          final x = boleta(casos[i % 4 == 1 && i > 1 ? 0 : i % 4]);
          await LoteService.instancia.agregar(
            BoletaDigitada(
              id: '$i',
              guardada: x.guardada,
              documento: '',
              campos: {
                ...x.campos,
                'boleta': '${84440 + i}',
                'suministro': '${10391 + i * 11}',
                'direccion': calles[i % 5],
              },
              trabajo: x.trabajo,
              trifasico: x.trifasico,
              observacion: 'Observación de ejemplo.',
              avisos: i == 5
                  ? const ['Marcaste «Tapa» pero no hay material de ese tipo.']
                  : const [],
            ),
          );
        }
      });
      await t.pump();
      await t.tap(find.text('Lote del día (11)'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('fila_84445')));
      await t.pumpAndSettle();
      await guardarCaptura(t, '4_lote$sufijo');
      await t.tap(find.text('Producción'));
      await t.pumpAndSettle();
      await guardarCaptura(t, '7_produccion$sufijo');
      await t.tap(find.text('Datos de oficina').first);
      await t.pumpAndSettle();
      await guardarCaptura(t, '5_datos$sufijo');
      await t.tap(find.text('Opciones'));
      await t.pumpAndSettle();
      await t.tap(find.text('Acerca de Precinto'));
      await t.pumpAndSettle();
      final leon = find.bySemanticsLabel('Emblema del creador: un león');
      await t.runAsync(
        () => precacheImage(
          const AssetImage('assets/branding/leon_creador.png'),
          t.element(leon),
        ),
      );
      await t.ensureVisible(leon);
      await t.pumpAndSettle();
      await guardarCaptura(t, '6_acerca_de$sufijo');
    });
  }
}
