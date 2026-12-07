import 'package:flutter/material.dart';

import '../tema.dart';

/// Una sección de [BarraFlotante].
class DestinoBarra {
  const DestinoBarra({
    required this.icono,
    required this.iconoSeleccionado,
    required this.etiqueta,
    this.contador = 0,
  });

  final IconData icono;
  final IconData iconoSeleccionado;
  final String etiqueta;

  /// Número en la insignia; con 0 no se muestra.
  final int contador;
}

const Duration _duracion = Duration(milliseconds: 320);

/// Cuántas veces más ancha es la sección abierta que las demás.
const double _anchoActivo = 2.4;

/// Navegación inferior flotante al estilo de iOS: cápsula sólida, separada de los bordes.
/// Solo la sección abierta muestra su nombre.
class BarraFlotante extends StatelessWidget {
  const BarraFlotante({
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
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Paleta.superficie,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: Paleta.borde),
                boxShadow: const [
                  BoxShadow(color: Color(0x29000000), blurRadius: 24, offset: Offset(0, 8)),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Row(
                    children: [
                      for (var i = 0; i < destinos.length; i++)
                        // Se anima el reparto del ancho: la sección abierta se ensancha
                        // mientras las demás se encogen, sin salirse de la píldora.
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: i == seleccionado ? _anchoActivo : 1),
                          duration: _duracion,
                          curve: Curves.easeOutCubic,
                          builder: (context, ancho, boton) =>
                              Expanded(flex: (ancho * 1000).round(), child: boton!),
                          child: _Boton(
                            key: Key('nav_${destinos[i].etiqueta}'),
                            destino: destinos[i],
                            activo: i == seleccionado,
                            alTocar: () => alSeleccionar(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Boton extends StatelessWidget {
  const _Boton({super.key, required this.destino, required this.activo, required this.alTocar});

  final DestinoBarra destino;
  final bool activo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final color = activo ? Colors.white : Paleta.textoSuave;
    return Semantics(
      button: true,
      selected: activo,
      // Sin nombre a la vista, los lectores de pantalla igual lo anuncian.
      label: activo ? null : destino.etiqueta,
      child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(27),
        child: AnimatedContainer(
          duration: _duracion,
          curve: Curves.easeOutCubic,
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: activo ? Paleta.grafito : Paleta.grafito.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(27),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: destino.contador > 0,
                label: Text('${destino.contador}'),
                child: Icon(
                  activo ? destino.iconoSeleccionado : destino.icono,
                  size: 24,
                  color: color,
                ),
              ),
              Flexible(
                child: AnimatedSwitcher(
                  duration: _duracion,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (hijo, animacion) => FadeTransition(
                    opacity: animacion,
                    child: SizeTransition(
                      sizeFactor: animacion,
                      axis: Axis.horizontal,
                      // Sin esto ocupa todo el alto y el nombre queda arriba del icono.
                      fixedCrossAxisSizeFactor: 1,
                      child: hijo,
                    ),
                  ),
                  child: activo
                      ? Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            destino.etiqueta,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
