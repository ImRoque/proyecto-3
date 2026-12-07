import 'package:flutter/material.dart';

import '../tema.dart';

/// Silueta del resultado de un rastreo, para que la sección no se vea vacía antes de buscar.
class EsqueletoPedido extends StatelessWidget {
  const EsqueletoPedido({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Folio
          const Center(child: _Barra(ancho: 190, alto: 20)),
          const SizedBox(height: 20),
          // Línea de estados
          const Row(
            children: [
              _Paso(),
              Expanded(child: _Union()),
              _Paso(),
              Expanded(child: _Union()),
              _Paso(),
            ],
          ),
          const SizedBox(height: 16),
          // Datos del pedido
          Card(
            child: Column(
              children: [
                for (final ancho in const [60.0, 100.0, 140.0])
                  ListTile(
                    leading: const _Barra(ancho: 24, alto: 24),
                    title: Align(
                      alignment: Alignment.centerLeft,
                      child: _Barra(ancho: ancho, alto: 12),
                    ),
                    trailing: const _Barra(ancho: 72, alto: 12),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Barra extends StatelessWidget {
  const _Barra({required this.ancho, required this.alto});

  final double ancho;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: ancho,
      height: alto,
      decoration: BoxDecoration(color: Paleta.borde, borderRadius: BorderRadius.circular(6)),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        CircleAvatar(radius: 13, backgroundColor: Paleta.borde),
        SizedBox(height: 8),
        _Barra(ancho: 60, alto: 10),
      ],
    );
  }
}

class _Union extends StatelessWidget {
  const _Union();

  @override
  Widget build(BuildContext context) {
    return Container(height: 3, margin: const EdgeInsets.only(bottom: 18), color: Paleta.borde);
  }
}
