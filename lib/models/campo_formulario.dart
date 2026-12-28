enum TipoCampo { texto, numero, fecha, siNo, lista }

class CampoFormulario {
  String nombre;

  TipoCampo tipo;

  String valor;

  String hojaExcel;
  String celdaExcel;

  CampoFormulario({
    required this.nombre,
    required this.tipo,
    this.valor = "",
    this.hojaExcel = "Hoja1",
    this.celdaExcel = "",
  });
}
