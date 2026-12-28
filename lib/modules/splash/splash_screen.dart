import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/preferencias_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/logo_precinto.dart';
import '../home/home_screen.dart';
import '../inicio/inicio_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    final listas = PreferenciasService.instancia.cargar();

    // Controla la animación de aparición (fade in)
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    // Define la transición de opacidad (0 = invisible, 1 = visible)
    _fade = Tween<double>(begin: 0, end: 1).animate(_controller);

    // Inicia la animación al cargar la pantalla
    _controller.forward();

    // Espera un momento corto antes de ir a la pantalla principal
    Timer(const Duration(milliseconds: 1400), () async {
      await listas;
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PreferenciasService.instancia.modo.isEmpty
              ? const InicioScreen()
              : const HomeScreen(),
        ),
      );
    });
  }

  @override
  void dispose() {
    // Libera recursos de la animación para evitar consumo innecesario
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: FadeTransition(
        opacity: _fade,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LogoPrecinto(alto: 96),
            const SizedBox(height: 18),
            Text(
              'Precinto',
              style: Theme.of(
                context,
              ).textTheme.titleLarge!.copyWith(fontSize: 40),
            ),
            const SizedBox(height: 4),
            const Text(
              'Boletas de servicio para medidores',
              style: TextStyle(fontSize: 16, color: AppColors.tintaSuave),
            ),
          ],
        ),
      ),
    ),
  );
}
