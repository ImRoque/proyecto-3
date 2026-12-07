import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/carrito.dart';
import 'carrito_screen.dart';
import 'catalogo_screen.dart';
import 'chat_screen.dart';
import 'estado_screen.dart';
import 'rastreo_screen.dart';

/// Pantalla principal con navegación inferior entre las secciones de la app.
///
/// Usa [IndexedStack] para que cada pestaña conserve su estado (por ejemplo, la
/// búsqueda del catálogo) al cambiar de una a otra.
class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key, required this.api, required this.apiUrl});

  final ApiClient api;

  /// URL base del gateway, para la pantalla de estado.
  final String apiUrl;

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

/// Índices de las pestañas.
const int pestanaTienda = 0;
const int pestanaCarrito = 1;

class _InicioScreenState extends State<InicioScreen> {
  int _pestana = pestanaTienda;
  final Carrito _carrito = Carrito();

  @override
  void dispose() {
    _carrito.dispose();
    super.dispose();
  }

  void _ir(int pestana) {
    // Cierra pantallas abiertas encima (detalle de producto) antes de cambiar de pestaña.
    Navigator.of(context).popUntil((ruta) => ruta.isFirst);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _pestana = pestana);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _pestana,
        children: [
          CatalogoScreen(
            api: widget.api,
            carrito: _carrito,
            alVerCarrito: () => _ir(pestanaCarrito),
          ),
          CarritoScreen(
            api: widget.api,
            carrito: _carrito,
            alSeguirComprando: () => _ir(pestanaTienda),
          ),
          RastreoScreen(api: widget.api),
          ChatScreen(api: widget.api),
          EstadoScreen(api: widget.api, apiUrl: widget.apiUrl),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) => setState(() => _pestana = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Tienda',
          ),
          NavigationDestination(
            icon: ListenableBuilder(
              listenable: _carrito,
              builder: (context, _) => Badge(
                isLabelVisible: _carrito.piezas > 0,
                label: Text('${_carrito.piezas}'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
            ),
            selectedIcon: const Icon(Icons.shopping_cart),
            label: 'Carrito',
          ),
          const NavigationDestination(
            icon: Icon(Icons.travel_explore_outlined),
            selectedIcon: Icon(Icons.travel_explore),
            label: 'Rastrear',
          ),
          const NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Asistente',
          ),
          const NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            selectedIcon: Icon(Icons.monitor_heart),
            label: 'Estado',
          ),
        ],
      ),
    );
  }
}
