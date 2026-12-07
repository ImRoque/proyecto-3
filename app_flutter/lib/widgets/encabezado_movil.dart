import 'package:flutter/material.dart';

import 'marca.dart';

/// Barra negra del diseño móvil, con el mismo alto y la misma marca en todas las pantallas.
///
/// La marca va centrada. En la tienda comparte la barra con el [buscador] y la [accion].
class EncabezadoMovil extends StatelessWidget implements PreferredSizeWidget {
  const EncabezadoMovil({super.key, this.buscador, this.accion});

  final Widget? buscador;

  /// Botón a la derecha del buscador.
  final Widget? accion;

  static const double _alto = 64;

  @override
  Size get preferredSize => const Size.fromHeight(_alto);

  @override
  Widget build(BuildContext context) {
    final buscador = this.buscador;
    return AppBar(
      toolbarHeight: _alto,
      centerTitle: buscador == null,
      titleSpacing: buscador == null ? null : 16,
      title: buscador == null
          ? const Marca()
          : Row(
              children: [
                const Marca(),
                const SizedBox(width: 12),
                Expanded(child: buscador),
              ],
            ),
      actions: accion == null ? null : [accion!, const SizedBox(width: 8)],
    );
  }
}
