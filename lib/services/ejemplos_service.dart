import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/firma.dart';
import 'importador_excel.dart';
import 'lote_service.dart';
import 'preferencias_service.dart';
import 'reglas_trabajo.dart';

/// Un día de trabajo inventado, para mostrar Precinto sin datos reales. Vive
/// en su propia carpeta y empieza siempre igual, así la presentación se puede
/// repetir. Nada de lo que se haga aquí toca los datos de verdad.
class EjemplosService extends ChangeNotifier {
  EjemplosService._();
  static final EjemplosService instancia = EjemplosService._();

  bool get activos => LoteService.enEjemplos;

  /// Boletas escaneadas de ejemplo, listas para digitar en oficina.
  String carpetaEscaneos = '';

  static const personal = [
    PersonaOperativa('11111111', 'MARCO EJEMPLO DIAZ', 'CONTRATISTA DE PRUEBA'),
    PersonaOperativa('02222222', 'ELENA EJEMPLO RIOS', 'CONTRATISTA DE PRUEBA'),
  ];

  static OrdenTrabajo _orden(
    int n,
    String suministro,
    String cliente,
    String direccion,
    String distrito,
    String medidor,
    String marca,
    String modelo, {
    bool tri = false,
  }) => OrdenTrabajo(
    suministro: suministro,
    orden: '${8100000000 + n}',
    tdc: '${41000000 + n}',
    fase: tri ? 'TRIFASICO' : 'MONOFASICO',
    cliente: cliente,
    distrito: distrito,
    direccion: direccion,
    medidor: medidor,
    marca: marca,
    modelo: modelo,
    sed: '${'$n'.padLeft(5, '0')}A',
  );

  static final ordenes = [
    _orden(
      1,
      '10482',
      'ROSA EJEMPLO HUAMAN',
      'AV. LOS PINOS 312',
      'COMAS',
      '451208',
      'CMP',
      'LAA01',
    ),
    _orden(
      2,
      '20915',
      'JORGE EJEMPLO QUISPE',
      'JR. LAS GARDENIAS 145',
      'LOS OLIVOS',
      '7781230',
      'GAN',
      'AAA01',
    ),
    _orden(
      3,
      '33107',
      'COMERCIAL EJEMPLO SAC',
      'AV. UNIVERSITARIA 2010',
      'SAN MARTIN DE PORRES',
      '1196981',
      'SCH',
      'GAA03',
      tri: true,
    ),
    _orden(
      4,
      '40218',
      'LUCIA EJEMPLO TORRES',
      'CALLE LOS CEIBOS 88',
      'COMAS',
      '508114',
      'CMP',
      'LAA01',
    ),
    _orden(
      5,
      '40377',
      'PANADERIA EJEMPLO EIRL',
      'AV. TUPAC AMARU 1540',
      'COMAS',
      '1204417',
      'SCH',
      'GAA03',
      tri: true,
    ),
    _orden(
      6,
      '41090',
      'PEDRO EJEMPLO SALAS',
      'JR. PUNO 231',
      'INDEPENDENCIA',
      '612290',
      'SNX',
      'LAA01',
    ),
    _orden(
      7,
      '41552',
      'CARMEN EJEMPLO VEGA',
      'PSJE. EL SOL 14',
      'COMAS',
      '633871',
      'GAN',
      'AAA01',
    ),
    _orden(
      8,
      '42006',
      'ANDRES EJEMPLO LEON',
      'CALLE SIETE 402',
      'LOS OLIVOS',
      '640025',
      'CMP',
      'LAA01',
    ),
    _orden(
      9,
      '42781',
      'BODEGA EJEMPLO',
      'AV. LAS PALMERAS 760',
      'LOS OLIVOS',
      '655318',
      'HEX',
      'LAA02',
    ),
  ];

  /// Una firma inventada: una rúbrica suave, distinta para cada semilla.
  static Firma firma(int semilla) {
    final a = 60.0 + semilla % 5 * 14, f = 5 + semilla % 4;
    return Firma([
      [
        for (var i = 0; i <= 60; i++)
          Offset(
            140 + i * 11.5,
            190 -
                math.sin(i / 60 * math.pi * f) * a * (1 - i / 90) -
                math.cos(i / 9 + semilla) * 26,
          ),
      ],
      [
        for (var i = 0; i <= 14; i++)
          Offset(180 + i * 44.0, 290 - math.sin(i / 5 + semilla) * 14),
      ],
    ]);
  }

  static BoletaDigitada boleta(
    OrdenTrabajo o, {
    required int numero,
    required String hora,
    List<String> actividades = const [],
    List<String> adicionales = const [],
    List<String> baremos = const [],
    List<String> hallazgos = const [],
    String motivo = '',
    String lectura = '',
    String nuevo = '',
    String tipo = 'MANTENIMIENTO ORM',
    String atendio = '',
    Entrega entrega = Entrega.enCampo,
    String? encontrado,
    bool firmo = true,
  }) {
    final tri = o.fase == 'TRIFASICO';
    final ahora = DateTime.now();
    String dd(int x) => '$x'.padLeft(2, '0');
    final t = TrabajoRealizado(
      tipoTrabajo: tipo,
      resultado: motivo.isEmpty ? Resultado.realizado : Resultado.noRealizado,
      motivo: motivo,
    );
    final campos = <String, String>{
      'boleta': '$numero',
      'suministro': o.suministro,
      'orden': o.orden,
      'cliente': o.cliente,
      'direccion': o.direccion,
      'distrito': o.distrito,
      'fecha': '${dd(ahora.day)}/${dd(ahora.month)}/${ahora.year}',
      'hora': hora,
      'tdc': o.tdc,
      'sed': o.sed,
      'medidor_orden': o.medidor,
      'medidor_encontrado': encontrado ?? o.medidor,
      'marca_encontrado': o.marca,
      'tipo_modelo_encontrado': o.modelo,
      'fase_encontrado': o.fase,
      'estado_encontrado': lectura,
      if (nuevo.isNotEmpty) ...{
        'medidor_instalado': nuevo,
        'marca_instalado': 'HEX',
        'estado_instalado': '0',
      },
      if (tri) ...{'interruptor_tipo': 'TRIP', 'interruptor_amperaje': '32'},
      if (motivo.isEmpty) ...{
        'caja_conforme': 'SI',
        'tapa_conforme': 'SI',
        'cerradura_conforme': 'SI',
        'caja_cerrada': 'SI',
      },
      'usuario_nombre': atendio.isEmpty ? o.cliente : atendio,
      'parentesco': atendio.isEmpty ? 'Titular' : 'Familiar',
      'tecnico_dni': personal.first.dni,
      'tecnico_nombre': personal.first.nombre,
      'razon_social': personal.first.razonSocial,
    };
    final c = ContextoTrabajo(
      trifasico: tri,
      tipoInterruptor: campos['interruptor_tipo'] ?? '',
      amperajeInterruptor: campos['interruptor_amperaje'] ?? '',
      tipoTrabajo: tipo,
    );
    for (final a in actividades) {
      t.alternarActividad(a, c);
    }
    for (final a in adicionales) {
      t.alternarAdicional(a);
    }
    t.baremosExtra.addAll(baremos);
    t.hallazgos.addAll(hallazgos);
    final obs = observacionAutomatica(t: t, campos: campos, c: c);
    campos['observaciones'] = obs;
    return BoletaDigitada(
      id: 'ejemplo-$numero',
      guardada: ahora,
      documento: '',
      campos: campos,
      trabajo: t,
      trifasico: tri,
      observacion: obs,
      avisos: [
        ...revisarCoherencia(t, c, seInstaloMedidor: nuevo.isNotEmpty),
        ...revisarMedidor(campos, t),
      ],
      origen: Origen.campo,
      entrega: entrega,
      firmaCliente: firmo ? firma(numero) : null,
      firmaTecnico: firma(3),
    );
  }

  /// Media jornada hecha: cambio monofásico y trifásico, limpieza, una visita
  /// y una con un dato para revisar. Quedan órdenes por atender y tres
  /// boletas escaneadas por digitar.
  static List<BoletaDigitada> boletas() => [
    boleta(
      ordenes[3],
      numero: 9111001,
      hora: '08:15',
      lectura: '23710',
      nuevo: '20051001',
      actividades: ['MED', 'CER', 'MIC'],
      adicionales: ['Rotulado'],
      entrega: Entrega.entregada,
    ),
    boleta(
      ordenes[4],
      numero: 9111002,
      hora: '09:20',
      lectura: '118406',
      nuevo: '30012044',
      actividades: ['MED', 'TER', 'TAP', 'MIC', 'CER'],
      atendio: 'SARA EJEMPLO PONCE',
      entrega: Entrega.entregada,
    ),
    boleta(
      ordenes[5],
      numero: 9111003,
      hora: '10:30',
      lectura: '40126',
      tipo: 'DEFICIENCIAS',
      actividades: ['MIC', 'CER'],
      adicionales: ['Limpieza', 'Rotulado'],
      baremos: ['SRV12'],
      hallazgos: [corrienteEnTapa],
    ),
    boleta(
      ordenes[6],
      numero: 9111004,
      hora: '11:10',
      lectura: '9035',
      motivo: 'Reja soldada',
      firmo: false,
    ),
    boleta(
      ordenes[7],
      numero: 9111005,
      hora: '11:45',
      lectura: '35518',
      encontrado: '640052',
      nuevo: '20051002',
      actividades: ['MED', 'CER'],
    ),
  ];

  Future<void> entrar() async {
    LoteService.enEjemplos = true;
    try {
      final base = LoteService.carpetaDatos()!;
      final escaneos = Directory(
        '${base.path}${Platform.pathSeparator}boletas_escaneadas',
      );
      await escaneos.create(recursive: true);
      for (final n in const ['01_84451', '02_84452', '03_84453']) {
        final d = await rootBundle.load('assets/ejemplos/$n.png');
        await File(
          '${escaneos.path}${Platform.pathSeparator}$n.png',
        ).writeAsBytes(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
      }
      carpetaEscaneos = escaneos.path;
      await PreferenciasService.instancia.recargar();
      await PreferenciasService.instancia.cambiar(
        tecnicoDni: personal.first.dni,
        tecnicoNombre: personal.first.nombre,
        firmaTecnico: firma(3),
      );
      DatosOficina.instancia.usar(ordenes, personal, 'Datos de ejemplo');
      await DatosOficina.instancia.guardar();
      await LoteService.instancia.recargar();
      await LoteService.instancia.reemplazar(boletas());
      notifyListeners();
    } catch (_) {
      await salir();
      rethrow;
    }
  }

  Future<void> salir() async {
    LoteService.enEjemplos = false;
    carpetaEscaneos = '';
    await PreferenciasService.instancia.recargar();
    await DatosOficina.instancia.cargar();
    await LoteService.instancia.recargar();
    notifyListeners();
  }
}
