import 'package:flutter/material.dart';

import '../models/envio.dart';
import '../services/api_client.dart';
import '../services/aviso_error.dart';
import '../services/carrito.dart';
import '../utils/diseno.dart';
import '../utils/formato.dart';
import '../widgets/encabezado_movil.dart';
import '../widgets/logo_velox.dart';
import '../widgets/pagina_web.dart';
import '../tema.dart';
import 'catalogo_screen.dart' show ImagenProducto;
import 'recomendacion_screen.dart';

/// Máximo de caracteres de la dirección (docs/api.md).
const int direccionMaxCaracteres = 150;

/// Carrito y datos de entrega.
///
/// El cliente elige su ubicación y escribe su calle y número. El peso, las
/// medidas y la distancia salen de los productos y de la ubicación.
class CarritoScreen extends StatefulWidget {
  const CarritoScreen({
    super.key,
    required this.api,
    required this.carrito,
    this.alSeguirComprando,
  });

  final ApiClient api;
  final Carrito carrito;
  final VoidCallback? alSeguirComprando;

  @override
  State<CarritoScreen> createState() => _CarritoScreenState();
}

class _CarritoScreenState extends State<CarritoScreen> {
  final _direccion = TextEditingController();

  List<Ubicacion>? _ubicaciones;
  AvisoError? _errorUbicaciones;
  String? _ubicacion;

  bool _calculando = false;
  AvisoError? _errorCalculo;

  @override
  void initState() {
    super.initState();
    _cargarUbicaciones();
  }

  @override
  void dispose() {
    _direccion.dispose();
    super.dispose();
  }

  Future<void> _cargarUbicaciones() async {
    setState(() => _errorUbicaciones = null);
    try {
      final ubicaciones = await widget.api.listarUbicaciones();
      if (mounted) setState(() => _ubicaciones = ubicaciones);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorUbicaciones = AvisoError.de(e, funcion: 'El catálogo'));
    }
  }

  bool get _datosCompletos => _ubicacion != null && _direccion.text.trim().isNotEmpty;

  /// Arma el paquete con el catálogo y pide la recomendación.
  Future<void> _calcularEnvio() async {
    final ubicacion = _ubicacion;
    if (ubicacion == null || !_datosCompletos || _calculando) return;
    setState(() {
      _calculando = true;
      _errorCalculo = null;
    });
    try {
      final paquete = await widget.api.armarPaquete(widget.carrito.articulos(), ubicacion);
      final recomendacion = await widget.api.recomendar(paquete, urgente: false);
      if (!mounted) return;
      setState(() => _calculando = false);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecomendacionScreen(
            api: widget.api,
            carrito: widget.carrito,
            paquete: paquete,
            recomendacion: recomendacion,
            direccion: _direccion.text,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      final funcion = e.codigoError == 'modelo_no_disponible' || (e.mensaje.contains('recomendar'))
          ? 'El recomendador'
          : 'El cálculo del envío';
      setState(() {
        _calculando = false;
        _errorCalculo = AvisoError.de(e, funcion: funcion);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final web = esDisenoWeb(context);
    final cuerpo = ListenableBuilder(
      listenable: widget.carrito,
      builder: (context, _) => widget.carrito.vacio ? _carritoVacio(context) : _contenido(context),
    );
    return Scaffold(
      appBar: web ? null : const EncabezadoMovil(),
      body: web ? PaginaWeb(titulo: 'Carrito', anchoMaximo: 1100, child: cuerpo) : cuerpo,
    );
  }

  Widget _carritoVacio(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 56,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text('Tu carrito está vacío', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('Agrega productos desde la tienda.', textAlign: TextAlign.center),
            if (widget.alSeguirComprando != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: widget.alSeguirComprando,
                icon: const Icon(Icons.storefront),
                label: const Text('Ir a la tienda'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _contenido(BuildContext context) {
    final tema = Theme.of(context);
    final carrito = widget.carrito;
    final resumen = <Widget>[
      for (final item in carrito.items) _ItemCarrito(item: item, carrito: carrito),
      const SizedBox(height: 8),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _Fila(
                'Productos (${carrito.piezas} ${carrito.piezas == 1 ? 'pieza' : 'piezas'})',
                formatearPrecio(carrito.subtotal),
              ),
              const SizedBox(height: 4),
              _Fila('Peso total', '${carrito.pesoKg.toStringAsFixed(2)} kg'),
            ],
          ),
        ),
      ),
    ];
    final envio = <Widget>[
      Text('¿A dónde lo enviamos?', style: tema.textTheme.titleLarge),
      const SizedBox(height: 12),
      _selectorUbicacion(context),
      const SizedBox(height: 12),
      TextField(
        key: const Key('direccion'),
        controller: _direccion,
        // Redibuja para habilitar el botón al escribir la dirección.
        onChanged: (_) => setState(() {}),
        maxLength: direccionMaxCaracteres,
        enabled: !_calculando,
        decoration: const InputDecoration(
          labelText: 'Calle y número',
          hintText: 'Ej. Av. Insurgentes Sur 1234, int. 5',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 4),
      if (_errorCalculo case final error?) ...[
        const SizedBox(height: 8),
        Card(
          color: tema.colorScheme.errorContainer,
          child: ListTile(
            leading: Icon(Icons.error_outline, color: tema.colorScheme.onErrorContainer),
            title: Text(error.titulo),
            subtitle: Text(error.mensaje),
            textColor: tema.colorScheme.onErrorContainer,
          ),
        ),
      ],
      const SizedBox(height: 16),
      FilledButton.icon(
        key: const Key('calcular_envio'),
        onPressed: !_datosCompletos || _calculando ? null : _calcularEnvio,
        icon: _calculando
            ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.auto_awesome),
        label: Text(_calculando ? 'Calculando…' : 'Ver recomendación de envío'),
      ),
      if (!_datosCompletos)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 16, color: Paleta.textoSuave),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Elige tu ubicación y escribe tu calle y número para continuar.',
                  style: tema.textTheme.bodySmall?.copyWith(color: Paleta.textoSuave),
                ),
              ),
            ],
          ),
        ),
    ];
    // En web: productos a la izquierda y datos de entrega a la derecha.
    if (esDisenoWeb(context)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: resumen),
          ),
          SizedBox(
            width: 420,
            child: ListView(padding: const EdgeInsets.all(16), children: envio),
          ),
        ],
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding:
              const EdgeInsets.all(16) +
              EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          children: [...resumen, const SizedBox(height: 24), ...envio],
        ),
      ),
    );
  }

  Widget _selectorUbicacion(BuildContext context) {
    final error = _errorUbicaciones;
    if (error != null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_off),
          title: Text(error.titulo),
          subtitle: const Text('No se pudieron cargar las ubicaciones.'),
          trailing: IconButton(
            tooltip: 'Reintentar',
            onPressed: _cargarUbicaciones,
            icon: const Icon(Icons.refresh),
          ),
        ),
      );
    }
    final ubicaciones = _ubicaciones;
    if (ubicaciones == null) return const CargandoVelox(tamano: 36);
    return DropdownButtonFormField<String>(
      key: const Key('ubicacion'),
      initialValue: _ubicacion,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Tu ubicación',
        prefixIcon: Icon(Icons.place_outlined),
        border: OutlineInputBorder(),
      ),
      items: [
        for (final u in ubicaciones)
          DropdownMenuItem(
            value: u.clave,
            child: Text(
              '${u.nombre}, ${u.estado} · ${formatearNumero(u.distanciaKm)} km',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: _calculando ? null : (valor) => setState(() => _ubicacion = valor),
    );
  }
}

class _ItemCarrito extends StatelessWidget {
  const _ItemCarrito({required this.item, required this.carrito});

  final ItemCarrito item;
  final Carrito carrito;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final producto = item.producto;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          SizedBox(
            width: 80,
            height: 96,
            child: ImagenProducto(
              sku: producto.sku,
              categoria: producto.categoriaClave,
              tamano: 36,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(producto.nombre, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    '${formatearPrecio(producto.precio)} · ${formatearNumero(producto.pesoKg)} kg c/u',
                    style: tema.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatearPrecio(item.importe),
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Menos',
                    onPressed: () => carrito.cambiarCantidad(producto.sku, item.cantidad - 1),
                    icon: Icon(item.cantidad == 1 ? Icons.delete_outline : Icons.remove),
                  ),
                  Text('${item.cantidad}', key: Key('cantidad_${producto.sku}')),
                  IconButton(
                    tooltip: 'Más',
                    onPressed: item.cantidad < Carrito.limite(producto)
                        ? () => carrito.cambiarCantidad(producto.sku, item.cantidad + 1)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.etiqueta, this.valor);

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(etiqueta)),
        Text(valor, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
