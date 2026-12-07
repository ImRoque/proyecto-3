import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/pedido.dart';
import '../services/api_client.dart';
import '../utils/diseno.dart';
import '../utils/formato.dart';
import '../widgets/encabezado_movil.dart';
import '../widgets/encabezado_web.dart';
import 'rastreo_screen.dart';

/// Pedido registrado: muestra el folio para que el cliente lo guarde.
class ConfirmacionScreen extends StatelessWidget {
  const ConfirmacionScreen({super.key, required this.api, required this.pedido});

  final ApiClient api;
  final Pedido pedido;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: esDisenoWeb(context)
          ? const EncabezadoWeb(volver: 'Seguir comprando')
          : const EncabezadoMovil(),
      body: ListView(
        // En pantallas anchas el contenido queda centrado en una columna.
        padding: EdgeInsets.symmetric(
          horizontal: ((MediaQuery.sizeOf(context).width - 720) / 2).clamp(24, double.infinity),
          vertical: 24,
        ),
        children: [
          Icon(Icons.check_circle, size: 64, color: tema.colorScheme.primary),
          const SizedBox(height: 12),
          Text('Tu folio es', style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          SelectableText(
            pedido.folio,
            key: const Key('folio_confirmado'),
            style: tema.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          Center(
            child: TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: pedido.folio));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Folio copiado'), duration: duracionAviso),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copiar folio'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Guárdalo para rastrear tu pedido.',
            textAlign: TextAlign.center,
            style: tema.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (pedido.productos.isNotEmpty)
            Card(
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.shopping_bag_outlined),
                    title: Text('Productos'),
                  ),
                  for (final producto in pedido.productos)
                    ListTile(
                      dense: true,
                      title: Text('${producto.cantidad} × ${producto.nombre}'),
                      trailing: Text(formatearPrecio(producto.importe)),
                    ),
                ],
              ),
            ),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(iconoMedio(pedido.medio)),
                  title: const Text('Medio'),
                  trailing: Text(nombreMedio(pedido.medio)),
                ),
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: const Text('Destino'),
                  subtitle: Text(pedido.destino),
                ),
                ListTile(
                  leading: const Icon(Icons.scale),
                  title: const Text('Paquete'),
                  trailing: Text(
                    '${formatearNumero(pedido.pesoKg)} kg · '
                    '${formatearNumero(pedido.distanciaKm)} km',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.event),
                  title: const Text('Fecha límite'),
                  trailing: Text(formatearFecha(pedido.fechaLimite)),
                ),
                if (pedido.productos.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.shopping_cart_outlined),
                    title: const Text('Productos'),
                    trailing: Text(formatearPrecio(pedido.subtotalProductos)),
                  ),
                ListTile(
                  leading: const Icon(Icons.local_shipping_outlined),
                  title: const Text('Envío'),
                  trailing: Text(formatearPrecio(pedido.costo)),
                ),
                ListTile(
                  leading: const Icon(Icons.payments),
                  title: const Text('Total'),
                  trailing: Text(
                    '${formatearPrecio(pedido.total)} ${pedido.moneda}',
                    key: const Key('total_pedido'),
                    style: tema.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => RastreoScreen(api: api, folioInicial: pedido.folio),
              ),
            ),
            icon: const Icon(Icons.travel_explore),
            label: const Text('Rastrear este pedido'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.storefront),
            label: const Text('Seguir comprando'),
          ),
        ],
      ),
    );
  }
}
