import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:proyecto3/screens/inicio_screen.dart';
import 'package:proyecto3/services/api_client.dart';

import 'datos_tienda.dart';

void main() {
  testWidgets('la navegacion inferior cambia entre las cuatro secciones', (tester) async {
    final peticiones = <http.Request>[];
    await tester.pumpWidget(
      MaterialApp(
        home: InicioScreen(
          api: ApiClient(baseUrl: 'http://gw', cliente: gatewayFalso(peticiones)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Arranca en la tienda, con productos (no medios de envío).
    expect(find.text('Buscar productos, marcas y más'), findsOneWidget);
    expect(find.text('Smartphone 128 GB'), findsOneWidget);
    expect(peticiones.any((p) => p.url.path == '/api/catalogo/medios/'), isFalse);

    await tester.tap(find.byKey(const Key('nav_Carrito')));
    await tester.pumpAndSettle();
    expect(find.text('Tu carrito está vacío'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_Rastrear')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Escribe tu folio'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_Asistente')));
    await tester.pumpAndSettle();
    expect(find.text('¿En qué te ayudo?'), findsOneWidget);

    expect(find.text('Estado'), findsNothing);
    // Solo la sección abierta muestra su nombre.
    expect(find.text('Asistente'), findsWidgets);
    expect(find.text('Rastrear'), findsNothing);

    await tester.tap(find.byKey(const Key('nav_Tienda')));
    await tester.pumpAndSettle();
    expect(find.text('Buscar productos, marcas y más'), findsOneWidget);
  });
}
