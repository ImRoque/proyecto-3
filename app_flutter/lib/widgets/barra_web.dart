import 'package:flutter/material.dart';

import '../tema.dart';
import 'barra_flotante.dart' show DestinoBarra;
import 'marca.dart';

/// Encabezado del diseño web: marca a la izquierda y secciones a la derecha.
class BarraWeb extends StatelessWidget {
  const BarraWeb({
    super.key,
    required this.destinos,
    required this.seleccionado,
    required this.alSeleccionar,
  });

  final List<DestinoBarra> destinos;
  final int seleccionado;
  final ValueChanged<int> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Paleta.grafito,
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: SizedBox(
              height: 64,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    InkWell(onTap: () => alSeleccionar(0), child: const Marca(tamano: 26)),
                    const Spacer(),
                    for (var i = 0; i < destinos.length; i++) _enlace(i),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _enlace(int i) {
    final destino = destinos[i];
    final activo = i == seleccionado;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Semantics(
        selected: activo,
        child: TextButton.icon(
          onPressed: () => alSeleccionar(i),
          style: TextButton.styleFrom(
            foregroundColor: activo ? Colors.white : Colors.white70,
            backgroundColor: activo ? Paleta.grafitoSuave : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: const StadiumBorder(),
          ),
          icon: Badge(
            isLabelVisible: destino.contador > 0,
            label: Text('${destino.contador}'),
            child: Icon(activo ? destino.iconoSeleccionado : destino.icono, size: 20),
          ),
          label: Text(destino.etiqueta),
        ),
      ),
    );
  }
}
