/// Formatos e iconos que comparten varias pantallas.
library;

import 'package:flutter/material.dart';

/// Tiempo que se ve un aviso emergente antes de ocultarse solo.
const Duration duracionAviso = Duration(seconds: 3);

/// Muestra `20` en vez de `20.0`, pero conserva decimales reales (`4.5`).
String formatearNumero(double valor) {
  return valor == valor.roundToDouble() ? valor.toStringAsFixed(0) : valor.toString();
}

/// `$1,299.00` con separador de miles.
String formatearPrecio(double valor) {
  final partes = valor.toStringAsFixed(2).split('.');
  final entero = partes[0];
  final conComas = StringBuffer();
  for (var i = 0; i < entero.length; i++) {
    if (i > 0 && (entero.length - i) % 3 == 0) conComas.write(',');
    conComas.write(entero[i]);
  }
  return '\$$conComas.${partes[1]}';
}

/// `62.0 %` a partir de una probabilidad entre 0 y 1.
String formatearPorcentaje(double probabilidad) => '${(probabilidad * 100).toStringAsFixed(1)} %';

/// Icono para cada medio de entrega; uno genérico si llega una clave nueva.
IconData iconoMedio(String clave) {
  return switch (clave) {
    'camioneta' => Icons.local_shipping,
    'motocicleta' => Icons.two_wheeler,
    'bicicleta' => Icons.pedal_bike,
    'dron' => Icons.flight,
    _ => Icons.inventory_2,
  };
}

/// Nombre con mayúscula inicial de un medio (`dron` → `Dron`).
String nombreMedio(String clave) =>
    clave.isEmpty ? clave : '${clave[0].toUpperCase()}${clave.substring(1)}';

/// Icono de cada categoría de productos.
IconData iconoCategoria(String clave) {
  return switch (clave) {
    'electronica' => Icons.headphones,
    'computo' => Icons.laptop_mac,
    'hogar' => Icons.chair,
    'electrodomesticos' => Icons.kitchen,
    'deportes' => Icons.sports_soccer,
    'moda' => Icons.checkroom,
    'libros' => Icons.menu_book,
    'juguetes' => Icons.toys,
    'herramientas' => Icons.handyman,
    'mascotas' => Icons.pets,
    _ => Icons.shopping_bag,
  };
}

/// Tono de la imagen de cada categoría: variaciones apagadas de la misma paleta.
Color colorCategoria(String clave) {
  return switch (clave) {
    'electronica' || 'computo' || 'electrodomesticos' => const Color(0xFF4A5560),
    'hogar' || 'libros' || 'mascotas' => const Color(0xFF8A6F4E),
    'deportes' || 'herramientas' => const Color(0xFF4F7A65),
    'moda' || 'juguetes' => const Color(0xFF8C5A5A),
    _ => const Color(0xFF6E6A64),
  };
}
