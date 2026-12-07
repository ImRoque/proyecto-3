import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:proyecto3/screens/catalogo_screen.dart';
import 'package:proyecto3/services/api_client.dart';
import 'package:proyecto3/services/carrito.dart';

import 'datos_tienda.dart';

void main() {
  late List<http.Request> peticiones;
  late Carrito carrito;

  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    peticiones = [];
    carrito = Carrito();
    await tester.pumpWidget(
      MaterialApp(
        home: CatalogoScreen(
          api: ApiClient(baseUrl: 'http://gw', cliente: gatewayFalso(peticiones)),
          carrito: carrito,
          alVerCarrito: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Map<String, String> ultimaBusqueda() =>
      peticiones.lastWhere((p) => p.url.path == '/api/catalogo/productos/').url.queryParameters;

  testWidgets('muestra productos con precio, marca y categorías', (tester) async {
    await abrir(tester);

    expect(find.text('Smartphone 128 GB'), findsOneWidget);
    expect(find.text('\$5,999.00'), findsOneWidget);
    expect(find.text('NEXO'), findsOneWidget);
    expect(find.text('2 resultados'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Libros'), findsOneWidget);
  });

  testWidgets('elegir una categoría filtra por categoria', (tester) async {
    await abrir(tester);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Libros'));
    await tester.pumpAndSettle();

    expect(ultimaBusqueda(), {'categoria': 'libros'});
  });

  testWidgets('la búsqueda manda q después de escribir', (tester) async {
    await abrir(tester);

    await tester.enterText(find.byType(TextField), 'bocina');
    await tester.pump(esperaBusqueda);
    await tester.pumpAndSettle();

    expect(ultimaBusqueda(), {'q': 'bocina'});
  });

  testWidgets('el panel de filtros aplica marca, precio y peso', (tester) async {
    await abrir(tester);

    await tester.tap(find.byKey(const Key('abrir_filtros')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Sonora'));
    await tester.enterText(find.byKey(const Key('precio_min')), '500');
    await tester.enterText(find.byKey(const Key('precio_max')), '1500');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Hasta 2 kg'));
    await tester.tap(find.byKey(const Key('aplicar_filtros')));
    await tester.pumpAndSettle();

    expect(ultimaBusqueda(), {
      'marca': 'Sonora',
      'precio_min': '500',
      'precio_max': '1500',
      'peso_max': '2',
    });
  });

  testWidgets('precio mínimo mayor que el máximo muestra error', (tester) async {
    await abrir(tester);

    await tester.tap(find.byKey(const Key('abrir_filtros')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('precio_min')), '900');
    await tester.enterText(find.byKey(const Key('precio_max')), '100');
    await tester.tap(find.byKey(const Key('aplicar_filtros')));
    await tester.pumpAndSettle();

    expect(find.text('El mínimo no puede ser mayor que el máximo'), findsOneWidget);
  });

  testWidgets('ordenar manda el orden elegido', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Más relevantes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Precio: menor a mayor').last);
    await tester.pumpAndSettle();

    expect(ultimaBusqueda(), {'orden': 'precio_asc'});
  });

  testWidgets('Agregar pone el producto en el carrito', (tester) async {
    await abrir(tester);

    await tester.tap(find.byKey(const Key('agregar_ELE-003')));
    await tester.pumpAndSettle();

    expect(carrito.cantidadDe('ELE-003'), 1);
    expect(find.text('Bocina Bluetooth agregado al carrito'), findsOneWidget);

    // El aviso se oculta solo.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Bocina Bluetooth agregado al carrito'), findsNothing);
  });
}
