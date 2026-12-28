import 'package:flutter/material.dart';

/// Colores de Precinto.
///
/// Un azul petróleo como único acento, blanco y celeste claro de base, crema
/// para lo que identifica a la boleta y cremas suaves para los avisos.
class AppColors {
  static const petroleo = Color(0xFF1B5A78);
  static const petroleoOscuro = Color(0xFF12465F);
  static const celeste = Color(0xFFE3F0F6);
  static const celesteBorde = Color(0xFFBCD9E7);
  static const fondo = Color(0xFFF4F8FA);
  static const mesa = Color(0xFFDFE7EA);
  static const superficie = Colors.white;
  static const tinta = Color(0xFF12303D);
  static const tintaSuave = Color(0xFF4D6873);
  static const borde = Color(0xFFD9E4E9);
  static const bordeCampo = Color(0xFF738B95);

  static const crema = Color(0xFFFAF4E6);
  static const cremaBorde = Color(0xFFEADFC4);
  static const naranjaCrema = Color(0xFFF8E0C4);
  static const naranjaTexto = Color(0xFF6B4310);
  static const rojoCrema = Color(0xFFF3CFC4);
  static const rojoTexto = Color(0xFF74301F);
  static const verdeTexto = Color(0xFF215C46);
}

class AppTheme {
  static const radio = 6.0;

  /// Letra de placas y números de serie (viene con Windows).
  static const titulos = 'Bahnschrift';

  /// Números alineados, para series, lecturas y boletas.
  static const cifras = TextStyle(
    fontFamily: titulos,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static ThemeData claro() {
    final base =
        ColorScheme.fromSeed(
          seedColor: AppColors.petroleo,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.petroleo,
          onPrimary: Colors.white,
          primaryContainer: AppColors.celeste,
          onPrimaryContainer: AppColors.petroleoOscuro,
          surface: AppColors.superficie,
          onSurface: AppColors.tinta,
          onSurfaceVariant: AppColors.tintaSuave,
          outline: AppColors.bordeCampo,
          outlineVariant: AppColors.borde,
          error: AppColors.rojoTexto,
        );

    final bordeRedondo = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radio),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: base,
      scaffoldBackgroundColor: Colors.white,
      fontFamily: 'Segoe UI',
      visualDensity: VisualDensity.standard,
      textTheme: const TextTheme(
        titleLarge: TextStyle(
          fontFamily: titulos,
          fontSize: 23,
          height: 1.15,
          fontWeight: FontWeight.w600,
          color: AppColors.tinta,
        ),
        titleMedium: TextStyle(
          fontFamily: titulos,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.tinta,
        ),
        bodyMedium: TextStyle(fontSize: 14, color: AppColors.tinta),
        bodySmall: TextStyle(fontSize: 13, color: AppColors.tintaSuave),
        labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      cardTheme: CardThemeData(
        color: AppColors.superficie,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radio + 2),
          side: const BorderSide(color: AppColors.borde),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        labelStyle: const TextStyle(color: AppColors.tintaSuave),
        hintStyle: const TextStyle(fontSize: 14, color: AppColors.tintaSuave),
        floatingLabelStyle: const TextStyle(color: AppColors.petroleo),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radio),
          borderSide: const BorderSide(color: AppColors.bordeCampo),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radio),
          borderSide: const BorderSide(color: AppColors.bordeCampo),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radio),
          borderSide: const BorderSide(color: AppColors.petroleo, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.petroleo,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: bordeRedondo,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.petroleo,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 42),
          shape: bordeRedondo,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.petroleo,
          side: const BorderSide(color: AppColors.bordeCampo),
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: bordeRedondo,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: bordeRedondo,
        side: const BorderSide(color: AppColors.bordeCampo),
        selectedColor: AppColors.celeste,
        backgroundColor: Colors.white,
        labelStyle: const TextStyle(
          fontFamily: 'Segoe UI',
          fontSize: 13,
          color: AppColors.tinta,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borde,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.tinta,
        actionTextColor: AppColors.celesteBorde,
        shape: bordeRedondo,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          color: AppColors.tinta,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          shape: WidgetStatePropertyAll(bordeRedondo),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.bordeCampo),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? AppColors.petroleo
                : Colors.white,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? Colors.white
                : AppColors.tinta,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.petroleo,
          shape: bordeRedondo,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder()},
      ),
    );
  }
}
