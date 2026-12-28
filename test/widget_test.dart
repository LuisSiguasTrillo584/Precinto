import 'dart:io';

import 'package:precinto/main.dart';
import 'package:precinto/modules/home/home_screen.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    LoteService.carpetaDePrueba = Directory.systemTemp.createTempSync(
      'precinto_prueba',
    );
  });

  testWidgets('Precinto inicia y pasa a la pantalla de digitación', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PrecintoApp());
    expect(find.text('Precinto'), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    // La primera vez pregunta dónde se trabaja
    expect(find.text('¿Dónde trabajas?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('inicio_oficina')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Digitar'), findsOneWidget);
    expect(find.text('Guardar y siguiente'), findsOneWidget);
  });

  testWidgets('una boleta completa se guarda en el lote con Ctrl+S', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => LoteService.instancia.vaciar());

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.claro(), home: const HomeScreen()),
    );
    await tester.pumpAndSettle();

    Future<void> escribir(String etiqueta, String valor) async {
      final campo = find.byKey(ValueKey('campo_$etiqueta'));
      await tester.ensureVisible(campo.first);
      await tester.enterText(campo.first, valor);
    }

    await escribir('boleta', '84451');
    await escribir('suministro', '10482');
    await escribir('cliente', 'CLIENTE DE PRUEBA');
    await escribir('orden', '90017733');
    await escribir('fecha', '13/12/2026');
    await escribir('direccion', 'AV. PRUEBA 123');
    await escribir('distrito', 'COMAS');
    await tester.pump();

    // Ctrl+1: cambio de medidor (marca Realizado y agrega su juego).
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    // El panel puede estar fuera de la vista; se revisa en el lote.

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1500)),
    );
    await tester.pump();

    expect(LoteService.instancia.boletas, hasLength(1));
    final b = LoteService.instancia.boletas.first;
    expect(b.filasMO.map((f) => f[16]), ['SRV01', 'SRV09']);
    expect(b.observacion, contains('Se colocó'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('guardada en el lote'), findsOneWidget);
  });
}
