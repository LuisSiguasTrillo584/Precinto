import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:precinto/services/hoja_cliente_pdf.dart';
import 'package:precinto/services/lote_service.dart';
import 'package:precinto/services/reglas_trabajo.dart';
import 'package:precinto/services/resumen_cliente.dart';

/// Boletas inventadas que se usan en varias pruebas.
BoletaDigitada boleta(String caso, {Map<String, String> cambios = const {}}) {
  final tri = caso == 'trifasico';
  final t = TrabajoRealizado(
    tipoTrabajo: caso == 'limpieza' ? 'DEFICIENCIAS' : 'MANTENIMIENTO ORM',
    resultado: caso == 'visita' ? Resultado.noRealizado : Resultado.realizado,
    motivo: caso == 'visita' ? 'El cliente no autorizó el trabajo' : '',
  );
  final c = ContextoTrabajo(
    trifasico: tri,
    tipoInterruptor: tri ? 'TRIP' : '',
    amperajeInterruptor: tri ? '32' : '',
    tipoTrabajo: t.tipoTrabajo,
  );
  for (final a in switch (caso) {
    'monofasico' => ['MED', 'MIC', 'CER'],
    'trifasico' => ['MED', 'TER', 'TAP', 'MIC', 'CER'],
    'limpieza' => ['MIC', 'CER'],
    _ => <String>[],
  }) {
    t.alternarActividad(a, c);
  }
  if (caso == 'monofasico' || caso == 'limpieza')
    t.alternarAdicional('Rotulado');
  if (caso == 'limpieza') t.alternarAdicional('Limpieza');
  return BoletaDigitada(
    id: caso,
    guardada: DateTime(2026, 12, 13, 10),
    documento: '',
    campos: {
      'boleta': tri ? '84460' : '84451',
      'suministro': tri ? '33107' : '10482',
      'cliente': 'ROSA EJEMPLO HUAMAN',
      'usuario_nombre': 'ROSA EJEMPLO HUAMAN',
      'usuario_dni': '99999999',
      'tecnico_nombre': 'TÉCNICO EJEMPLO UNO',
      'direccion': tri ? 'AV. UNIVERSITARIA 2010' : 'AV. LOS PINOS 312',
      'distrito': tri ? 'SAN MARTIN DE PORRES' : 'COMAS',
      'fecha': '13/12/2026',
      'hora': '09:41',
      'medidor_encontrado': tri ? '1196981' : '451208',
      'estado_encontrado': tri ? '75714' : '18250.0',
      'medidor_instalado': tri ? '30011873' : '20042166',
      'estado_instalado': '0',
      ...cambios,
    },
    trabajo: t,
    trifasico: tri,
    observacion: '',
    avisos: const [],
  );
}

void main() {
  test('monofásico: mica chica, puntos numerados y lecturas', () {
    final r = ResumenCliente.deBoleta(boleta('monofasico'));
    expect(r.titulo, 'Cambiamos tu medidor');
    expect(r.puntos.map((p) => p.clave), ['med', 'pre', 'mic', 'cer', 'rot']);
    expect(r.numero('mic'), 3);
    expect(r.puntos[2].detalle, contains('110\u00a0×\u00a085'));
    expect(r.lecturas.map((x) => x.valor), [
      '18\u00a0250\u00a0kWh',
      '0\u00a0kWh',
    ]);
    expect(r.direccion, 'Av. Los Pinos 312, Comas');
    expect(r.fecha, '13 de diciembre de 2026, 09:41');
  });

  test('trifásico: mica grande, interruptor de tres polos y tapa', () {
    final r = ResumenCliente.deBoleta(boleta('trifasico'));
    expect(r.titulo, 'Cambiamos tu medidor trifásico');
    expect(r.puntos.map((p) => p.clave), [
      'med',
      'pre',
      'ter',
      'tap',
      'mic',
      'cer',
    ]);
    expect(r.puntos[2].detalle, 'De tres polos, 32\u00a0A');
    expect(r.puntos[4].detalle, contains('120\u00a0×\u00a0110'));
  });

  test('limpieza: sigue el mismo medidor y no inventa uno nuevo', () {
    final r = ResumenCliente.deBoleta(boleta('limpieza'));
    expect(r.numero('med'), isNull);
    expect(r.numeroMedidor, '451208');
    expect(r.puntos.map((p) => p.clave), ['lim', 'mic', 'cer', 'rot']);
    expect(r.lecturas.single.etiqueta, startsWith('Es el mismo medidor'));
  });

  test('visita: explica con delicadeza y no lista trabajos', () {
    final r = ResumenCliente.deBoleta(boleta('visita'));
    expect(r.puntos, isEmpty);
    expect(r.explicacion, contains('Podemos coordinar otra visita'));
    expect(r.explicacion.toLowerCase(), isNot(contains('no autorizó')));
  });

  test('datos vacíos o n.d. no salen en la hoja', () {
    final r = ResumenCliente.deBoleta(
      boleta(
        'monofasico',
        cambios: {'estado_encontrado': nd, 'medidor_instalado': '', 'hora': nd},
      ),
    );
    expect(r.lecturas, hasLength(1));
    expect(r.puntos.first.detalle, 'Monofásico');
    expect(r.fecha, '13 de diciembre de 2026');
  });

  test('crea los PDF en A4 y ticket, incluso con datos muy largos', () async {
    final largo = boleta(
      'trifasico',
      cambios: {
        'direccion': 'AV. ${'NOMBRE LARGUISIMO ' * 6}MZ F LT 25',
        'medidor_instalado': '99999999999999999999',
        'suministro': '123456789012345',
      },
    );
    largo.trabajo
      ..adicionales.addAll(trabajosAdicionales)
      ..actividadesMarcadas.add('REJ')
      ..baremosExtra.addAll(['SRV04', 'SRV11', 'SRV12'])
      ..hallazgos.addAll(hallazgosComunes)
      ..otroHallazgo = 'El poste está inclinado y el vecino comparte la caja';
    final salida = Platform.environment['PRECINTO_PDF'];
    for (final f in FormatoHoja.values) {
      for (final caso in ['monofasico', 'trifasico', 'limpieza', 'visita']) {
        final x = boleta(
          caso,
          cambios: const {'marca_encontrado': 'CMP', 'marca_instalado': 'HEX'},
        );
        if (caso == 'limpieza') x.trabajo.hallazgos.add(corrienteEnTapa);
        final b = await hojaCliente([ResumenCliente.deBoleta(x)], f);
        expect(String.fromCharCodes(b.take(5)), '%PDF-');
        if (salida != null) {
          File('$salida/${f.name}_$caso.pdf').writeAsBytesSync(b);
        }
      }
      final b = await hojaCliente([ResumenCliente.deBoleta(largo)], f);
      if (salida != null)
        File('$salida/${f.name}_largo.pdf').writeAsBytesSync(b);
    }
  });
}
