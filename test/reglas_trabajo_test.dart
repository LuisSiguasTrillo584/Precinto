import 'package:precinto/services/reglas_trabajo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mono = ContextoTrabajo();
  const tri = ContextoTrabajo(trifasico: true);

  group('Juego de materiales por actividad', () {
    test('cambio de medidor monofásico agrega su juego de siempre', () {
      final t = TrabajoRealizado(resultado: Resultado.realizado);
      t.alternarActividad('MED', mono);
      expect(t.materiales, {
        'MT-101': 1,
        'MT-601': 1,
        'MT-602': 0.8,
        'MT-604': 3,
      });
      expect(t.baremos(mono), ['SRV01']);
    });

    test('trifásico usa medidor, mica y tapa trifásicos y baremo SRV02', () {
      final t = TrabajoRealizado(resultado: Resultado.realizado);
      for (final a in ['MED', 'MIC', 'TAP']) {
        t.alternarActividad(a, tri);
      }
      expect(t.materiales.keys, containsAll(['MT-102', 'MT-502', 'MT-302']));
      expect(t.baremos(tri), ['SRV02', 'SRV07', 'SRV06']);
    });

    test('cerradura en Deficiencias agrega el adaptador', () {
      final t = TrabajoRealizado(
        tipoTrabajo: 'DEFICIENCIAS',
        resultado: Resultado.realizado,
      );
      t.alternarActividad(
        'CER',
        const ContextoTrabajo(tipoTrabajo: 'DEFICIENCIAS'),
      );
      expect(t.materiales.keys, containsAll(['MT-401', 'MT-402']));
    });

    test('el interruptor sigue el tipo y amperaje elegidos', () {
      expect(
        interruptorDe(const ContextoTrabajo(amperajeInterruptor: '50')),
        'MT-202',
      );
      expect(
        interruptorDe(
          const ContextoTrabajo(
            tipoInterruptor: 'TRIP',
            amperajeInterruptor: '63',
          ),
        ),
        'MT-204',
      );
      expect(interruptorDe(mono), 'MT-201');
    });

    test('quitar una actividad no borra material que usa otra', () {
      final t = TrabajoRealizado(resultado: Resultado.realizado);
      t.alternarActividad('MED', mono);
      t.alternarActividad('CER', mono);
      t.alternarActividad('MED', mono);
      // Sin cambio de medidor pasa a Deficiencias, que lleva adaptador
      expect(t.tipoTrabajo, tipoDeficiencias);
      expect(t.materiales.keys, ['MT-401', 'MT-402']);
    });

    test('pintado agrega y quita la pintura', () {
      final t = TrabajoRealizado();
      t.alternarAdicional('Pintado');
      expect(t.materiales[matPintura], 1);
      t.alternarAdicional('Pintado');
      expect(t.materiales.containsKey(matPintura), isFalse);
    });

    test('cantidades por metro se redondean y cero quita el material', () {
      final t = TrabajoRealizado();
      t.cambiarCantidad('MT-602', 0.1);
      t.cambiarCantidad('MT-602', 0.2);
      expect(t.materiales['MT-602'], 0.3);
      t.cambiarCantidad('MT-602', -0.3);
      expect(t.materiales.containsKey('MT-602'), isFalse);
    });
  });

  group('Avisos de coherencia', () {
    test('actividad sin material y material sin actividad', () {
      final t = TrabajoRealizado(resultado: Resultado.realizado);
      t.actividadesMarcadas.add('MIC');
      t.materiales['MT-201'] = 1;
      final avisos = revisarCoherencia(t, mono, seInstaloMedidor: true);
      expect(avisos.join(' '), contains('Mica o visor'));
      expect(avisos.join(' '), contains('Interruptor termomagnético'));
    });

    test('medidor que no coincide con la fase', () {
      final t = TrabajoRealizado(resultado: Resultado.realizado);
      t.alternarActividad('MED', mono);
      final avisos = revisarCoherencia(t, tri, seInstaloMedidor: true);
      expect(avisos.join(' '), contains('no coincide con la fase'));
    });

    test('todo en orden no da avisos', () {
      final t = TrabajoRealizado(resultado: Resultado.realizado);
      t.alternarActividad('MED', mono);
      t.alternarActividad('CER', mono);
      expect(revisarCoherencia(t, mono, seInstaloMedidor: true), isEmpty);
    });
  });

  group('Observación y filas para Excel', () {
    final campos = {
      'boleta': '84451',
      'suministro': '10482',
      'orden': '90017733',
      'fecha': '13/12/2026',
      'distrito': 'COMAS',
      'tecnico_dni': '00000000',
      'tecnico_nombre': 'TÉCNICO DE EJEMPLO',
      'medidor_encontrado': '451208',
      'marca_encontrado': 'CMP',
      'estado_encontrado': '18250.0',
      'factor_encontrado': '1',
      'capacidad_encontrado': '5-1',
      'medidor_instalado': '20042166',
      'marca_instalado': 'HEX',
      'estado_instalado': '0',
      'serie_encontrado': nd,
    };

    test('la observación repite los datos como en la oficina', () {
      final t = TrabajoRealizado(resultado: Resultado.realizado);
      t.alternarActividad('MED', mono);
      t.alternarActividad('CER', mono);
      t.alternarAdicional('Rotulado');
      final obs = observacionAutomatica(t: t, campos: campos, c: mono);
      expect(
        obs,
        'Se cambió medidor monofásico 451208 CMP estado 18250.0 factor 1 '
        'capacidad 5-1 por medidor monofásico 20042166 HEX estado 0. '
        'Se colocó 1 cerradura cabeza giratoria + 1 precinto azul de '
        'bornera + 0.8 cable tw 1×4 mm² + 3 tornillo #10 1/2". Rotulado.',
      );
    });

    test('no realizado da una fila SRV13 y ninguna de materiales', () {
      final t = TrabajoRealizado(
        resultado: Resultado.noRealizado,
        motivo: 'Servicio ya normalizado',
      );
      final obs = observacionAutomatica(t: t, campos: campos, c: mono);
      expect(obs, startsWith('No efectivo: Servicio ya normalizado.'));
      final mo = filasManoObra(t: t, campos: campos, c: mono, observacion: obs);
      expect(mo, hasLength(1));
      expect(mo.first[16], 'SRV13');
      expect(mo.first[10], 'No Realizado');
      expect(filasMateriales(t: t, campos: campos, observacion: obs), isEmpty);
    });

    test('filas con las mismas columnas que la liquidación', () {
      final t = TrabajoRealizado(resultado: Resultado.realizado);
      t.alternarActividad('MED', mono);
      t.alternarActividad('CER', mono);
      final mo = filasManoObra(t: t, campos: campos, c: mono, observacion: 'x');
      final ma = filasMateriales(t: t, campos: campos, observacion: 'x');
      expect(mo, hasLength(2));
      expect(mo.every((f) => f.length == columnasManoObra.length), isTrue);
      expect(ma, hasLength(5));
      expect(ma.every((f) => f.length == columnasMateriales.length), isTrue);
      final medidor = ma.firstWhere((f) => f[6] == 'MT-101');
      expect(medidor[14], '20042166');
      expect(medidor[12], '451208');
    });
  });
}
