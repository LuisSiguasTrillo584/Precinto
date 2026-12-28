enum PlantillaCampoTipo {
  texto,
  numero,
  fecha,
  hora,
  lista,
  siNo,
  check,
  multilinea,
}

enum PlantillaSeccionTipo { normal, tablaDoble }

enum ModoDestinoExcel { columna, celda }

class DestinoExcelConfig {
  final ModoDestinoExcel modo;
  final String hoja;
  final String encabezado;
  final String columna;
  final String celda;

  const DestinoExcelConfig({
    this.modo = ModoDestinoExcel.columna,
    this.hoja = "Hoja1",
    this.encabezado = "",
    this.columna = "",
    this.celda = "",
  });
}

class PlantillaCampoConfig {
  final String id;
  final String etiqueta;
  final PlantillaCampoTipo tipo;
  final bool obligatorio;
  final bool anchoCompleto;
  final List<String> opciones;
  final DestinoExcelConfig excel;

  const PlantillaCampoConfig({
    required this.id,
    required this.etiqueta,
    required this.tipo,
    this.obligatorio = false,
    this.anchoCompleto = false,
    this.opciones = const [],
    this.excel = const DestinoExcelConfig(),
  });
}

class PlantillaFilaTablaConfig {
  final String concepto;
  final String encontradoId;
  final String instaladoId;

  const PlantillaFilaTablaConfig({
    required this.concepto,
    required this.encontradoId,
    required this.instaladoId,
  });
}

class PlantillaSeccionConfig {
  final String titulo;
  final PlantillaSeccionTipo tipo;
  final List<PlantillaCampoConfig> campos;
  final List<PlantillaFilaTablaConfig> filasTabla;

  const PlantillaSeccionConfig({
    required this.titulo,
    this.tipo = PlantillaSeccionTipo.normal,
    this.campos = const [],
    this.filasTabla = const [],
  });
}

class PlantillaFormularioConfig {
  final String id;
  final String nombre;
  final String descripcion;
  final List<PlantillaSeccionConfig> secciones;

  const PlantillaFormularioConfig({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.secciones,
  });
}
