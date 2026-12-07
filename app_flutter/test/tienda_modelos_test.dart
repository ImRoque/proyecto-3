import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto3/models/envio.dart';
import 'package:proyecto3/models/producto.dart';
import 'package:proyecto3/services/carrito.dart';
import 'package:proyecto3/utils/formato.dart';

import 'datos_tienda.dart';

void main() {
  test('Producto lee el contrato con peso y medidas', () {
    final producto = Producto.fromJson(productoJson());

    expect(producto.sku, 'ELE-002');
    expect(producto.categoriaClave, 'electronica');
    expect(producto.pesoKg, 0.45);
    expect(producto.dimensiones.largo, 17);
    expect(producto.disponible, isTrue);
  });

  test('Producto con formato incorrecto lanza FormatException', () {
    expect(() => Producto.fromJson({'sku': 'X'}), throwsFormatException);
  });

  test('FiltrosProductos solo manda los parámetros con valor', () {
    expect(const FiltrosProductos().aParametros(), isEmpty);
    expect(
      const FiltrosProductos(
        q: ' tele ',
        categoria: 'electronica',
        precioMax: 1000,
        pesoMax: 2.5,
        soloDisponibles: true,
        orden: OrdenProductos.calificacion,
      ).aParametros(),
      {
        'q': 'tele',
        'categoria': 'electronica',
        'precio_max': '1000',
        'peso_max': '2.5',
        'solo_disponibles': 'true',
        'orden': 'calificacion',
      },
    );
  });

  test('Recomendacion lee el ranking, los descartes y los pasos', () {
    final r = Recomendacion.fromJson(recomendacionJson());

    expect(r.medioFinal, 'motocicleta');
    expect(r.corregidoPorReglas, isTrue);
    expect(r.ranking.first.descartadoPor?.codigo, 'R1');
    expect(r.ranking[1].elegido, isTrue);
    expect(r.aptos, ['motocicleta', 'bicicleta', 'camioneta']);
    expect(r.pasos.last.tipo, 'decision');
    expect(r.resumen()['corregido_por_reglas'], isTrue);
  });

  test('Paquete lee peso, caja y destino', () {
    final paquete = Paquete.fromJson(paqueteJson());

    expect(paquete.pesoKg, 3.5);
    expect(paquete.destino.clave, 'roma');
    expect(paquete.origen, contains('Almacén central'));
  });

  test('Carrito suma piezas, importe y peso, y respeta existencias', () {
    final carrito = Carrito();
    final telefono = Producto.fromJson(productoJson(stock: 3));
    var avisos = 0;
    carrito.addListener(() => avisos++);

    carrito.agregar(telefono, cantidad: 2);
    expect(carrito.agregar(telefono, cantidad: 5), 3);
    expect(carrito.piezas, 3);
    expect(carrito.subtotal, 5999 * 3);
    expect(carrito.pesoKg, closeTo(1.35, 1e-9));
    expect(carrito.articulos().single.toJson(), {'sku': 'ELE-002', 'cantidad': 3});

    carrito.cambiarCantidad('ELE-002', 0);
    expect(carrito.vacio, isTrue);
    expect(avisos, 3);
  });

  test('formatearPrecio agrega separador de miles', () {
    expect(formatearPrecio(5999), '\$5,999.00');
    expect(formatearPrecio(1234567.5), '\$1,234,567.50');
    expect(formatearPrecio(99), '\$99.00');
  });
}
