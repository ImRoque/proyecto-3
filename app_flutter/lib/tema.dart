/// Tema visual de la app: paleta minimalista en grafito y arena.
library;

import 'package:flutter/material.dart';

/// Colores de la paleta. Pocos tonos, contraste alto y un acento cálido discreto.
abstract final class Paleta {
  /// Grafito: encabezado, botones principales y texto fuerte.
  static const Color grafito = Color(0xFF1C1C1E);

  /// Grafito un poco más claro, para fondos secundarios del encabezado.
  static const Color grafitoSuave = Color(0xFF2C2C2E);

  /// Fondo general, un blanco roto cálido.
  static const Color fondo = Color(0xFFF5F3EF);

  /// Tarjetas y superficies.
  static const Color superficie = Color(0xFFFFFFFF);

  /// Acento cálido (arena) para detalles y selección.
  static const Color arena = Color(0xFFB89B72);

  /// Arena muy clara, para chips seleccionados y fondos de imagen.
  static const Color arenaClara = Color(0xFFEFE8DC);

  /// Bordes y divisores.
  static const Color borde = Color(0xFFE4E0D8);

  /// Texto secundario.
  static const Color textoSuave = Color(0xFF6E6A64);

  /// Verde salvia para disponibilidad y estados correctos.
  static const Color salvia = Color(0xFF4F7A65);

  /// Rojo apagado para errores.
  static const Color error = Color(0xFFA23B3B);
}

ThemeData crearTema() {
  const esquema = ColorScheme(
    brightness: Brightness.light,
    primary: Paleta.grafito,
    onPrimary: Colors.white,
    primaryContainer: Paleta.arenaClara,
    onPrimaryContainer: Paleta.grafito,
    secondary: Paleta.arena,
    onSecondary: Colors.white,
    secondaryContainer: Paleta.arenaClara,
    onSecondaryContainer: Paleta.grafito,
    tertiary: Paleta.salvia,
    onTertiary: Colors.white,
    error: Paleta.error,
    onError: Colors.white,
    errorContainer: Color(0xFFF6E3E1),
    onErrorContainer: Color(0xFF5E1D1D),
    surface: Paleta.superficie,
    onSurface: Paleta.grafito,
    onSurfaceVariant: Paleta.textoSuave,
    surfaceContainerLowest: Paleta.superficie,
    surfaceContainerLow: Color(0xFFFAF9F6),
    surfaceContainer: Paleta.fondo,
    surfaceContainerHigh: Color(0xFFEFECE6),
    surfaceContainerHighest: Color(0xFFE9E5DE),
    outline: Color(0xFF9A958D),
    outlineVariant: Paleta.borde,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: esquema);
  final texto = base.textTheme.apply(bodyColor: Paleta.grafito, displayColor: Paleta.grafito);
  final redondeo = BorderRadius.circular(10);

  return base.copyWith(
    scaffoldBackgroundColor: Paleta.fondo,
    textTheme: texto.copyWith(
      titleLarge: texto.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.2),
      titleMedium: texto.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Paleta.grafito,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: Paleta.superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: redondeo,
        side: const BorderSide(color: Paleta.borde),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Paleta.grafito,
        side: const BorderSide(color: Paleta.borde),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Paleta.grafito),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Paleta.superficie,
      selectedColor: Paleta.grafito,
      checkmarkColor: Colors.white,
      side: const BorderSide(color: Paleta.borde),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: const TextStyle(color: Paleta.grafito, fontWeight: FontWeight.w500),
      secondaryLabelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
      iconTheme: const IconThemeData(color: Paleta.textoSuave, size: 18),
      showCheckmark: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Paleta.superficie,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Paleta.borde),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Paleta.borde),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Paleta.grafito, width: 1.4),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Paleta.superficie,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Paleta.arenaClara,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (estados) => TextStyle(
          fontSize: 12,
          fontWeight: estados.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
          color: estados.contains(WidgetState.selected) ? Paleta.grafito : Paleta.textoSuave,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (estados) => IconThemeData(
          color: estados.contains(WidgetState.selected) ? Paleta.grafito : Paleta.textoSuave,
        ),
      ),
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: Paleta.arena, textColor: Colors.white),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Paleta.grafito,
      actionTextColor: Paleta.arena,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    dividerTheme: const DividerThemeData(color: Paleta.borde, space: 1),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Paleta.arena,
      linearTrackColor: Colors.transparent,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Paleta.superficie,
      surfaceTintColor: Colors.transparent,
    ),
  );
}
