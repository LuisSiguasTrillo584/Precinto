import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/logo_precinto.dart';

/// Versión que ve el usuario. Una prueba comprueba que sea la de pubspec.yaml.
const versionPrecinto = '2.6.0';
const derechosPrecinto =
    '© 2026 Luis Enrique Siguas Trillo. Todos los derechos reservados.';

/// Qué es Precinto, de dónde salió y qué hace con los datos.
class AcercaDe extends StatelessWidget {
  const AcercaDe({super.key});

  static Future<void> abrir(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => const AcercaDe());

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme;
    Widget parte(String titulo, String texto) => Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: estilo.titleMedium),
          const SizedBox(height: 3),
          Text(texto, style: const TextStyle(height: 1.45)),
        ],
      ),
    );
    return Dialog(
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520 * MediaQuery.textScalerOf(context).scale(1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: AppColors.crema,
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
              child: Row(
                children: [
                  const LogoPrecinto(alto: 58),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Precinto',
                          style: estilo.titleLarge!.copyWith(fontSize: 28),
                        ),
                        const Text('Boletas de servicio para medidores'),
                        Text(
                          'Versión $versionPrecinto',
                          style: estilo.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 2, 28, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    parte(
                      'Por qué lo hice',
                      'Trabajé en campo dando mantenimiento a medidores de '
                          'luz. En cada casa tenía que quitarme tres guantes '
                          'de seguridad para llenar la boleta a mano. '
                          'Después, en la oficina, alguien volvía a escribir '
                          'lo mismo en Excel.\n\n'
                          'Hice Precinto para no cargar con tantas boletas, '
                          'escribirlas en menos tiempo y aumentar la '
                          'producción: con menos papeleo, se puede dar '
                          'mantenimiento a más clientes.\n\n'
                          'La boleta se hace una sola vez. El técnico marca '
                          'lo que hizo, el cliente ve qué cambió en su '
                          'medidor y firma, y la oficina recibe todo '
                          'listo.\n\n'
                          'Se llama así por el precinto, el sello que se '
                          'coloca en el medidor al terminar.',
                    ),
                    parte(
                      'Tus datos',
                      'Funciona sin internet y no envía nada. Las boletas se '
                          'guardan solo en esta computadora. Los códigos y '
                          'precios que trae son inventados.',
                    ),
                    const SizedBox(height: 22),
                    const Divider(),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 20,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Image.asset(
                          'assets/branding/leon_creador.png',
                          width: 120,
                          height: 120,
                          fit: BoxFit.contain,
                          semanticLabel: 'Emblema del creador: un león',
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Desarrollado por', style: estilo.bodySmall),
                            Text(
                              'Luis Enrique Siguas Trillo',
                              style: estilo.titleMedium,
                            ),
                            const Text('Ingeniería Mecatrónica'),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(derechosPrecinto, style: estilo.bodySmall),
                  ],
                ),
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 20, 10),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: 'Precinto',
                      applicationVersion: versionPrecinto,
                      applicationLegalese: derechosPrecinto,
                      applicationIcon: const Padding(
                        padding: EdgeInsets.all(12),
                        child: LogoPrecinto(alto: 48),
                      ),
                    ),
                    child: const Text('Licencias de terceros'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cerrar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
