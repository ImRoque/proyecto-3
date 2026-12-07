"""Arma el paquete de un envío a partir de los productos que compra el cliente.

El cliente solo elige productos y su ubicación. De aquí salen los datos que necesita el
recomendador: peso total, medidas de la caja y distancia desde el almacén.
"""
import math
from decimal import Decimal

from .repositorio import ALMACEN, ProductoRepositorio, UbicacionRepositorio

CANTIDAD_MAX = 20
PRODUCTOS_MAX = 30
# Holgura de la caja por el material de empaque (5 %).
HOLGURA_EMPAQUE = 1.05


class PaqueteInvalido(Exception):
    """Algún dato de la solicitud no permite armar el paquete."""

    def __init__(self, codigo, detalle, status=400):
        super().__init__(detalle)
        self.codigo = codigo
        self.detalle = detalle
        self.status = status


def _arriba(valor):
    """Redondea hacia arriba a 1 decimal, para que la caja nunca quede corta."""
    return math.ceil(valor * 10 - 1e-9) / 10


def dimensiones_caja(articulos):
    """Medidas (largo, ancho, alto) de una caja donde caben todos los artículos.

    `articulos` es una lista de ((largo, ancho, alto), cantidad). Regla sencilla:
    - largo y ancho: los más grandes de entre los artículos (cada uno acostado sobre su cara
      más grande);
    - alto: lo necesario para que quepa el volumen total, y nunca menos que el artículo más
      alto.
    Con un solo artículo la caja es la del producto.
    """
    if len(articulos) == 1 and articulos[0][1] == 1:
        largo, ancho, alto = sorted(articulos[0][0], reverse=True)
        return largo, ancho, alto

    medidas = [sorted(m, reverse=True) for m, _ in articulos]
    largo = max(m[0] for m in medidas)
    ancho = max(m[1] for m in medidas)
    alto_min = max(m[2] for m in medidas)
    volumen = sum(m[0] * m[1] * m[2] * cantidad for m, (_, cantidad) in zip(medidas, articulos))
    alto = max(volumen * HOLGURA_EMPAQUE / (largo * ancho), alto_min)
    return _arriba(largo), _arriba(ancho), _arriba(alto)


def _leer_articulos(productos):
    if not isinstance(productos, list) or not productos:
        raise PaqueteInvalido("datos_invalidos", "productos debe ser una lista con al menos un producto")
    if len(productos) > PRODUCTOS_MAX:
        raise PaqueteInvalido("datos_invalidos", f"productos no puede tener más de {PRODUCTOS_MAX} elementos")

    cantidades = {}
    for posicion, item in enumerate(productos, 1):
        if not isinstance(item, dict):
            raise PaqueteInvalido("datos_invalidos", f"productos[{posicion}] debe ser un objeto con sku y cantidad")
        sku = item.get("sku")
        cantidad = item.get("cantidad", 1)
        if not isinstance(sku, str) or not sku.strip():
            raise PaqueteInvalido("datos_invalidos", f"productos[{posicion}].sku debe ser un texto no vacío")
        if isinstance(cantidad, bool) or not isinstance(cantidad, int) or not 1 <= cantidad <= CANTIDAD_MAX:
            raise PaqueteInvalido(
                "datos_invalidos",
                f"productos[{posicion}].cantidad debe ser un entero entre 1 y {CANTIDAD_MAX}",
            )
        sku = sku.strip().upper()
        # El mismo SKU dos veces se junta en una sola línea.
        cantidades[sku] = cantidades.get(sku, 0) + cantidad
        if cantidades[sku] > CANTIDAD_MAX:
            raise PaqueteInvalido("datos_invalidos", f"No se pueden pedir más de {CANTIDAD_MAX} piezas de {sku}")
    return cantidades


def armar_paquete(productos, ubicacion):
    """Devuelve el paquete del envío como diccionario del contrato.

    Lanza PaqueteInvalido si los datos no sirven, un SKU no existe, no hay existencias
    o la ubicación no existe.
    """
    cantidades = _leer_articulos(productos)
    if not isinstance(ubicacion, str) or not ubicacion.strip():
        raise PaqueteInvalido("datos_invalidos", "ubicacion debe ser la clave de una ubicación del catálogo")

    encontrados = ProductoRepositorio().obtener_varios(cantidades)
    faltantes = [sku for sku in cantidades if sku not in encontrados]
    if faltantes:
        raise PaqueteInvalido("no_encontrado", f"No existe el producto {', '.join(faltantes)}", 404)

    destino = UbicacionRepositorio().obtener(ubicacion.strip())
    if destino is None:
        raise PaqueteInvalido("no_encontrado", f"No existe la ubicación {ubicacion.strip()}", 404)

    lineas = []
    articulos = []
    peso = 0.0
    subtotal = Decimal("0")
    for sku, cantidad in cantidades.items():
        producto = encontrados[sku]
        if producto["stock"] < cantidad:
            raise PaqueteInvalido(
                "sin_existencias",
                f"Solo hay {producto['stock']} piezas de {producto['nombre']}",
                409,
            )
        precio = Decimal(str(producto["precio"]))
        dimensiones = producto["dimensiones_cm"]
        lineas.append({
            "sku": sku,
            "nombre": producto["nombre"],
            "cantidad": cantidad,
            "precio_unitario": float(precio),
            "importe": float(precio * cantidad),
            "peso_kg": producto["peso_kg"],
            "dimensiones_cm": dimensiones,
        })
        articulos.append(((dimensiones["largo"], dimensiones["ancho"], dimensiones["alto"]), cantidad))
        peso += producto["peso_kg"] * cantidad
        subtotal += precio * cantidad

    largo, ancho, alto = dimensiones_caja(articulos)
    return {
        "productos": lineas,
        "piezas": sum(cantidades.values()),
        "subtotal_productos": float(subtotal),
        "moneda": "MXN",
        "peso_kg": round(peso, 2),
        "dimensiones_cm": {"largo": largo, "ancho": ancho, "alto": alto},
        "origen": {"nombre": ALMACEN["nombre"], "direccion": ALMACEN["direccion"]},
        "destino": destino,
        "distancia_km": destino["distancia_km"],
    }
