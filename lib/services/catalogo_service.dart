import '../models/catalogo.dart';

/// Catálogos de ejemplo: códigos, precios y propietarios son inventados.
///
/// Los técnicos no se guardan en el código: se importan desde la hoja
/// PERSONAL OPERATIVO (ver ImportadorExcel).
class CatalogoService {
  static const List<MaterialCatalogo> _materiales = [
    MaterialCatalogo(
      id: 'MT-101',
      matricula: 'MT-101',
      nombre: 'Medidor monofásico 220 V 10(50) A',
      descripcion: 'MEDIDOR ELECT.MONOF.220V.10(50)A CL.1 3H- Seriado',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 40,
      categoria: 'MEDIDOR',
    ),
    MaterialCatalogo(
      id: 'MT-102',
      matricula: 'MT-102',
      nombre: 'Medidor trifásico LCD 220 V 15(120) A',
      descripcion: 'MEDIDOR LCD 3P.220V.15(120)A.3H - Seriado',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 90,
      categoria: 'MEDIDOR',
    ),
    MaterialCatalogo(
      id: 'MT-201',
      matricula: 'MT-201',
      nombre: 'Interruptor BIP 25 A',
      descripcion: 'INTERR.TERMOMG.BIP.400V 25A 4.5KA Tip IC',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 10,
      categoria: 'TERMICO',
    ),
    MaterialCatalogo(
      id: 'MT-202',
      matricula: 'MT-202',
      nombre: 'Interruptor BIP 50 A',
      descripcion: 'INTERR.TERMOMG.BIP.400V 50A 4.5KA Tip IC',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 12,
      categoria: 'TERMICO',
    ),
    MaterialCatalogo(
      id: 'MT-203',
      matricula: 'MT-203',
      nombre: 'Interruptor TRIP 32 A',
      descripcion: 'INTERR.TERMOMG.TRIP.400V 32A 6KA Tip IC',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 18,
      categoria: 'TERMICO',
    ),
    MaterialCatalogo(
      id: 'MT-204',
      matricula: 'MT-204',
      nombre: 'Interruptor TRIP 63 A',
      descripcion: 'INTERR.TERMOMG.TRIP.400V 63A 6KA Tip IC',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 20,
      categoria: 'TERMICO',
    ),
    MaterialCatalogo(
      id: 'MT-301',
      matricula: 'MT-301',
      nombre: 'Tapa caja monofásica TAF',
      descripcion: 'TAPA POLIM. PARA CAJA MONOF. TAF',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 25,
      categoria: 'TAPAS',
    ),
    MaterialCatalogo(
      id: 'MT-302',
      matricula: 'MT-302',
      nombre: 'Tapa caja trifásica',
      descripcion: 'TAPA POLIM.PARA CAJA TRIFASICA',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 35,
      categoria: 'TAPAS',
    ),
    MaterialCatalogo(
      id: 'MT-303',
      matricula: 'MT-303',
      nombre: 'Tapa caja tipo LN',
      descripcion: 'TAPA POLIMÉRICA O PRFV PARA CAJA TIPO LN',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 24,
      categoria: 'TAPAS',
    ),
    MaterialCatalogo(
      id: 'MT-304',
      matricula: 'MT-304',
      nombre: 'Tapa caja tipo LT',
      descripcion: 'TAPA POLIMÉR O PRFV PARA CAJA TIPO LT',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 28,
      categoria: 'TAPAS',
    ),
    MaterialCatalogo(
      id: 'MT-305',
      matricula: 'MT-305',
      nombre: 'Tapa caja tipo L (mantenimiento)',
      descripcion: 'TAPA POLIMÉR O PRFV -CJA TIPO L-MANTENI LC',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 26,
      categoria: 'TAPAS',
    ),
    MaterialCatalogo(
      id: 'MT-401',
      matricula: 'MT-401',
      nombre: 'Cerradura cabeza giratoria',
      descripcion: 'CERRADURA CAB.GIRT.Al.RW1/45AGUJ - ALUM',
      propietario: 'Distribuidora',
      unidad: 'Unidad',
      precioUnitario: 3,
      categoria: 'CERRADURA',
    ),
    MaterialCatalogo(
      id: 'MT-402',
      matricula: 'MT-402',
      nombre: 'Adaptador para cerradura',
      descripcion:
          'ADAPTADOR ALUMINIO P/CERRADURA 5 PINES (INC LENG AL + ANILLO) (A MEDIDA)',
      propietario: 'Contratista',
      unidad: 'Unidad',
      precioUnitario: 6,
      categoria: 'OTROS',
    ),
    MaterialCatalogo(
      id: 'MT-501',
      matricula: 'MT-501',
      nombre: 'Mica 110×85 (monofásico)',
      descripcion:
          'PLANCHA DE POLICARBONATO 110X85X2MM TROQUELADA (P/MEDIDOR MONOFASICO)',
      propietario: 'Contratista',
      unidad: 'Unidad',
      precioUnitario: 4,
      categoria: 'MICAS',
    ),
    MaterialCatalogo(
      id: 'MT-502',
      matricula: 'MT-502',
      nombre: 'Mica 120×110 (trifásico)',
      descripcion:
          'PLANCHA DE POLICARBONATO 120X110X2MM TROQUELADA (P/MEDIDOR TRIFASICO)',
      propietario: 'Contratista',
      unidad: 'Unidad',
      precioUnitario: 5,
      categoria: 'MICAS',
    ),
    MaterialCatalogo(
      id: 'MT-601',
      matricula: 'MT-601',
      nombre: 'Precinto azul de bornera',
      descripcion: 'PRECINTO PLAST.(AZUL) BORNE MEDIDOR (A MEDIDA)',
      propietario: 'Contratista',
      unidad: 'Unidad',
      precioUnitario: 1,
      categoria: 'OTROS',
    ),
    MaterialCatalogo(
      id: 'MT-602',
      matricula: 'MT-602',
      nombre: 'Cable TW 1×4 mm²',
      descripcion: 'CABLE TW 1X4 MM2 - 750 V (m)',
      propietario: 'Contratista',
      unidad: 'Metros',
      precioUnitario: 0,
      categoria: 'OTROS',
    ),
    MaterialCatalogo(
      id: 'MT-603',
      matricula: 'MT-603',
      nombre: 'Cable TW 1×6 mm²',
      descripcion: 'CABLE TW 1X6 MM2 - 750 V (m)',
      propietario: 'Contratista',
      unidad: 'Metros',
      precioUnitario: 0,
      categoria: 'OTROS',
    ),
    MaterialCatalogo(
      id: 'MT-604',
      matricula: 'MT-604',
      nombre: 'Tornillo #10 1/2"',
      descripcion: 'TORNILLO AºGº AUTOROSC. #10 1/2"',
      propietario: 'Contratista',
      unidad: 'Unidad',
      precioUnitario: 0.1,
      categoria: 'OTROS',
    ),
    MaterialCatalogo(
      id: 'MT-605',
      matricula: 'MT-605',
      nombre: 'Tornillo #10 3/4"',
      descripcion: 'TORNILLO AºGº AUTOROSC. #10 3/4"',
      propietario: 'Contratista',
      unidad: 'Unidad',
      precioUnitario: 0.2,
      categoria: 'OTROS',
    ),
    MaterialCatalogo(
      id: 'MT-606',
      matricula: 'MT-606',
      nombre: 'Pintura en spray gris',
      descripcion: 'PINTURA EN SPRAY 400ML GRIS #84',
      propietario: 'Contratista',
      unidad: 'Unidad',
      precioUnitario: 8,
      categoria: 'OTROS',
    ),
    MaterialCatalogo(
      id: 'SOP',
      matricula: 'SOP',
      nombre: 'Soporte para interruptor (riel DIN)',
      descripcion: 'SOPORTE AC.70x70MM.P.INTERR.TERMOMAG (RIEL DIN)',
      propietario: 'Contratista',
      unidad: 'Unidad',
      precioUnitario: 7,
      categoria: 'OTROS',
    ),
  ];

  static const List<BaremoCatalogo> _baremos = [
    BaremoCatalogo(
      id: 'SRV01',
      codigo: 'SRV01',
      actividad: 'CAMBIO/REPOSICIÓN DE MEDIDOR MONOFÁSICO ELECTRONICO',
      precio: 50,
      categoria: 'MEDIDOR',
    ),
    BaremoCatalogo(
      id: 'SRV02',
      codigo: 'SRV02',
      actividad:
          'CAMBIO/REPOSICIÓN DE MEDIDOR TRIFÁSICO ELECTRONICO (DECIMALES)',
      precio: 60,
      categoria: 'MEDIDOR',
    ),
    BaremoCatalogo(
      id: 'SRV03',
      codigo: 'SRV03',
      actividad:
          'REPOSICIÓN O CAMBIO DE CORTOCIRCUITO O INTERRUPTOR TERMOMAGNÉTICO',
      precio: 30,
      categoria: 'TERMICO',
    ),
    BaremoCatalogo(
      id: 'SRV04',
      codigo: 'SRV04',
      actividad: 'CAMBIO / INSTALACIÓN DE CAJA TOMA L, LT',
      precio: 100,
      categoria: 'CAJA',
    ),
    BaremoCatalogo(
      id: 'SRV05',
      codigo: 'SRV05',
      actividad: 'CAMBIO / INSTALACIÓN DE CAJA TOMA F1, F2, F3',
      precio: 400,
      categoria: 'CAJA',
    ),
    BaremoCatalogo(
      id: 'SRV06',
      codigo: 'SRV06',
      actividad: 'REPOSICIÓN O CAMBIO DE TAPA',
      precio: 25,
      categoria: 'TAPAS',
    ),
    BaremoCatalogo(
      id: 'SRV07',
      codigo: 'SRV07',
      actividad: 'REPOSICIÓN O CAMBIO DE MICA O VISOR.',
      precio: 15,
      categoria: 'MICAS',
    ),
    BaremoCatalogo(
      id: 'SRV08',
      codigo: 'SRV08',
      actividad: 'RETIRO Y REPOSICIÓN DE REJA.',
      precio: 20,
      categoria: 'REJA',
    ),
    BaremoCatalogo(
      id: 'SRV09',
      codigo: 'SRV09',
      actividad: 'REPOSICIÓN O CAMBIO DE CHAPA',
      precio: 20,
      categoria: 'CERRADURA',
    ),
    BaremoCatalogo(
      id: 'SRV10',
      codigo: 'SRV10',
      actividad: 'RETIRO DE CAJAS L Y LT',
      precio: 80,
      categoria: 'CAJA',
    ),
    BaremoCatalogo(
      id: 'SRV11',
      codigo: 'SRV11',
      actividad: 'MURETE',
      precio: 90,
      categoria: 'MURETE',
    ),
    BaremoCatalogo(
      id: 'SRV12',
      codigo: 'SRV12',
      actividad: 'REVISIÓN DE INSTALACIÓN INTERNAS',
      precio: 45,
      categoria: 'REVISION',
    ),
    BaremoCatalogo(
      id: 'SRV13',
      codigo: 'SRV13',
      actividad: 'VISITA SIN ACTUACIÓN EN VEHICULO',
      precio: 10,
      categoria: 'VISITA',
    ),
  ];

  /// Materiales que agregó la persona (se guardan con sus preferencias).
  static final List<MaterialCatalogo> propios = [];

  /// Precios que puso la oficina, por «b:código» o «m:matrícula».
  static final Map<String, AjustePrecio> ajustes = {};

  /// Lo que se paga del precio base de cada baremo.
  static const factorKSugerido = .88;
  static double factorK = factorKSugerido;

  /// El precio es inventado: viene con la app y nadie lo cambió.
  static bool esDeEjemplo(BaremoCatalogo b) =>
      !esBaremoPropio(b.codigo) && !ajustes.containsKey('b:${b.codigo}');

  static List<MaterialCatalogo> obtenerMateriales() => [
    for (final m in [..._materiales, ...propios])
      switch (ajustes['m:${m.matricula}']) {
        null => m,
        final a => m.con(a),
      },
  ];

  static bool esPropio(String matricula) =>
      propios.any((m) => m.matricula == matricula);

  /// Baremos que creó la persona (se guardan con sus preferencias).
  static final List<BaremoCatalogo> baremosPropios = [];

  static List<BaremoCatalogo> obtenerBaremos() => [
    for (final b in [..._baremos, ...baremosPropios])
      switch (ajustes['b:${b.codigo}']) {
        null => b,
        final a => b.con(a),
      },
  ];

  static bool esBaremoPropio(String codigo) =>
      baremosPropios.any((b) => b.codigo == codigo);

  static MaterialCatalogo? material(String matricula) {
    for (final m in obtenerMateriales()) {
      if (m.matricula == matricula) return m;
    }
    return null;
  }

  static BaremoCatalogo? baremo(String codigo) {
    for (final b in obtenerBaremos()) {
      if (b.codigo == codigo) return b;
    }
    return null;
  }

  /// Ya no se guardan técnicos de ejemplo en el código.
  static List<TecnicoCatalogo> obtenerTecnicos() => const [];
}
