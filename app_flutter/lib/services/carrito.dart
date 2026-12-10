import 'package:flutter/foundation.dart';

import '../models/envio.dart';
import '../models/producto.dart';

/// Máximo de piezas de un mismo producto (igual que el servidor).
const int cantidadMaxima = 20;

/// Producto en el carrito con su cantidad.
class ItemCarrito {
  ItemCarrito(this.producto, this.cantidad);

  final Producto producto;
  int cantidad;

  double get importe => producto.precio * cantidad;
}

/// Carrito de compras. Vive solo en la app; el servidor recibe los SKU al pedir.
///
/// Patrón Observer: las pantallas escuchan los cambios (`ChangeNotifier`) para redibujar el
/// contador del carrito y los totales.
class Carrito extends ChangeNotifier {
  final Map<String, ItemCarrito> _items = {};

  List<ItemCarrito> get items => List.unmodifiable(_items.values);

  bool get vacio => _items.isEmpty;

  /// Total de piezas.
  int get piezas => _items.values.fold(0, (suma, item) => suma + item.cantidad);

  double get subtotal => _items.values.fold(0.0, (suma, item) => suma + item.importe);

  /// Peso total de los productos, en kg.
  double get pesoKg =>
      _items.values.fold(0.0, (suma, item) => suma + item.producto.pesoKg * item.cantidad);

  int cantidadDe(String sku) => _items[sku]?.cantidad ?? 0;

  /// Límite de piezas de un producto: lo que haya en existencia, máximo [cantidadMaxima].
  static int limite(Producto producto) =>
      producto.stock < cantidadMaxima ? producto.stock : cantidadMaxima;

  /// Agrega [cantidad] piezas sin pasar del límite. Devuelve cuántas quedaron en el carrito.
  int agregar(Producto producto, {int cantidad = 1}) {
    final actual = cantidadDe(producto.sku);
    final nueva = (actual + cantidad).clamp(0, limite(producto));
    if (nueva == 0) return 0;
    _items[producto.sku] = ItemCarrito(producto, nueva);
    notifyListeners();
    return nueva;
  }

  void cambiarCantidad(String sku, int cantidad) {
    final item = _items[sku];
    if (item == null) return;
    if (cantidad <= 0) {
      _items.remove(sku);
    } else {
      item.cantidad = cantidad.clamp(1, limite(item.producto));
    }
    notifyListeners();
  }

  void quitar(String sku) {
    if (_items.remove(sku) != null) notifyListeners();
  }

  void vaciar() {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
  }

  /// Lo que se manda al servidor: SKU y cantidad.
  List<ArticuloPedido> articulos() => [
    for (final item in _items.values)
      ArticuloPedido(sku: item.producto.sku, cantidad: item.cantidad),
  ];
}
