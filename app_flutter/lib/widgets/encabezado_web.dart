import 'package:flutter/material.dart';

import '../tema.dart';
import 'marca.dart';

/// Encabezado web de las pantallas que se abren encima de la tienda.
class EncabezadoWeb extends StatelessWidget implements PreferredSizeWidget {
  const EncabezadoWeb({super.key, required this.volver});

  /// Texto del botón para cerrar la pantalla.
  final String volver;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Paleta.grafito,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                InkWell(
                  onTap: () => Navigator.of(context).popUntil((ruta) => ruta.isFirst),
                  child: const Marca(tamano: 26),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  icon: const Icon(Icons.arrow_back, size: 20),
                  label: Text(volver),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
