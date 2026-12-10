/// Productos de la tienda (docs/api.md, sección "Catálogo · Productos").
library;

import 'pedido.dart' show Dimensiones;

/// Departamento de la tienda.
class Categoria {
  const Categoria({
    required this.clave,
    required this.nombre,
    required this.descripcion,
    required this.totalProductos,
  });

  factory Categoria.fromJson(Map<String, dynamic> json) {
    try {
      return Categoria(
        clave: json['clave'] as String,
        nombre: json['nombre'] as String,
        descripcion: json['descripcion'] as String,
        totalProductos: (json['total_productos'] as num).toInt(),
      );
    } on TypeError {
      throw const FormatException('La categoría no tiene el formato del contrato.');
    }
  }

  final String clave;
  final String nombre;
  final String descripcion;
  final int totalProductos;
}

/// Artículo de la tienda. Ya trae su peso y sus medidas empacado.
class Producto {
  const Producto({
    required this.sku,
    required this.nombre,
    required this.descripcion,
    required this.categoriaClave,
    required this.categoriaNombre,
    required this.marca,
    required this.precio,
    required this.stock,
    required this.calificacion,
    required this.numResenas,
    required this.pesoKg,
    required this.dimensiones,
  });

  factory Producto.fromJson(Map<String, dynamic> json) {
    try {
      final categoria = json['categoria'] as Map<String, dynamic>;
      return Producto(
        sku: json['sku'] as String,
        nombre: json['nombre'] as String,
        descripcion: json['descripcion'] as String,
        categoriaClave: categoria['clave'] as String,
        categoriaNombre: categoria['nombre'] as String,
        marca: json['marca'] as String,
        precio: (json['precio'] as num).toDouble(),
        stock: (json['stock'] as num).toInt(),
        calificacion: (json['calificacion'] as num).toDouble(),
        numResenas: (json['num_resenas'] as num).toInt(),
        pesoKg: (json['peso_kg'] as num).toDouble(),
        dimensiones: Dimensiones.fromJson(json['dimensiones_cm'] as Map<String, dynamic>),
      );
    } on TypeError {
      throw const FormatException('El producto no tiene el formato del contrato.');
    }
  }

  final String sku;
  final String nombre;
  final String descripcion;
  final String categoriaClave;
  final String categoriaNombre;
  final String marca;

  /// Precio en MXN.
  final double precio;
  final int stock;
  final double calificacion;
  final int numResenas;

  /// Peso empacado.
  final double pesoKg;

  /// Medidas de la caja del producto, en cm.
  final Dimensiones dimensiones;

  bool get disponible => stock > 0;
}

/// Orden de los resultados que acepta el servidor.
enum OrdenProductos {
  relevancia('relevancia', 'Más relevantes'),
  precioAsc('precio_asc', 'Precio: menor a mayor'),
  precioDesc('precio_desc', 'Precio: mayor a menor'),
  calificacion('calificacion', 'Mejor calificados'),
  nombre('nombre', 'Nombre (A-Z)'),
  pesoAsc('peso_asc', 'Más ligeros');

  const OrdenProductos(this.valor, this.etiqueta);

  final String valor;
  final String etiqueta;
}

/// Filtros de `GET /api/catalogo/productos/`.
class FiltrosProductos {
  const FiltrosProductos({
    this.q = '',
    this.categoria,
    this.marca,
    this.precioMin,
    this.precioMax,
    this.pesoMax,
    this.soloDisponibles = false,
    this.orden = OrdenProductos.relevancia,
  });

  final String q;
  final String? categoria;
  final String? marca;
  final double? precioMin;
  final double? precioMax;
  final double? pesoMax;
  final bool soloDisponibles;
  final OrdenProductos orden;

  /// Cuántos filtros del panel "Filtros" están activos (sin contar búsqueda ni categoría).
  int get activos => [
    marca != null,
    precioMin != null,
    precioMax != null,
    pesoMax != null,
    soloDisponibles,
  ].where((activo) => activo).length;

  FiltrosProductos copyWith({
    String? q,
    String? Function()? categoria,
    String? Function()? marca,
    double? Function()? precioMin,
    double? Function()? precioMax,
    double? Function()? pesoMax,
    bool? soloDisponibles,
    OrdenProductos? orden,
  }) {
    return FiltrosProductos(
      q: q ?? this.q,
      categoria: categoria != null ? categoria() : this.categoria,
      marca: marca != null ? marca() : this.marca,
      precioMin: precioMin != null ? precioMin() : this.precioMin,
      precioMax: precioMax != null ? precioMax() : this.precioMax,
      pesoMax: pesoMax != null ? pesoMax() : this.pesoMax,
      soloDisponibles: soloDisponibles ?? this.soloDisponibles,
      orden: orden ?? this.orden,
    );
  }

  /// Quita los filtros del panel; conserva búsqueda, categoría y orden.
  FiltrosProductos sinFiltrosDelPanel() =>
      FiltrosProductos(q: q, categoria: categoria, orden: orden);

  /// Parámetros de consulta; solo los que tienen valor.
  Map<String, String> aParametros() {
    String numero(double valor) =>
        valor == valor.roundToDouble() ? valor.toStringAsFixed(0) : valor.toString();
    return {
      if (q.trim().isNotEmpty) 'q': q.trim(),
      'categoria': ?categoria,
      'marca': ?marca,
      if (precioMin != null) 'precio_min': numero(precioMin!),
      if (precioMax != null) 'precio_max': numero(precioMax!),
      if (pesoMax != null) 'peso_max': numero(pesoMax!),
      if (soloDisponibles) 'solo_disponibles': 'true',
      if (orden != OrdenProductos.relevancia) 'orden': orden.valor,
    };
  }
}

/// Respuesta de `GET /api/catalogo/productos/`.
class ResultadoProductos {
  const ResultadoProductos({
    required this.productos,
    required this.total,
    required this.marcas,
    required this.precioMin,
    required this.precioMax,
  });

  factory ResultadoProductos.fromJson(Map<String, dynamic> json) {
    try {
      final facetas = json['facetas'] as Map<String, dynamic>;
      return ResultadoProductos(
        productos: [
          for (final p in json['productos'] as List) Producto.fromJson(p as Map<String, dynamic>),
        ],
        total: (json['total'] as num).toInt(),
        marcas: [for (final m in facetas['marcas'] as List) m as String],
        precioMin: (facetas['precio_min'] as num).toDouble(),
        precioMax: (facetas['precio_max'] as num).toDouble(),
      );
    } on TypeError {
      throw const FormatException('El listado de productos no tiene el formato del contrato.');
    }
  }

  final List<Producto> productos;
  final int total;

  /// Marcas disponibles en la búsqueda y la categoría actuales.
  final List<String> marcas;
  final double precioMin;
  final double precioMax;
}
