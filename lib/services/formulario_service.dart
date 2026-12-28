import '../models/campo_formulario.dart';
import '../models/formulario.dart';

class FormularioService {
  static Formulario obtenerFormularioPrueba() {
    return Formulario(
      nombre: "Inspección",

      campos: [
        CampoFormulario(nombre: "Suministro", tipo: TipoCampo.texto),

        CampoFormulario(nombre: "Cliente", tipo: TipoCampo.texto),

        CampoFormulario(nombre: "Dirección", tipo: TipoCampo.texto),

        CampoFormulario(nombre: "Distrito", tipo: TipoCampo.texto),

        CampoFormulario(nombre: "N° Medidor", tipo: TipoCampo.texto),

        CampoFormulario(nombre: "Marca", tipo: TipoCampo.texto),

        CampoFormulario(nombre: "Estado", tipo: TipoCampo.numero),

        CampoFormulario(nombre: "Fecha", tipo: TipoCampo.fecha),
      ],
    );
  }
}
