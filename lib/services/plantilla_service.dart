import '../models/plantilla_formulario.dart';

class PlantillaService {
  static List<PlantillaFormularioConfig> obtenerPlantillas() {
    return [inspeccionElectrica(), parteDiarioTrabajo()];
  }

  static PlantillaFormularioConfig inspeccionElectrica() {
    return const PlantillaFormularioConfig(
      id: "inspeccion_electrica",
      nombre: "Notificación de inspección",
      descripcion: "Boleta de inspección eléctrica y solicitud de servicio.",
      secciones: [
        PlantillaSeccionConfig(
          titulo: "DATOS GENERALES",
          campos: [
            PlantillaCampoConfig(
              id: "boleta",
              etiqueta: "N° Boleta",
              tipo: PlantillaCampoTipo.numero,
              obligatorio: true,
            ),
            PlantillaCampoConfig(
              id: "suministro",
              etiqueta: "Suministro",
              tipo: PlantillaCampoTipo.texto,
              obligatorio: true,
            ),
            PlantillaCampoConfig(
              id: "cliente",
              etiqueta: "Cliente",
              tipo: PlantillaCampoTipo.texto,
              obligatorio: true,
            ),
            PlantillaCampoConfig(
              id: "orden",
              etiqueta: "N° Orden",
              tipo: PlantillaCampoTipo.texto,
              obligatorio: true,
            ),
            PlantillaCampoConfig(
              id: "fecha",
              etiqueta: "Fecha",
              tipo: PlantillaCampoTipo.fecha,
              obligatorio: true,
            ),
            PlantillaCampoConfig(
              id: "hora",
              etiqueta: "Hora",
              tipo: PlantillaCampoTipo.hora,
            ),
            PlantillaCampoConfig(
              id: "direccion",
              etiqueta: "Dirección",
              tipo: PlantillaCampoTipo.texto,
              anchoCompleto: true,
            ),
            PlantillaCampoConfig(
              id: "distrito",
              etiqueta: "Distrito",
              tipo: PlantillaCampoTipo.texto,
              obligatorio: true,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "RESULTADO DE LA INSPECCIÓN",
          tipo: PlantillaSeccionTipo.tablaDoble,
          filasTabla: [
            PlantillaFilaTablaConfig(
              concepto: "N° de serie",
              encontradoId: "serie_encontrado",
              instaladoId: "serie_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "N° de medidor",
              encontradoId: "medidor_encontrado",
              instaladoId: "medidor_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Marca",
              encontradoId: "marca_encontrado",
              instaladoId: "marca_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Estado",
              encontradoId: "estado_encontrado",
              instaladoId: "estado_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Factor",
              encontradoId: "factor_encontrado",
              instaladoId: "factor_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Capacidad",
              encontradoId: "capacidad_encontrado",
              instaladoId: "capacidad_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Amperaje",
              encontradoId: "amperaje_encontrado",
              instaladoId: "amperaje_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Tipo / modelo",
              encontradoId: "tipo_modelo_encontrado",
              instaladoId: "tipo_modelo_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Fase",
              encontradoId: "fase_encontrado",
              instaladoId: "fase_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Constantes",
              encontradoId: "constantes_encontrado",
              instaladoId: "constantes_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Sellos",
              encontradoId: "sellos_encontrado",
              instaladoId: "sellos_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Candados",
              encontradoId: "candados_encontrado",
              instaladoId: "candados_instalado",
            ),
            PlantillaFilaTablaConfig(
              concepto: "Sellos bornera",
              encontradoId: "sellos_bornera_encontrado",
              instaladoId: "sellos_bornera_instalado",
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "INTERRUPTOR TERMOMAGNÉTICO",
          campos: [
            PlantillaCampoConfig(
              id: "interruptor_marca",
              etiqueta: "Marca",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "interruptor_tipo",
              etiqueta: "Tipo",
              tipo: PlantillaCampoTipo.lista,
              opciones: ["BIP", "TRIP", "n.d."],
            ),
            PlantillaCampoConfig(
              id: "interruptor_amperaje",
              etiqueta: "Amperaje",
              tipo: PlantillaCampoTipo.lista,
              opciones: ["16", "25", "32", "40", "50", "63", "n.d."],
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "CARGA TOMADA",
          campos: [
            PlantillaCampoConfig(
              id: "carga_r",
              etiqueta: "R",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "carga_s",
              etiqueta: "S",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "carga_t",
              etiqueta: "T",
              tipo: PlantillaCampoTipo.texto,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "PRUEBA DE AISLAMIENTO",
          campos: [
            PlantillaCampoConfig(
              id: "aislamiento_conforme",
              etiqueta: "Conforme",
              tipo: PlantillaCampoTipo.check,
            ),
            PlantillaCampoConfig(
              id: "aislamiento_tierra",
              etiqueta: "Tierra",
              tipo: PlantillaCampoTipo.check,
            ),
            PlantillaCampoConfig(
              id: "aislamiento_bajo",
              etiqueta: "Bajo aislamiento",
              tipo: PlantillaCampoTipo.check,
            ),
            PlantillaCampoConfig(
              id: "aislamiento_valor",
              etiqueta: "Valor Ω",
              tipo: PlantillaCampoTipo.numero,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "SUMINISTROS ALEDAÑOS",
          campos: [
            PlantillaCampoConfig(
              id: "suministro_izq",
              etiqueta: "Izquierda",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "suministro_der",
              etiqueta: "Derecha",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "medidor_izq",
              etiqueta: "Medidor izquierda",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "medidor_der",
              etiqueta: "Medidor derecha",
              tipo: PlantillaCampoTipo.texto,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "INSPECCIÓN DE LOS ACCESORIOS EN CAJA",
          campos: [
            PlantillaCampoConfig(
              id: "caja_conforme",
              etiqueta: "Caja conforme",
              tipo: PlantillaCampoTipo.siNo,
            ),
            PlantillaCampoConfig(
              id: "tapa_conforme",
              etiqueta: "Tapa conforme",
              tipo: PlantillaCampoTipo.siNo,
            ),
            PlantillaCampoConfig(
              id: "cerradura_conforme",
              etiqueta: "Cerradura conforme",
              tipo: PlantillaCampoTipo.siNo,
            ),
            PlantillaCampoConfig(
              id: "caja_cerrada",
              etiqueta: "Se deja caja portamedidor cerrada",
              tipo: PlantillaCampoTipo.siNo,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "OBSERVACIONES",
          campos: [
            PlantillaCampoConfig(
              id: "observaciones",
              etiqueta: "Observaciones",
              tipo: PlantillaCampoTipo.multilinea,
              anchoCompleto: true,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "DATOS DE CIERRE",
          campos: [
            PlantillaCampoConfig(
              id: "usuario_nombre",
              etiqueta: "Nombre del usuario",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "usuario_dni",
              etiqueta: "D.N.I.",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "parentesco",
              etiqueta: "Parentesco",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "tecnico_dni",
              etiqueta: "DNI del técnico",
              tipo: PlantillaCampoTipo.numero,
            ),
            PlantillaCampoConfig(
              id: "tecnico_nombre",
              etiqueta: "Personal contratista",
              tipo: PlantillaCampoTipo.texto,
            ),
          ],
        ),
      ],
    );
  }

  static PlantillaFormularioConfig parteDiarioTrabajo() {
    return const PlantillaFormularioConfig(
      id: "parte_diario_trabajo",
      nombre: "Parte diario de trabajo",
      descripcion:
          "Registro diario de maquinaria, operador y horas trabajadas.",
      secciones: [
        PlantillaSeccionConfig(
          titulo: "DATOS GENERALES",
          campos: [
            PlantillaCampoConfig(
              id: "numero_documento",
              etiqueta: "N° Documento",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "empresa",
              etiqueta: "Empresa",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "frente",
              etiqueta: "Frente",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "fecha",
              etiqueta: "Fecha",
              tipo: PlantillaCampoTipo.fecha,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "MAQUINARIA Y OPERADOR",
          campos: [
            PlantillaCampoConfig(
              id: "operador",
              etiqueta: "Operador",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "maquina",
              etiqueta: "Máquina",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "labor",
              etiqueta: "Labor",
              tipo: PlantillaCampoTipo.texto,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "HORAS DE TRABAJO",
          campos: [
            PlantillaCampoConfig(
              id: "hora_inicio",
              etiqueta: "Hora inicio",
              tipo: PlantillaCampoTipo.hora,
            ),
            PlantillaCampoConfig(
              id: "hora_fin",
              etiqueta: "Hora fin",
              tipo: PlantillaCampoTipo.hora,
            ),
            PlantillaCampoConfig(
              id: "total_horas",
              etiqueta: "Total horas",
              tipo: PlantillaCampoTipo.numero,
            ),
            PlantillaCampoConfig(
              id: "valor_hora",
              etiqueta: "Valor por hora",
              tipo: PlantillaCampoTipo.numero,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "RESPONSABLES",
          campos: [
            PlantillaCampoConfig(
              id: "ingeniero_cargo",
              etiqueta: "Ingeniero a cargo",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "responsable_campo",
              etiqueta: "Responsable del campo",
              tipo: PlantillaCampoTipo.texto,
            ),
            PlantillaCampoConfig(
              id: "responsable_maquinaria",
              etiqueta: "Responsable de maquinaria",
              tipo: PlantillaCampoTipo.texto,
            ),
          ],
        ),

        PlantillaSeccionConfig(
          titulo: "OBSERVACIONES",
          campos: [
            PlantillaCampoConfig(
              id: "observaciones",
              etiqueta: "Observaciones",
              tipo: PlantillaCampoTipo.multilinea,
              anchoCompleto: true,
            ),
          ],
        ),
      ],
    );
  }
}
