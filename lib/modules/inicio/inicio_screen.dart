import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/ejemplos_service.dart';
import '../../services/preferencias_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/logo_precinto.dart';
import '../../widgets/piezas.dart';
import '../home/home_screen.dart';

/// La primera vez, cada quien dice qué hace. Después se cambia arriba.
class InicioScreen extends StatelessWidget {
  const InicioScreen({super.key});

  static Future<void> _entrar(BuildContext context, String modo) async {
    // Guardarlo no hace esperar: la pantalla cambia de inmediato
    unawaited(PreferenciasService.instancia.cambiar(modo: modo));
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
    );
  }

  static Future<void> _ejemplos(BuildContext context) async {
    try {
      await PreferenciasService.instancia.cambiar(modo: 'campo');
      await EjemplosService.instancia.entrar();
    } catch (e) {
      if (context.mounted) avisar(context, 'No se abrieron los ejemplos: $e');
      return;
    }
    if (context.mounted) await _entrar(context, 'campo');
  }

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme;
    Widget opcion(String clave, String t, String d, VoidCallback onTap) =>
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: AppColors.bordeCampo),
          ),
          child: InkWell(
            key: ValueKey(clave),
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t,
                          style: estilo.titleMedium!.copyWith(fontSize: 21),
                        ),
                        const SizedBox(height: 2),
                        Text(d, style: const TextStyle(fontSize: 16)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.petroleo),
                ],
              ),
            ),
          ),
        );
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: LogoPrecinto(alto: 72)),
                const SizedBox(height: 16),
                Text(
                  '¿Dónde trabajas?',
                  textAlign: TextAlign.center,
                  style: estilo.titleLarge!.copyWith(fontSize: 30),
                ),
                const SizedBox(height: 24),
                opcion(
                  'inicio_campo',
                  'En campo',
                  'Atender órdenes, hacer la boleta y pedir la firma.',
                  () => _entrar(context, 'campo'),
                ),
                const SizedBox(height: 12),
                opcion(
                  'inicio_oficina',
                  'En oficina',
                  'Digitar boletas escaneadas y armar el Excel del día.',
                  () => _entrar(context, 'oficina'),
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => _ejemplos(context),
                  child: const Text('Conocerlo primero con datos de ejemplo'),
                ),
                const SizedBox(height: 4),
                Text(
                  'Puedes cambiar entre campo y oficina cuando quieras.',
                  textAlign: TextAlign.center,
                  style: estilo.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
