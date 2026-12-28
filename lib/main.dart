import 'package:flutter/material.dart';
import 'modules/splash/splash_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const PrecintoApp());
}

class PrecintoApp extends StatelessWidget {
  const PrecintoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Precinto',
      theme: AppTheme.claro(),
      home: const SplashScreen(),
    );
  }
}
