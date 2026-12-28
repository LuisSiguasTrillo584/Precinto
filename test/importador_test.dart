import 'dart:io';

import 'package:precinto/services/importador_excel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ejemplo = 'docs/pruebas/oficina_ejemplo.xlsx';

  test('lee un Excel guardado por otro programa (rutas /xl/...)', () {
    if (!File(ejemplo).existsSync()) {
      markTestSkipped('No está el archivo de ejemplo');
      return;
    }
    final d = leerDatosDeExcel(File(ejemplo).readAsBytesSync(), 'ejemplo');
    expect(d.ordenes, hasLength(3));
    final o = d.ordenes['10482']!;
    expect(o.cliente, 'ROSA EJEMPLO HUAMAN');
    expect(o.direccion, 'AV. LOS PINOS 312');
    expect(o.orden, '8100000001');
    expect(o.tdc, '41000001');
    expect(o.fase, 'MONOFASICO');
    expect(d.personal['02222222']?.nombre, 'Tecnico Ejemplo Dos');
    expect(d.personal['11111111']?.razonSocial, 'CONTRATISTA DE PRUEBA SAC');
  });
}
