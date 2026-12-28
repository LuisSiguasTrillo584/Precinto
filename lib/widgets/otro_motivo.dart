import 'package:flutter/material.dart';

import '../services/reglas_trabajo.dart';

/// Para escribir un motivo que no está en la lista.
class OtroMotivo extends StatefulWidget {
  final TrabajoRealizado trabajo;
  final VoidCallback onCambio;
  const OtroMotivo({super.key, required this.trabajo, required this.onCambio});

  @override
  State<OtroMotivo> createState() => _OtroMotivoState();
}

class _OtroMotivoState extends State<OtroMotivo> {
  late final _texto = TextEditingController(
    text: widget.trabajo.motivo == motivoOtro ? '' : widget.trabajo.motivo,
  );

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      key: const ValueKey('otro_motivo'),
      controller: _texto,
      autofocus: _texto.text.isEmpty,
      // Aparece debajo de la lista: se acerca hasta verse entero
      scrollPadding: const EdgeInsets.only(top: 20, bottom: 110),
      decoration: const InputDecoration(labelText: '¿Cuál fue el motivo?'),
      onChanged: (x) {
        widget.trabajo.motivo = x.trim().isEmpty ? motivoOtro : x.trim();
        widget.onCambio();
      },
    ),
  );
}
