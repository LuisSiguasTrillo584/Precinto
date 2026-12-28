import '../models/documento.dart';

class DocumentManager {
  // Lista de documentos cargados
  final List<Documento> documentos = [];

  // Índice del documento actual
  int indiceActual = 0;

  // Documento actual
  Documento? get documentoActual {
    if (documentos.isEmpty) return null;

    return documentos[indiceActual];
  }

  // Total documentos
  int get totalDocumentos => documentos.length;

  // Agregar un documento
  void agregarDocumento(Documento documento) {
    documentos.add(documento);
  }

  // Agregar varios documentos
  void agregarDocumentos(List<Documento> lista) {
    documentos.addAll(lista);
  }

  // Siguiente documento
  void siguiente() {
    if (documentos.isEmpty) return;

    if (indiceActual < documentos.length - 1) {
      indiceActual++;
    }
  }

  // Documento anterior
  void anterior() {
    if (documentos.isEmpty) return;

    if (indiceActual > 0) {
      indiceActual--;
    }
  }

  // Marcar como digitado
  void marcarDigitado() {
    if (documentoActual == null) return;

    documentoActual!.estado = EstadoDocumento.digitado;
  }

  // Marcar como revisado
  void marcarRevisado() {
    if (documentoActual == null) return;

    documentoActual!.estado = EstadoDocumento.revisado;
  }

  // Reiniciar lista
  void limpiar() {
    documentos.clear();
    indiceActual = 0;
  }
}
