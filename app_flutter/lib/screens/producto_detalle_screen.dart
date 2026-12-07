import 'package:flutter/material.dart';

import '../models/producto.dart';
import '../services/api_client.dart';
import '../services/carrito.dart';
import '../utils/formato.dart';
import 'catalogo_screen.dart' show Calificacion, ImagenProducto;
import '../tema.dart';
import '../widgets/encabezado_movil.dart';

/// Abre el detalle del producto en una ventana flotante sobre la tienda (diseño web).
Future<void> mostrarProductoFlotante(
  BuildContext context, {
  required ApiClient api,
  required Producto producto,
  required Carrito carrito,
  VoidCallback? alVerCarrito,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      key: const Key('producto_flotante'),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, maxHeight: 620),
        child: ProductoDetalleScreen(
          api: api,
          producto: producto,
          carrito: carrito,
          alVerCarrito: alVerCarrito,
          flotante: true,
        ),
      ),
    ),
  );
}

/// Detalle de un producto: descripción, peso y medidas para el envío, y cantidad a comprar.
class ProductoDetalleScreen extends StatefulWidget {
  const ProductoDetalleScreen({
    super.key,
    required this.api,
    required this.producto,
    required this.carrito,
    this.alVerCarrito,
    this.flotante = false,
  });

  final ApiClient api;
  final Producto producto;
  final Carrito carrito;
  final VoidCallback? alVerCarrito;

  /// `true` cuando va dentro de la ventana de [mostrarProductoFlotante].
  final bool flotante;

  @override
  State<ProductoDetalleScreen> createState() => _ProductoDetalleScreenState();
}

class _ProductoDetalleScreenState extends State<ProductoDetalleScreen> {
  late Producto _producto = widget.producto;
  int _cantidad = 1;

  /// Confirmación dentro de la ventana flotante, donde un aviso inferior quedaría detrás.
  String? _agregado;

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
    if (widget.flotante) {
      setState(() => _agregado = '$_cantidad × ${_producto.nombre} en el carrito');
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
    final datosEnvio = Card(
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
    );
    final informacion = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          producto.marca,
          style: tema.textTheme.labelLarge?.copyWith(color: Paleta.textoSuave, letterSpacing: 0.6),
        ),
        const SizedBox(height: 4),
        Text(producto.nombre, style: tema.textTheme.headlineSmall),
        const SizedBox(height: 6),
        Calificacion(valor: producto.calificacion, resenas: producto.numResenas, tamano: 18),
        const SizedBox(height: 12),
        Text(
          formatearPrecio(producto.precio),
          style: tema.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          producto.disponible ? 'Disponible · ${producto.stock} en existencia' : 'Agotado',
          style: TextStyle(
            color: producto.disponible ? Paleta.salvia : tema.colorScheme.error,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 16),
        Text(producto.descripcion, style: tema.textTheme.bodyLarge),
        const SizedBox(height: 16),
        if (!widget.flotante) ...[datosEnvio, const SizedBox(height: 16)],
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
                onPressed: _cantidad < limite ? () => setState(() => _cantidad++) : null,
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
        if (_agregado case final mensaje?) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.check_circle, color: Paleta.salvia, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(mensaje)),
              if (widget.alVerCarrito case final verCarrito?)
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    verCarrito();
                  },
                  child: const Text('Ver carrito'),
                ),
            ],
          ),
        ],
        if (widget.flotante) ...[const SizedBox(height: 20), datosEnvio],
      ],
    );
    final imagen = ImagenProducto(
      sku: producto.sku,
      categoria: producto.categoriaClave,
      tamano: 110,
    );
    if (widget.flotante) {
      return Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: imagen),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 48, 28, 28),
                  child: informacion,
                ),
              ),
            ],
          ),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              tooltip: 'Cerrar',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: const EncabezadoMovil(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            children: [
              SizedBox(height: 220, child: imagen),
              Padding(padding: const EdgeInsets.all(16), child: informacion),
            ],
          ),
        ),
      ),
    );
  }
}
