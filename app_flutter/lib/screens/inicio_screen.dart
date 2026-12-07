import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/carrito.dart';
import '../utils/diseno.dart';
import '../widgets/barra_flotante.dart';
import '../widgets/barra_web.dart';
import 'carrito_screen.dart';
import 'catalogo_screen.dart';
import 'chat_screen.dart';
import 'rastreo_screen.dart';

/// Pantalla principal. En web la navegación va arriba; en móvil, en una barra flotante.
///
/// Usa [IndexedStack] para que cada pestaña conserve su estado (por ejemplo, la
/// búsqueda del catálogo) al cambiar de una a otra.
class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key, required this.api});

  final ApiClient api;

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

  List<DestinoBarra> get _destinos => [
    const DestinoBarra(
      icono: CupertinoIcons.house,
      iconoSeleccionado: CupertinoIcons.house_fill,
      etiqueta: 'Tienda',
    ),
    DestinoBarra(
      icono: CupertinoIcons.cart,
      iconoSeleccionado: CupertinoIcons.cart_fill,
      etiqueta: 'Carrito',
      contador: _carrito.piezas,
    ),
    const DestinoBarra(
      icono: CupertinoIcons.cube_box,
      iconoSeleccionado: CupertinoIcons.cube_box_fill,
      etiqueta: 'Rastrear',
    ),
    const DestinoBarra(
      icono: CupertinoIcons.chat_bubble,
      iconoSeleccionado: CupertinoIcons.chat_bubble_fill,
      etiqueta: 'Asistente',
    ),
  ];

  void _seleccionar(int pestana) => setState(() => _pestana = pestana);

  @override
  Widget build(BuildContext context) {
    final web = esDisenoWeb(context);
    return Scaffold(
      // En móvil el contenido pasa por debajo de la barra flotante; cada pantalla deja el
      // margen inferior con MediaQuery.paddingOf(context).bottom.
      extendBody: true,
      body: Column(
        children: [
          if (web)
            ListenableBuilder(
              listenable: _carrito,
              builder: (context, _) => BarraWeb(
                destinos: _destinos,
                seleccionado: _pestana,
                alSeleccionar: _seleccionar,
              ),
            ),
          Expanded(
            // La clave conserva el estado de las pestañas al cambiar de diseño.
            key: const ValueKey('contenido'),
            child: IndexedStack(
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
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: web
          ? null
          : ListenableBuilder(
              listenable: _carrito,
              builder: (context, _) => BarraFlotante(
                destinos: _destinos,
                seleccionado: _pestana,
                alSeleccionar: _seleccionar,
              ),
            ),
    );
  }
}
