/// Ubicaciones, paquete y recomendación del envío (docs/api.md, "Catálogo · Paquete" y
/// "Recomendar").
library;

import 'pedido.dart' show Dimensiones;

/// Zona de entrega que elige el cliente. La distancia ya viene calculada desde el almacén.
class Ubicacion {
  const Ubicacion({
    required this.clave,
    required this.nombre,
    required this.estado,
    required this.distanciaKm,
  });

  factory Ubicacion.fromJson(Map<String, dynamic> json) {
    try {
      return Ubicacion(
        clave: json['clave'] as String,
        nombre: json['nombre'] as String,
        estado: json['estado'] as String,
        distanciaKm: (json['distancia_km'] as num).toDouble(),
      );
    } on TypeError {
      throw const FormatException('La ubicación no tiene el formato del contrato.');
    }
  }

  final String clave;
  final String nombre;
  final String estado;
  final double distanciaKm;
}

/// Producto y cantidad que se manda al servidor.
class ArticuloPedido {
  const ArticuloPedido({required this.sku, required this.cantidad});

  final String sku;
  final int cantidad;

  Map<String, dynamic> toJson() => {'sku': sku, 'cantidad': cantidad};
}

/// Línea del paquete con el precio y el peso del producto.
class LineaPaquete {
  const LineaPaquete({
    required this.sku,
    required this.nombre,
    required this.cantidad,
    required this.precioUnitario,
    required this.importe,
    required this.pesoKg,
  });

  factory LineaPaquete.fromJson(Map<String, dynamic> json) => LineaPaquete(
    sku: json['sku'] as String,
    nombre: json['nombre'] as String,
    cantidad: (json['cantidad'] as num).toInt(),
    precioUnitario: (json['precio_unitario'] as num).toDouble(),
    importe: (json['importe'] as num).toDouble(),
    pesoKg: (json['peso_kg'] as num? ?? 0).toDouble(),
  );

  final String sku;
  final String nombre;
  final int cantidad;
  final double precioUnitario;
  final double importe;
  final double pesoKg;
}

/// Respuesta de `POST /api/catalogo/paquete/`: lo que necesita el recomendador.
class Paquete {
  const Paquete({
    required this.productos,
    required this.piezas,
    required this.subtotalProductos,
    required this.pesoKg,
    required this.dimensiones,
    required this.origen,
    required this.destino,
    required this.distanciaKm,
  });

  factory Paquete.fromJson(Map<String, dynamic> json) {
    try {
      final origen = json['origen'] as Map<String, dynamic>;
      return Paquete(
        productos: [
          for (final p in json['productos'] as List)
            LineaPaquete.fromJson(p as Map<String, dynamic>),
        ],
        piezas: (json['piezas'] as num).toInt(),
        subtotalProductos: (json['subtotal_productos'] as num).toDouble(),
        pesoKg: (json['peso_kg'] as num).toDouble(),
        dimensiones: Dimensiones.fromJson(json['dimensiones_cm'] as Map<String, dynamic>),
        origen: '${origen['nombre']}, ${origen['direccion']}',
        destino: Ubicacion.fromJson(json['destino'] as Map<String, dynamic>),
        distanciaKm: (json['distancia_km'] as num).toDouble(),
      );
    } on TypeError {
      throw const FormatException('El paquete no tiene el formato del contrato.');
    }
  }

  final List<LineaPaquete> productos;
  final int piezas;
  final double subtotalProductos;
  final double pesoKg;
  final Dimensiones dimensiones;
  final String origen;
  final Ubicacion destino;
  final double distanciaKm;
}

/// Resultado de una regla de negocio para un medio.
class EvaluacionRegla {
  const EvaluacionRegla({
    required this.codigo,
    required this.nombre,
    required this.cumple,
    required this.detalle,
  });

  factory EvaluacionRegla.fromJson(Map<String, dynamic> json) => EvaluacionRegla(
    codigo: json['codigo'] as String,
    nombre: json['nombre'] as String,
    cumple: json['cumple'] as bool,
    detalle: json['detalle'] as String,
  );

  final String codigo;
  final String nombre;
  final bool cumple;
  final String detalle;
}

/// Un medio dentro del ranking del recomendador.
class PosicionRanking {
  const PosicionRanking({
    required this.posicion,
    required this.medio,
    required this.confianza,
    required this.apto,
    required this.elegido,
    required this.reglas,
    this.descartadoPor,
  });

  factory PosicionRanking.fromJson(Map<String, dynamic> json) {
    final descartado = json['descartado_por'] as Map<String, dynamic>?;
    return PosicionRanking(
      posicion: (json['posicion'] as num).toInt(),
      medio: json['medio'] as String,
      confianza: (json['confianza'] as num).toDouble(),
      apto: json['apto'] as bool,
      elegido: json['elegido'] as bool,
      descartadoPor: descartado == null
          ? null
          : EvaluacionRegla(
              codigo: descartado['codigo'] as String,
              nombre: descartado['nombre'] as String,
              cumple: false,
              detalle: descartado['motivo'] as String,
            ),
      reglas: [
        for (final r in json['reglas'] as List) EvaluacionRegla.fromJson(r as Map<String, dynamic>),
      ],
    );
  }

  final int posicion;
  final String medio;

  /// Probabilidad que le dio el modelo, de 0 a 1.
  final double confianza;
  final bool apto;
  final bool elegido;

  /// Primera regla que descartó al medio; `null` si es apto.
  final EvaluacionRegla? descartadoPor;
  final List<EvaluacionRegla> reglas;
}

/// Paso de la explicación de la recomendación.
class PasoRecomendacion {
  const PasoRecomendacion({
    required this.numero,
    required this.titulo,
    required this.tipo,
    required this.detalle,
    this.apto,
  });

  factory PasoRecomendacion.fromJson(Map<String, dynamic> json) => PasoRecomendacion(
    numero: (json['numero'] as num).toInt(),
    titulo: json['titulo'] as String,
    tipo: json['tipo'] as String,
    detalle: json['detalle'] as String,
    apto: json['apto'] as bool?,
  );

  final int numero;
  final String titulo;

  /// `entrada`, `modelo`, `reglas`, `evaluacion` o `decision`.
  final String tipo;
  final String detalle;

  /// Solo en los pasos `evaluacion`.
  final bool? apto;
}

/// Respuesta de `POST /api/recomendar/`.
class Recomendacion {
  const Recomendacion({
    required this.medioModelo,
    required this.confianza,
    required this.medioFinal,
    required this.confianzaFinal,
    required this.corregidoPorReglas,
    required this.motivo,
    required this.ranking,
    required this.pasos,
  });

  factory Recomendacion.fromJson(Map<String, dynamic> json) {
    try {
      return Recomendacion(
        medioModelo: json['medio_modelo'] as String,
        confianza: (json['confianza'] as num).toDouble(),
        medioFinal: json['medio_final'] as String,
        confianzaFinal: (json['confianza_final'] as num).toDouble(),
        corregidoPorReglas: json['corregido_por_reglas'] as bool,
        motivo: json['motivo'] as String,
        ranking: [
          for (final r in json['ranking'] as List)
            PosicionRanking.fromJson(r as Map<String, dynamic>),
        ],
        pasos: [
          for (final p in json['pasos'] as List)
            PasoRecomendacion.fromJson(p as Map<String, dynamic>),
        ],
      );
    } on TypeError {
      throw const FormatException('La recomendación no tiene el formato del contrato.');
    }
  }

  /// Primera opción del modelo, antes de aplicar reglas.
  final String medioModelo;

  /// Probabilidad de [medioModelo].
  final double confianza;

  /// Medio que queda después de aplicar las reglas.
  final String medioFinal;

  /// Probabilidad de [medioFinal].
  final double confianzaFinal;
  final bool corregidoPorReglas;
  final String motivo;
  final List<PosicionRanking> ranking;
  final List<PasoRecomendacion> pasos;

  /// Medios que cumplen todas las reglas, en el orden del modelo.
  List<String> get aptos => [
    for (final r in ranking)
      if (r.apto) r.medio,
  ];

  /// Resumen que se guarda con el pedido.
  Map<String, dynamic> resumen() => {
    'medio_modelo': medioModelo,
    'medio_final': medioFinal,
    'confianza': confianza,
    'corregido_por_reglas': corregidoPorReglas,
  };
}
