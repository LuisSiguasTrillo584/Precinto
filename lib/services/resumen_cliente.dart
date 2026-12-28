import '../models/firma.dart';
import 'lote_service.dart';
import 'reglas_trabajo.dart';

/// Una cosa que se hizo, contada en palabras sencillas para el cliente.
class PuntoResumen {
  /// Clave que usa el dibujo: med, pre, ter, lim, tap, mic, cer, rot, pin, rej.
  final String clave;
  final String titulo;
  final String detalle;
  const PuntoResumen(this.clave, this.titulo, this.detalle);
}

class LecturaResumen {
  final String etiqueta;
  final String valor;
  const LecturaResumen(this.etiqueta, this.valor);
}

/// Resumen del trabajo para el cliente. Se arma solo con la boleta digitada:
/// no agrega datos que la boleta no tenga, ni muestra precios ni el DNI.
class ResumenCliente {
  final String titulo;
  final String boleta;
  final String suministro;
  final String direccion;
  final String fecha;
  final String cliente;
  final String atendio;
  final String tecnico;
  final bool trifasico;
  final bool realizado;
  final String explicacion;
  final String numeroMedidor;
  final String lecturaEnPantalla;
  final List<PuntoResumen> puntos;
  final List<LecturaResumen> lecturas;

  /// Marca, fase y número del medidor que queda instalado.
  final String medidor;

  /// Lo que se encontró, dicho para el cliente.
  final List<String> observaciones;
  final Firma? firmaCliente;
  final Firma? firmaTecnico;

  const ResumenCliente({
    required this.titulo,
    required this.boleta,
    required this.suministro,
    required this.direccion,
    required this.fecha,
    required this.cliente,
    required this.atendio,
    required this.tecnico,
    required this.trifasico,
    required this.realizado,
    required this.explicacion,
    required this.numeroMedidor,
    required this.lecturaEnPantalla,
    required this.puntos,
    required this.lecturas,
    this.medidor = '',
    this.observaciones = const [],
    this.firmaCliente,
    this.firmaTecnico,
  });

  /// Número con el que aparece cada pieza en el dibujo y en la lista.
  int? numero(String clave) {
    final i = puntos.indexWhere((p) => p.clave == clave);
    return i < 0 ? null : i + 1;
  }

  factory ResumenCliente.deBoleta(BoletaDigitada b) {
    String v(String id) {
      final t = (b.campos[id] ?? '').trim();
      return t.toLowerCase() == nd ? '' : t;
    }

    final t = b.trabajo;
    final hecho = t.resultado == Resultado.realizado;
    final tri = b.trifasico;
    final cambioMedidor = hecho && t.actividadesMarcadas.contains('MED');
    bool usa(String matricula) => (t.materiales[matricula] ?? 0) > 0;
    bool hizo(String id) => hecho && t.actividadesMarcadas.contains(id);

    final numeroNuevo = v('medidor_instalado');
    final puntos = <PuntoResumen>[
      if (cambioMedidor)
        PuntoResumen(
          'med',
          'Medidor nuevo',
          '${tri ? 'Trifásico' : 'Monofásico'}'
              '${numeroNuevo.isEmpty ? '' : ', N.º\u00a0$numeroNuevo'}',
        ),
      if (hecho && usa('MT-601'))
        const PuntoResumen(
          'pre',
          'Precinto de seguridad',
          'Azul, en las conexiones del medidor',
        ),
      if (hizo('TER'))
        PuntoResumen('ter', 'Interruptor nuevo', switch (true) {
          _ when usa('MT-201') => 'De dos polos, 25\u00a0A',
          _ when usa('MT-202') => 'De dos polos, 50\u00a0A',
          _ when usa('MT-203') => 'De tres polos, 32\u00a0A',
          _ when usa('MT-204') => 'De tres polos, 63\u00a0A',
          _ => 'Protege tu instalación',
        }),
      if (hecho && t.adicionales.contains('Limpieza'))
        const PuntoResumen('lim', 'Limpieza', 'Limpiamos la caja del medidor'),
      if (hizo('TAP'))
        PuntoResumen(
          'tap',
          'Tapa nueva',
          'Para caja ${tri ? 'trifásica' : 'monofásica'}',
        ),
      if (hizo('MIC'))
        PuntoResumen(
          'mic',
          'Mica nueva',
          '${_mica(t, tri)}, para leer bien el consumo',
        ),
      if (hizo('CER'))
        PuntoResumen(
          'cer',
          'Cerradura nueva',
          usa('MT-402') ? 'Con su adaptador' : 'Para proteger tu medidor',
        ),
      if (hecho && t.adicionales.contains('Rotulado'))
        const PuntoResumen(
          'rot',
          'Rotulado',
          'Tu número de suministro, a la vista',
        ),
      if (hecho && t.adicionales.contains('Pintado'))
        const PuntoResumen('pin', 'Pintado', 'Pintamos la caja del medidor'),
      if (hizo('REJ'))
        const PuntoResumen(
          'rej',
          'Reja',
          'La retiramos y la volvimos a colocar',
        ),
      if (hecho && t.baremosExtra.isNotEmpty)
        PuntoResumen(
          'otr',
          'También hicimos',
          (t.baremosExtra.toList()..sort()).map(nombreBaremo).join(', '),
        ),
    ];

    LecturaResumen lectura(String que, String numero, String valor) =>
        LecturaResumen(
          numero.isEmpty ? que : '$que, N.º\u00a0$numero',
          '${_miles(valor)}\u00a0kWh',
        );
    final numeroAnterior = v('medidor_encontrado');
    final leido = v('estado_encontrado');
    final inicial = v('estado_instalado');

    final marca = v(cambioMedidor ? 'marca_instalado' : 'marca_encontrado');
    final numero = cambioMedidor ? numeroNuevo : numeroAnterior;
    // En una visita puede no saberse la fase: solo se dice si está anotada
    final faseSegura =
        hecho || v('fase_encontrado').isNotEmpty || v('fase_instalado') != '';
    final medidor = marca.isEmpty && numero.isEmpty
        ? ''
        : [
            if (marca.isNotEmpty) 'Marca $marca',
            if (faseSegura) tri ? 'Trifásico' : 'Monofásico',
            if (numero.isNotEmpty) 'N.º\u00a0$numero',
          ].join(' · ');

    final direccion = [
      v('direccion'),
      v('distrito'),
    ].where((x) => x.isNotEmpty).map(sinGritar).join(', ');
    final hora = v('hora');

    return ResumenCliente(
      titulo: !hecho
          ? 'Visitamos tu medidor'
          : cambioMedidor
          ? 'Cambiamos tu medidor${tri ? ' trifásico' : ''}'
          : 'Dimos mantenimiento a tu medidor',
      boleta: v('boleta'),
      suministro: v('suministro'),
      direccion: direccion,
      fecha: '${_fechaLarga(v('fecha'))}${hora.isEmpty ? '' : ', $hora'}',
      cliente: sinGritar(v('cliente')),
      atendio: sinGritar(v('usuario_nombre')),
      tecnico: sinGritar(v('tecnico_nombre')),
      trifasico: tri,
      realizado: hecho,
      explicacion: hecho ? '' : _motivoAmable(t.motivo),
      numeroMedidor: cambioMedidor ? numeroNuevo : numeroAnterior,
      lecturaEnPantalla: cambioMedidor ? inicial : leido,
      puntos: puntos,
      medidor: medidor,
      observaciones: t.hallazgos.map(_paraCliente).toList(),
      // Si la oficina cambió algo, la firma ya no respalda lo impreso
      firmaCliente: b.corregida ? null : b.firmaCliente,
      firmaTecnico: b.corregida ? null : b.firmaTecnico,
      lecturas: [
        if (cambioMedidor && leido.isNotEmpty)
          lectura('Medidor retirado', numeroAnterior, leido),
        if (cambioMedidor && inicial.isNotEmpty)
          lectura('Medidor nuevo', numeroNuevo, inicial),
        if (!cambioMedidor && leido.isNotEmpty)
          lectura('Es el mismo medidor', numeroAnterior, leido),
      ],
    );
  }

  static String _paraCliente(String h) => switch (h) {
    corrienteEnTapa =>
      'Detectamos corriente en la tapa de tu medidor. Por seguridad, no la '
          'toques hasta que la revisen.',
    'Cables expuestos' =>
      'Hay cables expuestos en la caja. Por seguridad, no los toques.',
    'Caja dañada' => 'La caja de tu medidor está dañada.',
    'Humedad en la caja' => 'Encontramos humedad en la caja de tu medidor.',
    _ => h.endsWith('.') ? h : '$h.',
  };

  static String medidaMica(bool grande) =>
      grande ? '120\u00a0×\u00a0110\u00a0mm' : '110\u00a0×\u00a085\u00a0mm';

  static String _mica(TrabajoRealizado t, bool tri) => medidaMica(
    (t.materiales['MT-502'] ?? 0) > 0 ||
        ((t.materiales['MT-501'] ?? 0) <= 0 && tri),
  );

  /// Motivo dicho con delicadeza: nunca culpa al cliente.
  static String _motivoAmable(String motivo) => switch (motivo) {
    'El cliente no autorizó el trabajo' ||
    'El cliente no permitió el trabajo' ||
    'No había nadie en el lugar' =>
      'El trabajo quedó pendiente. Podemos coordinar otra visita.',
    'Servicio ya normalizado' =>
      'Tu servicio ya estaba en orden, así que no fue necesario intervenir.',
    'Reja o candado, sin acceso' || 'Reja soldada' =>
      'No pudimos llegar al medidor. Podemos coordinar otra visita.',
    'Servicio en poste: otra área' =>
      'Tu servicio está en el poste. Lo atenderá otra área.',
    'Caja en riesgo, requiere traslado' =>
      'La caja necesita cambiar de lugar antes de continuar.',
    'Servicio interno' =>
      'Tu medidor está dentro del predio. Podemos coordinar otra visita.',
    _ => 'El trabajo quedó pendiente en esta visita.',
  };

  static String _miles(String s) {
    final n = double.tryParse(s.replaceAll(',', '.'));
    if (n == null) return s;
    final entero = n.truncate().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => '\u00a0',
    );
    final decimales = s.replaceAll(',', '.').split('.');
    final d = decimales.length > 1
        ? decimales[1].replaceAll(RegExp(r'0+$'), '')
        : '';
    return d.isEmpty ? entero : '$entero,$d';
  }

  static String _fechaLarga(String s) {
    final f = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$').firstMatch(s);
    if (f == null) return s;
    const meses = [
      'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', //
      'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
    ];
    final m = int.parse(f.group(2)!);
    if (m < 1 || m > 12) return s;
    return '${int.parse(f.group(1)!)} de ${meses[m - 1]} de ${f.group(3)}';
  }

  /// "AV. LOS PINOS 312" → "Av. Los Pinos 312". Solo cambia lo que está
  /// escrito todo en mayúsculas.
  static String sinGritar(String s) {
    if (s != s.toUpperCase()) return s;
    const menores = {'de', 'del', 'la', 'las', 'los', 'el', 'y'};
    final palabras = s.toLowerCase().split(' ');
    return [
      for (var i = 0; i < palabras.length; i++)
        if (palabras[i].isEmpty)
          ''
        else if (const {
          'sac',
          'sa',
          'eirl',
          'srl',
          'mz',
          'lt',
        }.contains(palabras[i].replaceAll('.', '')))
          palabras[i].toUpperCase()
        else if (menores.contains(palabras[i]) &&
            i > 0 &&
            !palabras[i - 1].endsWith('.'))
          palabras[i]
        else
          palabras[i][0].toUpperCase() + palabras[i].substring(1),
    ].join(' ');
  }
}
