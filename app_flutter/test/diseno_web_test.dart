import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto3/screens/inicio_screen.dart';
import 'package:proyecto3/services/api_client.dart';
import 'package:proyecto3/widgets/barra_flotante.dart';
import 'package:proyecto3/widgets/barra_web.dart';
import 'package:proyecto3/widgets/encabezado_movil.dart';

import 'datos_tienda.dart';

Future<void> _abrir(WidgetTester tester, Size tamano) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: InicioScreen(
        api: ApiClient(baseUrl: 'http://gw', cliente: gatewayFalso([])),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('en web usa la barra superior y el producto se abre flotando', (tester) async {
    await _abrir(tester, const Size(1280, 800));
    expect(find.byType(BarraWeb), findsOneWidget);
    expect(find.byType(BarraFlotante), findsNothing);

    await tester.tap(find.text('Smartphone 128 GB'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('producto_flotante')), findsOneWidget);
    expect(find.byType(BarraWeb), findsOneWidget);

    await tester.tap(find.byKey(const Key('agregar_carrito')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver carrito'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('producto_flotante')), findsNothing);
    expect(find.byKey(const Key('calcular_envio')), findsOneWidget);

    for (final seccion in ['Rastrear', 'Asistente', 'Tienda']) {
      await tester.tap(find.text(seccion).first);
      await tester.pumpAndSettle();
    }
    expect(find.text('Categorías'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('en el teléfono mantiene la barra flotante aunque la pantalla sea ancha', (
    tester,
  ) async {
    await _abrir(tester, const Size(1000, 600));
    expect(find.byType(BarraFlotante), findsOneWidget);
    expect(find.byType(BarraWeb), findsNothing);

    // El encabezado mide lo mismo en todas las secciones.
    for (final seccion in ['Tienda', 'Carrito', 'Rastrear', 'Asistente']) {
      await tester.tap(find.byKey(Key('nav_$seccion')));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(EncabezadoMovil)).height, 64, reason: seccion);
    }
  });
}
