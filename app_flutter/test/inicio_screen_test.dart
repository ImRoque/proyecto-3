import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:proyecto3/screens/inicio_screen.dart';
import 'package:proyecto3/services/api_client.dart';

import 'datos_tienda.dart';

void main() {
  testWidgets('la navegacion inferior cambia entre las cinco secciones', (tester) async {
    final peticiones = <http.Request>[];
    await tester.pumpWidget(
      MaterialApp(
        home: InicioScreen(
          api: ApiClient(baseUrl: 'http://gw', cliente: gatewayFalso(peticiones)),
          apiUrl: 'http://gw',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Arranca en la tienda, con productos (no medios de envío).
    expect(find.text('Buscar productos, marcas y más'), findsOneWidget);
    expect(find.text('Smartphone 128 GB'), findsOneWidget);
    expect(peticiones.any((p) => p.url.path == '/api/catalogo/medios/'), isFalse);

    await tester.tap(find.text('Carrito').last);
    await tester.pumpAndSettle();
    expect(find.text('Tu carrito está vacío'), findsOneWidget);

    await tester.tap(find.text('Rastrear'));
    await tester.pumpAndSettle();
    expect(find.text('Rastrear envío'), findsOneWidget);

    await tester.tap(find.text('Asistente').last);
    await tester.pumpAndSettle();
    expect(find.text('¿En qué te ayudo?'), findsOneWidget);

    await tester.tap(find.text('Estado'));
    await tester.pumpAndSettle();
    expect(find.text('Estado de los servicios'), findsOneWidget);
    expect(find.text('Conectado'), findsNWidgets(4));

    await tester.tap(find.text('Tienda').last);
    await tester.pumpAndSettle();
    expect(find.text('Buscar productos, marcas y más'), findsOneWidget);
  });
}
