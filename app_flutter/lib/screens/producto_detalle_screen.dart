import 'package:flutter/material.dart';

import '../models/producto.dart';
import '../services/api_client.dart';
import '../services/carrito.dart';
import '../utils/formato.dart';
import 'catalogo_screen.dart' show Calificacion, ImagenProducto;
import '../tema.dart';

/// Detalle de un producto: descripción, peso y medidas para el envío, y cantidad a comprar.
class ProductoDetalleScreen extends StatefulWidget {
  const ProductoDetalleScreen({
    super.key,
    required this.api,
    required this.producto,
    required this.carrito,
    this.alVerCarrito,
  });

  final ApiClient api;
  final Producto producto;
  final Carrito carrito;
  final VoidCallback? alVerCarrito;

  @override
  State<ProductoDetalleScreen> createState() => _ProductoDetalleScreenState();
}

class _ProductoDetalleScreenState extends State<ProductoDetalleScreen> {
  late Producto _producto = widget.producto;
  int _cantidad = 1;

  @override
  void initState() {
    super.initState();
    _actualizar();
  }

  /// Vuelve a pedir el producto para mostrar existencias y precio al día.
  Future<void> _actualizar() async {
    try {
      final producto = await widget.api.obtenerProducto(widget.producto.sku);
      if (!mounted) return;
      setState(() {
        _producto = producto;
        _cantidad = _cantidad.clamp(1, Carrito.limite(producto).clamp(1, cantidadMaxima));
      });
    } on ApiException {
      // Se queda con los datos del listado.
    }
  }

  void _agregar({required bool comprarAhora}) {
    widget.carrito.agregar(_producto, cantidad: _cantidad);
    if (comprarAhora) {
      Navigator.of(context).pop();
      widget.alVerCarrito?.call();
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duracionAviso,
          persist: false,
          content: Text('$_cantidad × ${_producto.nombre} en el carrito'),
          action: widget.alVerCarrito == null
              ? null
              : SnackBarAction(
                  label: 'Ver carrito',
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.alVerCarrito!();
                  },
                ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final producto = _producto;
    final limite = Carrito.limite(producto);
    final d = producto.dimensiones;
    return Scaffold(
      appBar: AppBar(title: Text(producto.categoriaNombre)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            children: [
              SizedBox(
                height: 220,
                child: ImagenProducto(categoria: producto.categoriaClave, tamano: 110),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      producto.marca,
                      style: tema.textTheme.labelLarge?.copyWith(color: Paleta.textoSuave, letterSpacing: 0.6),
                    ),
                    const SizedBox(height: 4),
                    Text(producto.nombre, style: tema.textTheme.headlineSmall),
                    const SizedBox(height: 6),
                    Calificacion(
                      valor: producto.calificacion,
                      resenas: producto.numResenas,
                      tamano: 18,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      formatearPrecio(producto.precio),
                      style: tema.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      producto.disponible
                          ? 'Disponible · ${producto.stock} en existencia'
                          : 'Agotado',
                      style: TextStyle(
                        color: producto.disponible ? Paleta.salvia : tema.colorScheme.error,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(producto.descripcion, style: tema.textTheme.bodyLarge),
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: [
                          const ListTile(
                            leading: Icon(Icons.local_shipping_outlined),
                            title: Text('Datos para el envío'),
                            subtitle: Text(
                              'Con estos datos calculamos el mejor medio de entrega; '
                              'tú solo indicas a dónde lo enviamos.',
                            ),
                          ),
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.scale),
                            title: const Text('Peso empacado'),
                            trailing: Text('${formatearNumero(producto.pesoKg)} kg'),
                          ),
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.straighten),
                            title: const Text('Medidas de la caja'),
                            trailing: Text(
                              '${formatearNumero(d.largo)} × ${formatearNumero(d.ancho)} × '
                              '${formatearNumero(d.alto)} cm',
                            ),
                          ),
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.qr_code_2),
                            title: const Text('SKU'),
                            trailing: Text(producto.sku),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (producto.disponible) ...[
                      Row(
                        children: [
                          Text('Cantidad', style: tema.textTheme.titleMedium),
                          const Spacer(),
                          IconButton.outlined(
                            tooltip: 'Menos',
                            onPressed: _cantidad > 1 ? () => setState(() => _cantidad--) : null,
                            icon: const Icon(Icons.remove),
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              '$_cantidad',
                              key: const Key('cantidad_detalle'),
                              textAlign: TextAlign.center,
                              style: tema.textTheme.titleMedium,
                            ),
                          ),
                          IconButton.outlined(
                            tooltip: 'Más',
                            onPressed: _cantidad < limite
                                ? () => setState(() => _cantidad++)
                                : null,
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        key: const Key('comprar_ahora'),
                        onPressed: () => _agregar(comprarAhora: true),
                        icon: const Icon(Icons.flash_on),
                        label: const Text('Comprar ahora'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key('agregar_carrito'),
                        onPressed: () => _agregar(comprarAhora: false),
                        icon: const Icon(Icons.add_shopping_cart),
                        label: const Text('Agregar al carrito'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
