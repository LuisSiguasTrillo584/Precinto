class MaterialCatalogo {
  final String id;
  final String matricula;

  /// Descripción oficial, tal como va en la hoja MATERIALES.
  final String descripcion;

  /// Nombre corto y fácil de leer para la pantalla.
  final String nombre;
  final String propietario;
  final String unidad;
  final double precioUnitario;

  /// Tipo de actuación al que pertenece (MEDIDOR, CERRADURA, MICAS, TAPAS,
  /// TERMICO) o "OTROS" si es un material de apoyo.
  final String categoria;

  /// Código con el que sale en el Excel. Es el de la empresa si se cargaron
  /// sus precios; [matricula] sigue siendo el que usa la app por dentro.
  final String codigoOficial;

  const MaterialCatalogo({
    required this.id,
    required this.matricula,
    required this.descripcion,
    required this.propietario,
    required this.unidad,
    required this.precioUnitario,
    required this.categoria,
    String? nombre,
    String? codigoOficial,
  }) : nombre = nombre ?? descripcion,
       codigoOficial = codigoOficial ?? matricula;

  MaterialCatalogo con(AjustePrecio a) => MaterialCatalogo(
    id: id,
    matricula: matricula,
    descripcion: descripcion,
    nombre: nombre,
    propietario: propietario,
    unidad: unidad,
    precioUnitario: a.precio,
    categoria: categoria,
    codigoOficial: a.codigo ?? codigoOficial,
  );

  Map<String, dynamic> toJson() => {
    'codigo': matricula,
    'nombre': nombre,
    'unidad': unidad,
    if (descripcion != nombre.toUpperCase()) 'descripcion': descripcion,
    if (propietario.isNotEmpty) 'propietario': propietario,
    if (precioUnitario > 0) 'precio': precioUnitario,
    if (categoria != 'OTROS') 'categoria': categoria,
  };

  /// Material agregado por la persona o cargado con los precios.
  factory MaterialCatalogo.deJson(Map<String, dynamic> j) => MaterialCatalogo(
    id: j['codigo'] as String,
    matricula: j['codigo'] as String,
    nombre: j['nombre'] as String,
    descripcion:
        j['descripcion'] as String? ?? (j['nombre'] as String).toUpperCase(),
    propietario: j['propietario'] as String? ?? '',
    unidad: j['unidad'] as String? ?? 'Unidad',
    precioUnitario: (j['precio'] as num? ?? 0).toDouble(),
    categoria: j['categoria'] as String? ?? 'OTROS',
  );

  bool get esPorMetro => unidad.toLowerCase().startsWith('metro');
}

/// Precio puesto por la oficina, con su código si es otro. Cero: sin precio.
class AjustePrecio {
  final double precio;
  final String? codigo;
  const AjustePrecio(this.precio, [this.codigo]);

  Map<String, dynamic> toJson() => {
    'precio': precio,
    if (codigo != null) 'codigo': codigo,
  };

  factory AjustePrecio.deJson(Map<String, dynamic> j) => AjustePrecio(
    (j['precio'] as num? ?? 0).toDouble(),
    j['codigo'] as String?,
  );
}

class BaremoCatalogo {
  final String id;
  final String codigo;
  final String actividad;
  final double precio;
  final String categoria;

  /// Código con el que sale en el Excel (ver [MaterialCatalogo]).
  final String codigoOficial;

  const BaremoCatalogo({
    required this.id,
    required this.codigo,
    required this.actividad,
    required this.precio,
    required this.categoria,
    String? codigoOficial,
  }) : codigoOficial = codigoOficial ?? codigo;

  BaremoCatalogo con(AjustePrecio a) => BaremoCatalogo(
    id: id,
    codigo: codigo,
    actividad: actividad,
    precio: a.precio,
    categoria: categoria,
    codigoOficial: a.codigo ?? codigoOficial,
  );

  Map<String, dynamic> toJson() => {
    'codigo': codigo,
    'trabajo': actividad,
    'precio': precio,
    if (categoria != 'OTROS') 'categoria': categoria,
  };

  /// Baremo creado por la persona.
  factory BaremoCatalogo.deJson(Map<String, dynamic> j) => BaremoCatalogo(
    id: j['codigo'] as String,
    codigo: j['codigo'] as String,
    actividad: j['trabajo'] as String,
    precio: (j['precio'] as num? ?? 0).toDouble(),
    categoria: j['categoria'] as String? ?? 'OTROS',
  );
}

class TecnicoCatalogo {
  final String id;
  final String dni;
  final String nombre;
  final String zona;

  const TecnicoCatalogo({
    required this.id,
    required this.dni,
    required this.nombre,
    required this.zona,
  });
}
