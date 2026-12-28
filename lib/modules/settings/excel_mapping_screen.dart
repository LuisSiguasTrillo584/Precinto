import 'package:flutter/material.dart';

import '../../models/formulario.dart';

class ExcelMappingScreen extends StatefulWidget {
  final Formulario formulario;

  const ExcelMappingScreen({super.key, required this.formulario});

  @override
  State<ExcelMappingScreen> createState() => _ExcelMappingScreenState();
}

class _ExcelMappingScreenState extends State<ExcelMappingScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Configuración Excel")),

      body: ListView.builder(
        itemCount: widget.formulario.campos.length,

        itemBuilder: (context, index) {
          final campo = widget.formulario.campos[index];

          return Card(
            child: ListTile(
              title: Text(campo.nombre),

              subtitle: Text("Celda: ${campo.celdaExcel}"),

              trailing: SizedBox(
                width: 100,

                child: TextFormField(
                  initialValue: campo.celdaExcel,

                  onChanged: (valor) {
                    campo.celdaExcel = valor.toUpperCase();
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
