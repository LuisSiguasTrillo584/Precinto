import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Piezas pequeñas que se repiten en toda la app.

/// Aviso corto abajo a la izquierda, donde no tapa los botones.
void avisar(BuildContext context, String texto, {VoidCallback? deshacer}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  final ancho = MediaQuery.sizeOf(context).width;
  final letra = MediaQuery.textScalerOf(context).scale(1);
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        margin: EdgeInsets.fromLTRB(
          24,
          0,
          (ancho - 24 - 460 * letra).clamp(24, double.infinity),
          20,
        ),
        content: Text(texto),
        duration: const Duration(seconds: 5),
        persist: false,
        action: deshacer == null
            ? null
            : SnackBarAction(label: 'Deshacer', onPressed: deshacer),
      ),
    );
}

class Tecla extends StatelessWidget {
  final String texto;
  final bool clara;
  const Tecla(this.texto, {super.key, this.clara = false});

  @override
  Widget build(BuildContext context) {
    final c = clara ? Colors.white : AppColors.tintaSuave;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          border: Border.all(color: c),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          texto,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: c),
        ),
      ),
    );
  }
}

class Etiqueta extends StatelessWidget {
  final String texto;
  final bool aviso;
  const Etiqueta(this.texto, {super.key, this.aviso = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: aviso ? AppColors.naranjaCrema : AppColors.celeste,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: 13,
        color: aviso ? AppColors.naranjaTexto : AppColors.petroleoOscuro,
      ),
    ),
  );
}

class CuadroMarca extends StatelessWidget {
  final bool marcada;
  const CuadroMarca(this.marcada, {super.key});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 120),
    width: 18,
    height: 18,
    decoration: BoxDecoration(
      color: marcada ? AppColors.petroleo : Colors.white,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(
        color: marcada ? AppColors.petroleo : AppColors.bordeCampo,
        width: 1.5,
      ),
    ),
    child: marcada
        ? const Icon(Icons.check, size: 14, color: Colors.white)
        : null,
  );
}

class CasillaPrecinto extends StatelessWidget {
  final String texto;
  final bool marcada;
  final String? atajo;
  final VoidCallback onTap;

  const CasillaPrecinto({
    super.key,
    required this.texto,
    required this.marcada,
    required this.onTap,
    this.atajo,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    checked: marcada,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radio),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: atajo == null ? MainAxisSize.min : MainAxisSize.max,
          children: [
            CuadroMarca(marcada),
            const SizedBox(width: 9),
            Flexible(
              fit: atajo == null ? FlexFit.loose : FlexFit.tight,
              child: Text(texto),
            ),
            if (atajo != null) ...[const SizedBox(width: 6), Tecla(atajo!)],
          ],
        ),
      ),
    ),
  );
}

class OpcionBoton extends StatelessWidget {
  final String texto;
  final String nombre;
  final bool elegida;
  final VoidCallback onTap;

  const OpcionBoton({
    super.key,
    required this.texto,
    required this.nombre,
    required this.elegida,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: elegida,
    label: nombre,
    excludeSemantics: true,
    child: Material(
      color: elegida ? AppColors.petroleo : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radio),
        side: BorderSide(
          color: elegida ? AppColors.petroleo : AppColors.bordeCampo,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radio),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text(
            texto,
            style: TextStyle(color: elegida ? Colors.white : AppColors.tinta),
          ),
        ),
      ),
    ),
  );
}
