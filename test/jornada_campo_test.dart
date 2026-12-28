@Tags(['capturas'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:precinto/modules/home/home_screen.dart';
import 'package:precinto/services/ejemplos_service.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/services/preferencias_service.dart';
import 'package:precinto/theme/app_theme.dart';

import 'apoyo/jornada.dart';
import 'capturas_test.dart' show guardarCaptura, prepararCapturas;

void main() {
  setUpAll(prepararCapturas);

  for (final (nombre, ancho, alto, letra) in const [
    ('pc', 1280.0, 860.0, 1.0),
    ('celular', 412.0, 892.0, 1.0),
    ('celular_letra_grande', 412.0, 892.0, 1.5),
  ]) {
    testWidgets('jornada de campo en $nombre', (t) async {
      t.view.physicalSize = Size(ancho, alto);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      LoteService.enEjemplos = false;
      LoteService.carpetaDePrueba = Directory.systemTemp.createTempSync(
        'precinto_jornada',
      );
      await t.runAsync(() async {
        await PreferenciasService.instancia.recargar();
        await PreferenciasService.instancia.cambiar(modo: 'campo');
        await EjemplosService.instancia.entrar();
      });
      await t.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('captura'),
          child: MediaQuery(
            data: MediaQueryData(
              size: Size(ancho, alto),
              textScaler: TextScaler.linear(letra),
            ),
            child: MaterialApp(
              useInheritedMediaQuery: true,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.claro(),
              home: const HomeScreen(),
            ),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await t.pump(const Duration(milliseconds: 200));
      }
      await jornadaDeCampo(t, (n) => guardarCaptura(t, '${n}_$nombre'));
      await t.pump(const Duration(seconds: 8));
      LoteService.enEjemplos = false;
    });
  }
}
