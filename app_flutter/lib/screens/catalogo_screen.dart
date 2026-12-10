import 'dart:async';

import 'package:flutter/material.dart';

import '../models/producto.dart';
import '../services/api_client.dart';
import '../services/aviso_error.dart';
import '../services/carrito.dart';
import '../tema.dart';
import '../utils/diseno.dart';
import '../utils/formato.dart';
import '../utils/imagenes_productos.dart';
import '../widgets/encabezado_movil.dart';
import '../widgets/logo_velox.dart';
import 'producto_detalle_screen.dart';

/// Máximo de caracteres de búsqueda que acepta el servidor (docs/api.md).
const int busquedaMaxCaracteres = 100;

/// Espera después de la última tecla antes de buscar.
const Duration esperaBusqueda = Duration(milliseconds: 400);

/// Opciones de peso máximo del panel de filtros: (kg, etiqueta).
const List<(double, String)> opcionesPeso = [
  (2, 'Hasta 2 kg'),
  (8, 'Hasta 8 kg'),
  (20, 'Hasta 20 kg'),
];

/// Catálogo de productos de la tienda: búsqueda, categorías, filtros y orden.
class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key, required this.api, required this.carrito, this.alVerCarrito});

  final ApiClient api;
  final Carrito carrito;

  /// Abre la pestaña del carrito (desde "Comprar ahora" o el aviso de producto agregado).
  final VoidCallback? alVerCarrito;

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  final _busqueda = TextEditingController();
  Timer? _temporizador;

  FiltrosProductos _filtros = const FiltrosProductos();
  List<Categoria>? _categorias;
  ResultadoProductos? _resultado;
  AvisoError? _error;
  bool _cargando = false;

  /// Cuenta las búsquedas para ignorar respuestas viejas que lleguen tarde.
  int _numeroConsulta = 0;

  @override
  void initState() {
    super.initState();
    _cargarCategorias();
    _buscar();
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarCategorias() async {
    try {
      final categorias = await widget.api.listarCategorias();
      if (mounted) setState(() => _categorias = categorias);
    } on ApiException {
      // Sin categorías la búsqueda sigue funcionando; se reintenta al recargar.
    }
  }

  void _alEscribir(String texto) {
    _temporizador?.cancel();
    _temporizador = Timer(esperaBusqueda, () => _aplicar(_filtros.copyWith(q: texto)));
  }

  void _limpiarBusqueda() {
    _temporizador?.cancel();
    _busqueda.clear();
    _aplicar(_filtros.copyWith(q: ''));
  }

  void _aplicar(FiltrosProductos filtros) {
    setState(() => _filtros = filtros);
    _buscar();
  }

  Future<void> _buscar() async {
    final numero = ++_numeroConsulta;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final resultado = await widget.api.listarProductos(_filtros);
      if (!mounted || numero != _numeroConsulta) return;
      setState(() {
        _resultado = resultado;
        _cargando = false;
      });
    } on ApiException catch (e) {
      if (!mounted || numero != _numeroConsulta) return;
      setState(() {
        _error = AvisoError.de(e, funcion: 'El catálogo');
        _cargando = false;
      });
    }
  }

  Future<void> _recargar() async {
    if (_categorias == null) unawaited(_cargarCategorias());
    await _buscar();
  }

  Future<void> _abrirFiltros() async {
    final resultado = _resultado;
    final panel = _PanelFiltros(
      filtros: _filtros,
      marcas: resultado?.marcas ?? const [],
      precioMin: resultado?.precioMin,
      precioMax: resultado?.precioMax,
    );
    final nuevos = esDisenoWeb(context)
        ? await showDialog<FiltrosProductos>(
            context: context,
            builder: (_) => Dialog(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(padding: const EdgeInsets.only(top: 20), child: panel),
              ),
            ),
          )
        : await showModalBottomSheet<FiltrosProductos>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (_) => panel,
          );
    if (nuevos != null) _aplicar(nuevos);
  }

  void _agregar(Producto producto) {
    final antes = widget.carrito.cantidadDe(producto.sku);
    final ahora = widget.carrito.agregar(producto);
    final mensajero = ScaffoldMessenger.of(context);
    mensajero.hideCurrentSnackBar();
    mensajero.showSnackBar(
      SnackBar(
        width: esDisenoWeb(context) ? 460 : null,
        duration: duracionAviso,
        persist: false,
        content: Text(
          ahora == antes
              ? 'Ya tienes el máximo disponible de ${producto.nombre}'
              : '${producto.nombre} agregado al carrito',
        ),
        action: widget.alVerCarrito == null
            ? null
            : SnackBarAction(label: 'Ver carrito', onPressed: widget.alVerCarrito!),
      ),
    );
  }

  void _abrirDetalle(Producto producto) {
    if (esDisenoWeb(context)) {
      mostrarProductoFlotante(
        context,
        api: widget.api,
        producto: producto,
        carrito: widget.carrito,
        alVerCarrito: widget.alVerCarrito,
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductoDetalleScreen(
          api: widget.api,
          producto: producto,
          carrito: widget.carrito,
          alVerCarrito: widget.alVerCarrito,
        ),
      ),
    );
  }

  /// Portada: sin búsqueda, categoría ni filtros.
  bool get _esPortada =>
      _filtros.q.trim().isEmpty && _filtros.categoria == null && _filtros.activos == 0;

  @override
  Widget build(BuildContext context) {
    final web = esDisenoWeb(context);
    return Scaffold(
      appBar: web ? null : _encabezadoMovil(),
      body: web ? _disenoWeb(context) : _disenoMovil(context),
    );
  }

  /// Marca, buscador y carrito en la barra negra.
  PreferredSizeWidget _encabezadoMovil() {
    return EncabezadoMovil(
      buscador: _buscador(),
      accion: ListenableBuilder(
        listenable: widget.carrito,
        builder: (context, _) => IconButton(
          tooltip: 'Carrito',
          color: Colors.white,
          onPressed: widget.alVerCarrito,
          icon: Badge(
            isLabelVisible: widget.carrito.piezas > 0,
            label: Text('${widget.carrito.piezas}'),
            child: const Icon(Icons.shopping_bag_outlined),
          ),
        ),
      ),
    );
  }

  Widget _disenoMovil(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: _listado([
            SliverToBoxAdapter(child: _barraCategorias(context)),
            SliverToBoxAdapter(child: _barraHerramientas(context)),
            ..._contenido(context),
          ]),
        ),
      ],
    );
  }

  /// Categorías en una columna lateral; buscador, herramientas y productos a la derecha.
  Widget _disenoWeb(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 240, child: _menuCategorias(context)),
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                    child: _buscador(borde: Paleta.borde),
                  ),
                  _barraHerramientas(context),
                  Expanded(child: _listado(_contenido(context))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _listado(List<Widget> slivers) {
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _recargar,
          color: Paleta.grafito,
          child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: slivers),
        ),
        // Al buscar o filtrar con productos a la vista, el logo late sobre la lista.
        if (_cargando && _resultado != null)
          const Positioned(top: 8, left: 0, right: 0, child: CargandoVelox(tamano: 36)),
      ],
    );
  }

  Widget _menuCategorias(BuildContext context) {
    Widget opcion(String nombre, IconData icono, String? clave) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: ListTile(
          dense: true,
          selected: _filtros.categoria == clave,
          selectedTileColor: Paleta.arenaClara,
          shape: const StadiumBorder(),
          leading: Icon(icono, size: 20),
          title: Text(nombre),
          // Al cambiar de categoría la marca elegida puede no existir en la nueva.
          onTap: () => _aplicar(_filtros.copyWith(categoria: () => clave, marca: () => null)),
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 0, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text('Categorías', style: Theme.of(context).textTheme.titleMedium),
          ),
          opcion('Todo', Icons.grid_view_outlined, null),
          for (final categoria in _categorias ?? const <Categoria>[])
            opcion(categoria.nombre, iconoCategoria(categoria.clave), categoria.clave),
        ],
      ),
    );
  }

  Widget _buscador({Color? borde}) {
    final lado = borde == null ? BorderSide.none : BorderSide(color: borde);
    return SizedBox(
      height: 42,
      child: TextField(
        controller: _busqueda,
        maxLength: busquedaMaxCaracteres,
        textInputAction: TextInputAction.search,
        onChanged: _alEscribir,
        onSubmitted: (texto) {
          _temporizador?.cancel();
          _aplicar(_filtros.copyWith(q: texto));
        },
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          // En el encabezado móvil el texto largo se cortaba ("Buscar produc…").
          hintText: MediaQuery.sizeOf(context).width < 480
              ? 'Buscar'
              : 'Buscar productos, marcas y más',
          hintStyle: const TextStyle(color: Paleta.textoSuave, fontSize: 14),
          prefixIcon: const Icon(Icons.search, color: Paleta.textoSuave),
          counterText: '',
          contentPadding: EdgeInsets.zero,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: lado),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: lado,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: Paleta.arenaOscura, width: 1.5),
          ),
          suffixIcon: ListenableBuilder(
            listenable: _busqueda,
            builder: (context, _) => _busqueda.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Limpiar búsqueda',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: _limpiarBusqueda,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _barraCategorias(BuildContext context) {
    final categorias = _categorias ?? const <Categoria>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_esPortada) const _TituloSeccion('Categorías'),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('Todo'),
                  selected: _filtros.categoria == null,
                  onSelected: (_) =>
                      _aplicar(_filtros.copyWith(categoria: () => null, marca: () => null)),
                ),
              ),
              for (final categoria in categorias)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(
                      iconoCategoria(categoria.clave),
                      size: 18,
                      color: _filtros.categoria == categoria.clave
                          ? Colors.white
                          : Paleta.textoSuave,
                    ),
                    label: Text(categoria.nombre),
                    selected: _filtros.categoria == categoria.clave,
                    // Al cambiar de categoría la marca elegida puede no existir en la nueva.
                    onSelected: (_) => _aplicar(
                      _filtros.copyWith(categoria: () => categoria.clave, marca: () => null),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _barraHerramientas(BuildContext context) {
    final tema = Theme.of(context);
    final total = _resultado?.total;
    final activos = _filtros.activos;
    // En pantallas angostas el orden se muestra solo con su icono.
    final angosta = MediaQuery.sizeOf(context).width < 480;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _esPortada ? 'Productos para ti' : 'Resultados',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleMedium,
                ),
                Text(
                  total == null ? '' : '$total ${total == 1 ? 'resultado' : 'resultados'}',
                  style: tema.textTheme.bodySmall?.copyWith(color: Paleta.textoSuave),
                ),
              ],
            ),
          ),
          PopupMenuButton<OrdenProductos>(
            tooltip: 'Ordenar',
            initialValue: _filtros.orden,
            onSelected: (orden) => _aplicar(_filtros.copyWith(orden: orden)),
            itemBuilder: (_) => [
              for (final orden in OrdenProductos.values)
                PopupMenuItem(value: orden, child: Text(orden.etiqueta)),
            ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.swap_vert, size: 20, semanticLabel: 'Ordenar'),
                    if (!angosta) ...[
                      const SizedBox(width: 4),
                      Text(_filtros.orden.etiqueta, style: tema.textTheme.bodyMedium),
                    ],
                  ],
                ),
              ),
            ),
          ),
          TextButton.icon(
            key: const Key('abrir_filtros'),
            onPressed: _abrirFiltros,
            icon: Badge(
              isLabelVisible: activos > 0,
              label: Text('$activos'),
              child: const Icon(Icons.tune, size: 20),
            ),
            label: const Text('Filtros'),
          ),
        ],
      ),
    );
  }

  List<Widget> _contenido(BuildContext context) {
    final error = _error;
    final resultado = _resultado;
    if (error != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Aviso(
            icono: Icons.cloud_off,
            titulo: error.titulo,
            mensaje: error.mensaje,
            accion: FilledButton.icon(
              onPressed: _recargar,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ),
        ),
      ];
    }
    if (resultado == null) {
      return const [SliverFillRemaining(hasScrollBody: false, child: CargandoVelox())];
    }
    if (resultado.productos.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Aviso(
            icono: Icons.search_off,
            titulo: 'Sin resultados',
            mensaje: 'No encontramos productos con esa búsqueda o esos filtros.',
            accion: OutlinedButton(
              onPressed: () {
                _busqueda.clear();
                _aplicar(const FiltrosProductos());
              },
              child: const Text('Quitar filtros'),
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            // La foto toma el alto que sobra (ver TarjetaProducto), así que no queda hueco.
            mainAxisExtent: 360,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: resultado.productos.length,
          itemBuilder: (context, i) {
            final producto = resultado.productos[i];
            return TarjetaProducto(
              producto: producto,
              alTocar: () => _abrirDetalle(producto),
              alAgregar: producto.disponible ? () => _agregar(producto) : null,
            );
          },
        ),
      ),
    ];
  }
}

/// Título de una sección de la portada.
class _TituloSeccion extends StatelessWidget {
  const _TituloSeccion(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Text(texto, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// Foto del producto (`assets/productos/<SKU>`). Mientras no exista, muestra el icono de su
/// categoría sobre un fondo neutro.
class ImagenProducto extends StatelessWidget {
  const ImagenProducto({super.key, required this.sku, required this.categoria, this.tamano = 56});

  final String sku;
  final String categoria;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final paquete = DefaultAssetBundle.of(context);
    return FutureBuilder<Map<String, String>>(
      future: imagenesProductos(paquete),
      builder: (context, indice) {
        final ruta = indice.data?[sku];
        if (ruta == null) return _icono();
        return ColoredBox(
          color: Colors.white,
          child: Image.asset(
            ruta,
            bundle: paquete,
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => _icono(),
          ),
        );
      },
    );
  }

  Widget _icono() {
    final color = colorCategoria(categoria);
    return Container(
      color: const Color(0xFFF8F6F2),
      alignment: Alignment.center,
      child: Container(
        width: tamano * 1.7,
        height: tamano * 1.7,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.08)),
        child: Icon(iconoCategoria(categoria), size: tamano, color: color),
      ),
    );
  }
}

/// Estrellas de calificación con el número de reseñas.
class Calificacion extends StatelessWidget {
  const Calificacion({super.key, required this.valor, required this.resenas, this.tamano = 14});

  final double valor;
  final int resenas;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            valor >= i
                ? Icons.star_rounded
                : valor >= i - 0.5
                ? Icons.star_half_rounded
                : Icons.star_outline_rounded,
            size: tamano,
            color: Paleta.arenaOscura,
          ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            '${valor.toStringAsFixed(1)} ($resenas)',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Paleta.textoSuave),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Producto en la cuadrícula del catálogo.
class TarjetaProducto extends StatelessWidget {
  const TarjetaProducto({
    super.key,
    required this.producto,
    required this.alTocar,
    required this.alAgregar,
  });

  final Producto producto;
  final VoidCallback alTocar;

  /// `null` si no hay existencias.
  final VoidCallback? alAgregar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: alTocar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // La foto ocupa el espacio que sobra; los datos van a su tamaño natural. Así el
            // precio queda pegado a la información, sin hueco, y nada se desborda si el
            // texto es más grande.
            Expanded(
              child: ImagenProducto(
                sku: producto.sku,
                categoria: producto.categoriaClave,
                tamano: 42,
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    producto.marca.toUpperCase(),
                    style: tema.textTheme.labelSmall?.copyWith(
                      color: Paleta.textoSuave,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Siempre reserva dos líneas para que todas las tarjetas de una fila
                  // tengan la foto del mismo tamaño.
                  SizedBox(
                    height: MediaQuery.textScalerOf(context).scale(14) * 1.25 * 2,
                    child: Text(
                      producto.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium?.copyWith(height: 1.25),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Calificacion(valor: producto.calificacion, resenas: producto.numResenas),
                  const SizedBox(height: 8),
                  Text(
                    formatearPrecio(producto.precio),
                    style: tema.textTheme.titleLarge?.copyWith(letterSpacing: -0.3),
                  ),
                  Text(
                    producto.disponible
                        ? 'Disponible · ${formatearNumero(producto.pesoKg)} kg'
                        : 'Sin existencias',
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: producto.disponible ? Paleta.salvia : Paleta.textoSuave,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: OutlinedButton.icon(
                key: Key('agregar_${producto.sku}'),
                onPressed: alAgregar,
                icon: const Icon(Icons.add, size: 18),
                label: Text(producto.disponible ? 'Agregar' : 'Agotado'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Panel inferior con marca, rango de precio, peso y disponibilidad.
class _PanelFiltros extends StatefulWidget {
  const _PanelFiltros({
    required this.filtros,
    required this.marcas,
    required this.precioMin,
    required this.precioMax,
  });

  final FiltrosProductos filtros;
  final List<String> marcas;
  final double? precioMin;
  final double? precioMax;

  @override
  State<_PanelFiltros> createState() => _PanelFiltrosState();
}

class _PanelFiltrosState extends State<_PanelFiltros> {
  late String? _marca = widget.filtros.marca;
  late double? _pesoMax = widget.filtros.pesoMax;
  late bool _soloDisponibles = widget.filtros.soloDisponibles;
  late final _precioMin = TextEditingController(text: _texto(widget.filtros.precioMin));
  late final _precioMax = TextEditingController(text: _texto(widget.filtros.precioMax));
  String? _errorPrecio;

  static String _texto(double? valor) => valor == null ? '' : formatearNumero(valor);

  static double? _leer(String texto) {
    final valor = double.tryParse(texto.trim().replaceAll(',', '.'));
    return valor == null || valor < 0 || !valor.isFinite ? null : valor;
  }

  @override
  void dispose() {
    _precioMin.dispose();
    _precioMax.dispose();
    super.dispose();
  }

  void _aplicar() {
    final minimo = _leer(_precioMin.text);
    final maximo = _leer(_precioMax.text);
    if ((_precioMin.text.trim().isNotEmpty && minimo == null) ||
        (_precioMax.text.trim().isNotEmpty && maximo == null)) {
      setState(() => _errorPrecio = 'Escribe un número mayor o igual que 0');
      return;
    }
    if (minimo != null && maximo != null && minimo > maximo) {
      setState(() => _errorPrecio = 'El mínimo no puede ser mayor que el máximo');
      return;
    }
    Navigator.of(context).pop(
      widget.filtros.copyWith(
        marca: () => _marca,
        precioMin: () => minimo,
        precioMax: () => maximo,
        pesoMax: () => _pesoMax,
        soloDisponibles: _soloDisponibles,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final marcas = {...widget.marcas, ?_marca}.toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filtros', style: tema.textTheme.titleLarge),
            const SizedBox(height: 16),
            Text('Marca', style: tema.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text('Todas'),
                  selected: _marca == null,
                  onSelected: (_) => setState(() => _marca = null),
                ),
                for (final marca in marcas)
                  ChoiceChip(
                    label: Text(marca),
                    selected: _marca == marca,
                    onSelected: (_) => setState(() => _marca = marca),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Precio (MXN)', style: tema.textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('precio_min'),
                    controller: _precioMin,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Mínimo',
                      hintText: widget.precioMin == null ? null : _texto(widget.precioMin),
                      prefixText: '\$ ',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('precio_max'),
                    controller: _precioMax,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Máximo',
                      hintText: widget.precioMax == null ? null : _texto(widget.precioMax),
                      prefixText: '\$ ',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            if (_errorPrecio case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(error, style: TextStyle(color: tema.colorScheme.error)),
              ),
            const SizedBox(height: 16),
            Text('Peso del producto', style: tema.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text('Cualquiera'),
                  selected: _pesoMax == null,
                  onSelected: (_) => setState(() => _pesoMax = null),
                ),
                for (final (kg, etiqueta) in opcionesPeso)
                  ChoiceChip(
                    label: Text(etiqueta),
                    selected: _pesoMax == kg,
                    onSelected: (_) => setState(() => _pesoMax = kg),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Solo productos disponibles'),
              value: _soloDisponibles,
              onChanged: (valor) => setState(() => _soloDisponibles = valor),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(widget.filtros.sinFiltrosDelPanel()),
                  child: const Text('Limpiar'),
                ),
                const Spacer(),
                FilledButton(
                  key: const Key('aplicar_filtros'),
                  onPressed: _aplicar,
                  child: const Text('Aplicar filtros'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Mensaje centrado para los estados de error y lista vacía.
class _Aviso extends StatelessWidget {
  const _Aviso({required this.icono, required this.titulo, required this.mensaje, this.accion});

  final IconData icono;
  final String titulo;
  final String mensaje;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final accion = this.accion;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(titulo, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(mensaje, textAlign: TextAlign.center),
            if (accion != null) ...[const SizedBox(height: 16), accion],
          ],
        ),
      ),
    );
  }
}
