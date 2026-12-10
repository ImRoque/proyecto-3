/// Datos de prueba de la tienda: productos, paquete y recomendación como los manda el gateway.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'datos_pedidos.dart' show respuestaJson;

Map<String, dynamic> productoJson({
  String sku = 'ELE-002',
  String nombre = 'Smartphone 128 GB',
  String categoria = 'electronica',
  String marca = 'Nexo',
  num precio = 5999.0,
  int stock = 50,
  num peso = 0.45,
}) => {
  'sku': sku,
  'nombre': nombre,
  'descripcion': 'Descripción de $nombre',
  'categoria': {'clave': categoria, 'nombre': 'Electrónica'},
  'marca': marca,
  'precio': precio,
  'moneda': 'MXN',
  'stock': stock,
  'disponible': stock > 0,
  'calificacion': 4.4,
  'num_resenas': 2310,
  'peso_kg': peso,
  'dimensiones_cm': {'largo': 17, 'ancho': 10, 'alto': 6},
};

Map<String, dynamic> listadoJson(List<Map<String, dynamic>> productos) => {
  'productos': productos,
  'total': productos.length,
  'facetas': {
    'marcas': ['Nexo', 'Sonora'],
    'precio_min': 899.0,
    'precio_max': 5999.0,
  },
};

const Map<String, dynamic> categoriasJson = {
  'categorias': [
    {'clave': 'electronica', 'nombre': 'Electrónica', 'descripcion': 'Audio', 'total_productos': 6},
    {'clave': 'libros', 'nombre': 'Libros', 'descripcion': 'Novelas', 'total_productos': 4},
  ],
  'total': 2,
};

const Map<String, dynamic> ubicacionesJson = {
  'ubicaciones': [
    {'clave': 'roma', 'nombre': 'Roma Norte', 'estado': 'Ciudad de México', 'distancia_km': 4.3},
    {'clave': 'puebla', 'nombre': 'Puebla', 'estado': 'Puebla', 'distancia_km': 138.6},
  ],
  'total': 2,
};

Map<String, dynamic> paqueteJson() => {
  'productos': [
    {
      'sku': 'ELE-002',
      'nombre': 'Smartphone 128 GB',
      'cantidad': 1,
      'precio_unitario': 5999.0,
      'importe': 5999.0,
      'peso_kg': 3.5,
      'dimensiones_cm': {'largo': 30, 'ancho': 20, 'alto': 15},
    },
  ],
  'piezas': 1,
  'subtotal_productos': 5999.0,
  'moneda': 'MXN',
  'peso_kg': 3.5,
  'dimensiones_cm': {'largo': 30, 'ancho': 20, 'alto': 15},
  'origen': {'nombre': 'Almacén central', 'direccion': 'Centro Histórico, Ciudad de México'},
  'destino': {
    'clave': 'roma',
    'nombre': 'Roma Norte',
    'estado': 'Ciudad de México',
    'distancia_km': 4.3,
  },
  'distancia_km': 4.3,
};

Map<String, dynamic> _regla(String codigo, String nombre, bool cumple, String detalle) => {
  'codigo': codigo,
  'nombre': nombre,
  'cumple': cumple,
  'detalle': detalle,
};

/// Recomendación en la que la regla R1 corrige al modelo: propone dron y queda motocicleta.
Map<String, dynamic> recomendacionJson() {
  final cumpleTodo = [
    _regla('R1', 'Peso máximo', true, 'El paquete pesa 3.5 kg'),
    _regla('R2', 'Distancia máxima', true, 'El envío es de 4.3 km'),
    _regla('R3', 'Tamaño del paquete', true, 'El lado más largo mide 30 cm'),
    _regla('R4', 'Urgencia', true, 'El envío no es urgente'),
  ];
  return {
    'medio_modelo': 'dron',
    'confianza': 0.62,
    'medio_final': 'motocicleta',
    'confianza_final': 0.25,
    'corregido_por_reglas': true,
    'motivo': 'El dron no lleva más de 2 kg (el paquete pesa 3.5 kg) [R1. Peso máximo]',
    'alternativas': [
      {'medio': 'bicicleta', 'confianza': 0.08},
      {'medio': 'camioneta', 'confianza': 0.05},
    ],
    'ranking': [
      {
        'posicion': 1,
        'medio': 'dron',
        'confianza': 0.62,
        'apto': false,
        'elegido': false,
        'descartado_por': {
          'codigo': 'R1',
          'nombre': 'Peso máximo',
          'motivo': 'El dron no lleva más de 2 kg (el paquete pesa 3.5 kg)',
        },
        'reglas': [
          _regla(
            'R1',
            'Peso máximo',
            false,
            'El dron no lleva más de 2 kg (el paquete pesa 3.5 kg)',
          ),
          ...cumpleTodo.skip(1),
        ],
      },
      {
        'posicion': 2,
        'medio': 'motocicleta',
        'confianza': 0.25,
        'apto': true,
        'elegido': true,
        'descartado_por': null,
        'reglas': cumpleTodo,
      },
      {
        'posicion': 3,
        'medio': 'bicicleta',
        'confianza': 0.08,
        'apto': true,
        'elegido': false,
        'descartado_por': null,
        'reglas': cumpleTodo,
      },
      {
        'posicion': 4,
        'medio': 'camioneta',
        'confianza': 0.05,
        'apto': true,
        'elegido': false,
        'descartado_por': null,
        'reglas': cumpleTodo,
      },
    ],
    'pasos': [
      {'numero': 1, 'titulo': 'Datos del paquete', 'tipo': 'entrada', 'detalle': 'Peso 3.5 kg'},
      {'numero': 2, 'titulo': 'Predicción del modelo', 'tipo': 'modelo', 'detalle': 'dron 62.0 %'},
      {'numero': 3, 'titulo': 'Reglas de negocio', 'tipo': 'reglas', 'detalle': 'R1 a R4'},
      {
        'numero': 4,
        'titulo': '1. Dron (62.0 %)',
        'tipo': 'evaluacion',
        'medio': 'dron',
        'apto': false,
        'detalle': 'Descartado por R1 (Peso máximo)',
      },
      {
        'numero': 5,
        'titulo': 'Decisión final',
        'tipo': 'decision',
        'detalle': 'Se eligió motocicleta',
      },
    ],
  };
}

const Map<String, dynamic> mediosJson = {
  'medios': [
    {
      'clave': 'motocicleta',
      'nombre': 'Motocicleta',
      'descripcion': 'Ciudad',
      'peso_max_kg': 20,
      'distancia_max_km': 40,
      'velocidad_kmh': 35,
      'costo_base': 40.0,
      'costo_por_km': 4.5,
    },
    {
      'clave': 'bicicleta',
      'nombre': 'Bicicleta',
      'descripcion': 'Corta',
      'peso_max_kg': 8,
      'distancia_max_km': 8,
      'velocidad_kmh': 15,
      'costo_base': 25.0,
      'costo_por_km': 2.0,
    },
  ],
  'total': 2,
};

const Map<String, dynamic> tiposJson = {
  'tipos_servicio': [
    {
      'clave': 'estandar',
      'nombre': 'Estándar',
      'descripcion': 'Hasta 3 días',
      'tiempo_max_horas': 72,
      'multiplicador_costo': 1.0,
    },
    {
      'clave': 'express',
      'nombre': 'Express',
      'descripcion': 'Hasta 24 horas',
      'tiempo_max_horas': 24,
      'multiplicador_costo': 1.5,
    },
  ],
  'total': 2,
};

/// Gateway falso que responde a todas las rutas de la tienda. Guarda las peticiones.
MockClient gatewayFalso(List<http.Request> peticiones, {Map<String, dynamic>? pedido}) {
  return MockClient((request) async {
    peticiones.add(request);
    final ruta = request.url.path;
    switch (ruta) {
      case '/api/catalogo/productos/':
        return respuestaJson(
          listadoJson([
            productoJson(),
            productoJson(sku: 'ELE-003', nombre: 'Bocina Bluetooth', marca: 'Sonora', precio: 899),
          ]),
          200,
        );
      case '/api/catalogo/categorias/':
        return respuestaJson(categoriasJson, 200);
      case '/api/catalogo/ubicaciones/':
        return respuestaJson(ubicacionesJson, 200);
      case '/api/catalogo/paquete/':
        return respuestaJson(paqueteJson(), 200);
      case '/api/catalogo/medios/':
        return respuestaJson(mediosJson, 200);
      case '/api/catalogo/tipos-servicio/':
        return respuestaJson(tiposJson, 200);
      case '/api/recomendar/':
        return respuestaJson(recomendacionJson(), 200);
      case '/api/pedidos/':
        return respuestaJson(pedido ?? {}, 201);
    }
    if (ruta.startsWith('/api/catalogo/productos/')) {
      return respuestaJson(productoJson(), 200);
    }
    final servicio = request.url.pathSegments[1];
    return http.Response(jsonEncode({'servicio': servicio, 'ok': true}), 200);
  });
}
