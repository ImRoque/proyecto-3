import 'package:flutter/material.dart';

import '../tema.dart';

/// Logo de Velox: una "V" con líneas de velocidad. La misma figura está en `web/index.html`
/// y en los íconos de `web/` (coordenadas sobre un lienzo de 100 × 100).
class LogoVelox extends StatelessWidget {
  const LogoVelox({super.key, this.tamano = 48, this.conFondo = true});

  final double tamano;

  /// Sin fondo se usa sobre los encabezados oscuros.
  final bool conFondo;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(tamano), painter: _PintorLogo(conFondo));
  }
}

class _PintorLogo extends CustomPainter {
  const _PintorLogo(this.conFondo);

  final bool conFondo;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    if (conFondo) {
      canvas.drawRRect(
        RRect.fromLTRBR(0, 0, 100, 100, const Radius.circular(24)),
        Paint()..color = Paleta.grafito,
      );
    }
    Paint trazo(Color color, double grosor) => Paint()
      ..color = color
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(13, 37), const Offset(24, 37), trazo(Paleta.arena, 5));
    canvas.drawLine(const Offset(19, 50), const Offset(28, 50), trazo(Paleta.arena, 5));
    canvas.drawLine(const Offset(38, 31), const Offset(54, 71), trazo(Colors.white, 12));
    canvas.drawLine(const Offset(54, 71), const Offset(78, 27), trazo(Paleta.arena, 12));
  }

  @override
  bool shouldRepaint(_PintorLogo anterior) => anterior.conFondo != conFondo;
}

/// Indicador de carga de la tienda: el logo late y se desvanece.
class CargandoVelox extends StatefulWidget {
  const CargandoVelox({super.key, this.tamano = 64});

  final double tamano;

  @override
  State<CargandoVelox> createState() => _CargandoVeloxState();
}

class _CargandoVeloxState extends State<CargandoVelox> with SingleTickerProviderStateMixin {
  late final AnimationController _latido = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _latido.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curva = CurvedAnimation(parent: _latido, curve: Curves.easeInOut);
    return Semantics(
      label: 'Cargando',
      child: Center(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.3, end: 1).animate(curva),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1).animate(curva),
            child: LogoVelox(tamano: widget.tamano),
          ),
        ),
      ),
    );
  }
}
