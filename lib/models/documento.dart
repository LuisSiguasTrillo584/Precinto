enum EstadoDocumento { pendiente, digitado, revisado, error }

class Documento {
  final String nombre;
  final String ruta;
  final DateTime fecha;
  final String extension;

  EstadoDocumento estado;

  Documento({
    required this.nombre,
    required this.ruta,
    required this.fecha,
    required this.extension,
    this.estado = EstadoDocumento.pendiente,
  });
}
