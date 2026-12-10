import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:proyecto3/screens/inicio_screen.dart';
import 'package:proyecto3/services/api_client.dart';

import 'datos_pedidos.dart';
import 'datos_tienda.dart';

void main() {
  testWidgets(
    'comprar: producto -> ubicación -> recomendación con ranking -> folio',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final peticiones = <http.Request>[];
      final pedido = {
        ...pedidoJson(),
        'medio': 'motocicleta',
        'costo': 59.35,
        'productos': [
          {'sku': 'ELE-002', 'nombre': 'Smartphone 128 GB', 'cantidad': 1,
           'precio_unitario': 5999.0, 'importe': 5999.0},
        ],
        'subtotal_productos': 5999.0,
        'total': 6058.35,
        'recomendacion': null,
      };
      await tester.pumpWidget(
        MaterialApp(
          home: InicioScreen(
            api: ApiClient(baseUrl: 'http://gw', cliente: gatewayFalso(peticiones, pedido: pedido)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Agrega un producto desde la tienda.
      await tester.tap(find.byKey(const Key('agregar_ELE-002')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('nav_Carrito')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cantidad_ELE-002')), findsOneWidget);

      // 2. Solo elige su ubicación: no escribe peso, medidas ni distancia.
      expect(find.textContaining('Peso'), findsWidgets);
      expect(find.widgetWithText(TextField, 'Peso'), findsNothing);
      await tester.tap(find.byKey(const Key('ubicacion')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Roma Norte').last);
      await tester.pumpAndSettle();
      // Sin calle y número todavía no se puede continuar.
      final boton = find.byKey(const Key('calcular_envio'));
      expect(tester.widget<ButtonStyleButton>(boton).enabled, isFalse);
      await tester.enterText(find.byKey(const Key('direccion')), 'Av. Siempre Viva 12');
      await tester.pump();
      await tester.tap(boton);
      await tester.pumpAndSettle();

      final paquete = peticiones.firstWhere((p) => p.url.path == '/api/catalogo/paquete/');
      expect(jsonDecode(paquete.body), {
        'productos': [{'sku': 'ELE-002', 'cantidad': 1}],
        'ubicacion': 'roma',
      });
      final recomendar = peticiones.firstWhere((p) => p.url.path == '/api/recomendar/');
      expect(jsonDecode(recomendar.body), {
        'peso_kg': 3.5,
        'distancia_km': 4.3,
        'urgente': false,
        'dimensiones_cm': {'largo': 30.0, 'ancho': 20.0, 'alto': 15.0},
      });

      // 3. Recomendación: medio definitivo y porcentajes. Las reglas ya vienen dentro de los
      // porcentajes del recomendador, así que no hay aviso de «corregido por reglas».
      expect(find.text('Recomendación de envío'), findsOneWidget);
      expect(find.byKey(const Key('medio_recomendado')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('medio_recomendado'))).data,
        'Motocicleta',
      );
      expect(find.byKey(const Key('aviso_corregido')), findsNothing);
      expect(find.text('Recomendado'), findsOneWidget);
      expect(find.text('Elegido'), findsNothing);
      // El ranking solo muestra porcentajes, sin reglas ni opciones para elegir.
      expect(find.textContaining('Descartado'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('ranking_dron')),
          matching: find.textContaining('Peso máximo'),
        ),
        findsNothing,
      );
      expect(find.byType(Radio<String>), findsNothing);
      expect(find.byType(SegmentedButton<String>), findsNothing);
      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('Sin corrección'), findsNothing);

      // 4. Confirma el pedido con productos y ubicación.
      await tester.ensureVisible(find.byKey(const Key('confirmar_pedido')));
      await tester.tap(find.byKey(const Key('confirmar_pedido')));
      await tester.pumpAndSettle();

      final registro = peticiones.firstWhere((p) => p.url.path == '/api/pedidos/');
      final cuerpo = jsonDecode(registro.body) as Map<String, dynamic>;
      expect(cuerpo['productos'], [{'sku': 'ELE-002', 'cantidad': 1}]);
      expect(cuerpo['ubicacion'], 'roma');
      expect(cuerpo['direccion'], 'Av. Siempre Viva 12');
      expect(cuerpo['medio'], 'motocicleta');
      expect(cuerpo['tipo_servicio'], 'estandar');
      expect(cuerpo['seguro'], isFalse);
      expect(cuerpo['urgente'], isFalse);
      expect(cuerpo.containsKey('peso_kg'), isFalse);
      expect(cuerpo['recomendacion'], {
        'medio_modelo': 'dron',
        'medio_final': 'motocicleta',
        'confianza': 0.62,
        'corregido_por_reglas': true,
      });
      expect(registro.headers['Idempotency-Key'], isNotNull);

      expect(find.text('PQ-20261117-C3JU'), findsOneWidget);
      expect(find.text('\$6,058.35 MXN'), findsOneWidget);
    },
  );
}
