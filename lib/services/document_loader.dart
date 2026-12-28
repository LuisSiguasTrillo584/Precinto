import 'dart:io';

import '../models/documento.dart';

class DocumentLoader {
  static List<Documento> cargarDesdeCarpeta(String rutaCarpeta) {
    final carpeta = Directory(rutaCarpeta);

    if (!carpeta.existsSync()) {
      return [];
    }

    final archivos = carpeta.listSync();

    List<Documento> documentos = [];

    for (var archivo in archivos) {
      if (archivo is! File) continue;

      final extension = archivo.path.split('.').last.toLowerCase();

      // Extensiones permitidas
      if (!['pdf', 'jpg', 'jpeg', 'png'].contains(extension)) {
        continue;
      }

      documentos.add(
        Documento(
          nombre: archivo.uri.pathSegments.last,
          ruta: archivo.path,
          fecha: archivo.lastModifiedSync(),
          extension: extension,
        ),
      );
    }

    return documentos;
  }
}
