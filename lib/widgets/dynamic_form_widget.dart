import 'package:flutter/material.dart';

import '../models/campo_formulario.dart';
import '../models/formulario.dart';

class DynamicFormWidget extends StatefulWidget {
  final Formulario formulario;

  const DynamicFormWidget({super.key, required this.formulario});

  @override
  State<DynamicFormWidget> createState() => _DynamicFormWidgetState();
}

class _DynamicFormWidgetState extends State<DynamicFormWidget> {
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: widget.formulario.campos.length,

      itemBuilder: (context, index) {
        final campo = widget.formulario.campos[index];

        switch (campo.tipo) {
          case TipoCampo.texto:
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFormField(
                decoration: InputDecoration(
                  labelText: campo.nombre,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (valor) {
                  campo.valor = valor;
                },
              ),
            );

          case TipoCampo.numero:
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextFormField(
                keyboardType: TextInputType.number,

                decoration: InputDecoration(
                  labelText: campo.nombre,
                  border: const OutlineInputBorder(),
                ),

                onChanged: (valor) {
                  campo.valor = valor;
                },
              ),
            );

          case TipoCampo.fecha:
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),

              child: TextFormField(
                decoration: InputDecoration(
                  labelText: campo.nombre,
                  border: const OutlineInputBorder(),
                ),

                onChanged: (valor) {
                  campo.valor = valor;
                },
              ),
            );

          case TipoCampo.siNo:
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(8),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      campo.nombre,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),

                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile(
                            title: const Text("Sí"),
                            value: "Sí",
                            groupValue: campo.valor,
                            onChanged: (v) {
                              setState(() {
                                campo.valor = v.toString();
                              });
                            },
                          ),
                        ),

                        Expanded(
                          child: RadioListTile(
                            title: const Text("No"),
                            value: "No",
                            groupValue: campo.valor,
                            onChanged: (v) {
                              setState(() {
                                campo.valor = v.toString();
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );

          case TipoCampo.lista:
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),

              child: DropdownButtonFormField(
                items: const [],

                onChanged: (v) {},

                decoration: InputDecoration(
                  labelText: campo.nombre,
                  border: const OutlineInputBorder(),
                ),
              ),
            );
        }
      },
    );
  }
}
