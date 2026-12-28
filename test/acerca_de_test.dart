import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:precinto/modules/acerca/acerca_de.dart';
import 'package:precinto/modules/home/home_screen.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/theme/app_theme.dart';

void main() {
  setUpAll(() {
    LoteService.carpetaDePrueba = Directory.systemTemp.createTempSync(
      'precinto_acerca',
    );
  });

  test('la versión que se muestra es la del proyecto', () {
    final v = RegExp(
      r'^version: ([\d.]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect(versionPrecinto, v.group(1));
  });

  for (final letra in [1.0, 1.5, 2.0]) {
    testWidgets('se abre desde Opciones en cada sección, letra x$letra', (
      t,
    ) async {
      t.view.physicalSize = const Size(1440, 860);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = letra;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        MaterialApp(theme: AppTheme.claro(), home: const HomeScreen()),
      );
      await t.pumpAndSettle();
      for (final seccion in ['Digitar', 'Lote del día', 'Datos de oficina']) {
        // Con letra muy grande, las pestañas se deslizan a los lados
        await t.ensureVisible(find.text(seccion).first);
        await t.pumpAndSettle();
        await t.tap(find.text(seccion).first);
        await t.pumpAndSettle();
        await t.tap(find.text('Opciones'));
        await t.pumpAndSettle();
        expect(
          find.text('Configurar Excel'),
          seccion == 'Digitar' ? findsOneWidget : findsNothing,
        );
        await t.tap(find.text('Acerca de Precinto'));
        await t.pumpAndSettle();
        expect(find.text('Versión $versionPrecinto'), findsOneWidget);
        await t.tap(find.text('Cerrar'));
        await t.pumpAndSettle();
      }
    });
  }
}
