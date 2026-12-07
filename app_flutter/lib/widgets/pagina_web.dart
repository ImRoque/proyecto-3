import 'package:flutter/material.dart';

/// Página del diseño web: título y contenido centrados con un ancho máximo.
class PaginaWeb extends StatelessWidget {
  const PaginaWeb({super.key, required this.titulo, required this.child, this.anchoMaximo = 760});

  final String titulo;
  final Widget child;
  final double anchoMaximo;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: anchoMaximo),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Text(titulo, style: Theme.of(context).textTheme.headlineSmall),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
