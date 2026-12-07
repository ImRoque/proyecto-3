import 'package:flutter/material.dart';

import '../tema.dart';

/// Nombre de la tienda para los encabezados oscuros. La "V" es la misma del logo.
class Marca extends StatelessWidget {
  const Marca({super.key, this.tamano = 26});

  final double tamano;

  @override
  Widget build(BuildContext context) {
    // Alto de una mayúscula de la fuente, para que la V quede a la par de las letras.
    final alto = tamano * 0.72;
    return Semantics(
      label: 'Velox',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.aboveBaseline,
              baseline: TextBaseline.alphabetic,
              child: CustomPaint(size: Size(alto * 1.52, alto), painter: const _PintorV()),
            ),
            const TextSpan(text: 'elox'),
            const TextSpan(
              text: '.',
              style: TextStyle(color: Paleta.arena),
            ),
          ],
        ),
        style: TextStyle(
          color: Colors.white,
          fontSize: tamano,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}

/// La "V" del logo con sus líneas de velocidad, dibujada a la altura de una mayúscula.
class _PintorV extends CustomPainter {
  const _PintorV();

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    Paint trazo(Color color, double grosor) => Paint()
      ..color = color
      ..strokeWidth = grosor * h
      ..strokeCap = StrokeCap.round;
    Offset punto(double x, double y) => Offset(x * h, y * h);

    canvas.drawLine(punto(0.05, 0.28), punto(0.32, 0.28), trazo(Paleta.arena, 0.1));
    canvas.drawLine(punto(0.17, 0.57), punto(0.41, 0.57), trazo(Paleta.arena, 0.1));
    canvas.drawLine(punto(0.55, 0.11), punto(0.93, 0.89), trazo(Colors.white, 0.22));
    canvas.drawLine(punto(0.93, 0.89), punto(1.38, 0.07), trazo(Paleta.arena, 0.22));
  }

  @override
  bool shouldRepaint(_PintorV anterior) => false;
}
