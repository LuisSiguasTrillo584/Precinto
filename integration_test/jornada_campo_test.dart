import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:precinto/main.dart';
import 'package:precinto/modules/resumen/resumen_cliente_screen.dart';
import 'package:precinto/services/lote_service.dart';

import '../test/apoyo/jornada.dart';

/// La jornada de campo en la app real de Windows: desde la primera pantalla
/// hasta que la oficina tiene las boletas, con archivos de verdad en disco.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('de la primera pantalla a la oficina', (t) async {
    final dir = Directory.systemTemp.createTempSync('precinto_jornada_real');
    LoteService.carpetaDePrueba = dir;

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

    Future<void> esperar(Finder f) async {
      for (var i = 0; i < 80 && f.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(f, findsWidgets);
      await t.pump(const Duration(milliseconds: 500));
    }

    await t.pumpWidget(
      const RepaintBoundary(key: ValueKey('captura'), child: PrecintoApp()),
    );
    await esperar(find.text('¿Dónde trabajas?'));
    await captura('inicio');
    await t.tap(find.text('Conocerlo primero con datos de ejemplo'));
    await esperar(find.text('5 de 9 atendidas'));

    await jornadaDeCampo(t, captura);

    // Lo que recibió el cliente, con las dos firmas
    await t.tap(find.text('Ver lo que recibió el cliente'));
    await esperar(find.byType(PdfRasterVisible));
    await captura('hoja_cliente');
    await t.drag(
      find.byType(PdfRasterVisible).first,
      const Offset(0, -900),
      warnIfMissed: false,
    );
    await t.pumpAndSettle();
    await captura('hoja_firmada');
    await t.tap(find.byTooltip('Volver'));
    await t.pumpAndSettle();

    // Quedó guardado en el disco, dentro de la carpeta de ejemplos
    final guardado = File('${dir.path}/ejemplos/lote_actual.json');
    expect(guardado.existsSync(), isTrue);
    expect(guardado.readAsStringSync(), contains('9111006'));
    expect(File('${dir.path}/lote_actual.json').existsSync(), isFalse);

    // Salir de los ejemplos deja todo vacío, como estaba
    await t.tap(find.text('Salir').first);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(LoteService.instancia.boletas, isEmpty);
    expect(find.textContaining('Datos de ejemplo'), findsNothing);
  });
}
