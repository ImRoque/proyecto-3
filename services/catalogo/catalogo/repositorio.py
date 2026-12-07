"""Capa de acceso a datos del catálogo (patrón Repository).

Las vistas solo hablan con estas clases y reciben diccionarios con los campos exactos del
contrato de docs/api.md. Así el ORM, la búsqueda y la forma del JSON quedan en un solo lugar
y las vistas no dependen de cómo se guardan los datos.
"""
import math
import unicodedata
from decimal import Decimal

from .models import Categoria, MedioEntrega, Producto, TipoServicio, Ubicacion


def normalizar(texto):
    """Pasa a minúsculas y quita acentos para comparar sin distinguirlos."""
    descompuesto = unicodedata.normalize("NFKD", texto.casefold())
    return "".join(c for c in descompuesto if not unicodedata.combining(c))


class MedioRepositorio:
    """Consulta los medios de entrega."""

    @staticmethod
    def _a_dict(medio):
        return {
            "clave": medio.clave,
            "nombre": medio.nombre,
            "descripcion": medio.descripcion,
            "peso_max_kg": medio.peso_max_kg,
            "distancia_max_km": medio.distancia_max_km,
            "velocidad_kmh": medio.velocidad_kmh,
            "costo_base": medio.costo_base,
            "costo_por_km": medio.costo_por_km,
        }

    def listar(self, q=None):
        """Devuelve los medios; si hay `q`, solo los que lo contienen en nombre o descripción.

        La búsqueda ignora mayúsculas y acentos. Se filtra en Python porque el catálogo es
        pequeño y así funciona igual en SQLite y PostgreSQL sin la extensión unaccent.
        """
        medios = MedioEntrega.objects.all()
        if q:
            buscado = normalizar(q)
            medios = [
                m for m in medios
                if buscado in normalizar(m.nombre) or buscado in normalizar(m.descripcion)
            ]
        return [self._a_dict(m) for m in medios]

    def obtener(self, clave):
        """Devuelve el medio con esa clave, o None si no existe."""
        medio = MedioEntrega.objects.filter(clave=clave).first()
        return self._a_dict(medio) if medio else None


class TipoServicioRepositorio:
    """Consulta los tipos de servicio."""

    @staticmethod
    def _a_dict(tipo):
        return {
            "clave": tipo.clave,
            "nombre": tipo.nombre,
            "descripcion": tipo.descripcion,
            "tiempo_max_horas": tipo.tiempo_max_horas,
            "multiplicador_costo": tipo.multiplicador_costo,
        }

    def listar(self):
        return [self._a_dict(t) for t in TipoServicio.objects.all()]


# ---------------------------------------------------------------------------------------------
# Productos
# ---------------------------------------------------------------------------------------------

ORDENES = {
    "relevancia": None,
    "precio_asc": lambda p: (p.precio, p.id),
    "precio_desc": lambda p: (-p.precio, p.id),
    "calificacion": lambda p: (-p.calificacion, -p.num_resenas, p.id),
    "nombre": lambda p: (normalizar(p.nombre), p.id),
    "peso_asc": lambda p: (p.peso_kg, p.id),
}


def _redondear(valor, decimales=2):
    return round(float(valor), decimales)


class CategoriaRepositorio:
    """Consulta los departamentos de la tienda."""

    def listar(self):
        """Categorías con cuántos productos tiene cada una."""
        conteo = {}
        for categoria_id in Producto.objects.values_list("categoria_id", flat=True):
            conteo[categoria_id] = conteo.get(categoria_id, 0) + 1
        return [
            {
                "clave": c.clave,
                "nombre": c.nombre,
                "descripcion": c.descripcion,
                "total_productos": conteo.get(c.id, 0),
            }
            for c in Categoria.objects.all()
        ]

    def existe(self, clave):
        return Categoria.objects.filter(clave=clave).exists()


class ProductoRepositorio:
    """Consulta los productos de la tienda."""

    @staticmethod
    def _a_dict(producto):
        return {
            "sku": producto.sku,
            "nombre": producto.nombre,
            "descripcion": producto.descripcion,
            "categoria": {
                "clave": producto.categoria.clave,
                "nombre": producto.categoria.nombre,
            },
            "marca": producto.marca,
            "precio": _redondear(producto.precio),
            "moneda": "MXN",
            "stock": producto.stock,
            "disponible": producto.stock > 0,
            "calificacion": producto.calificacion,
            "num_resenas": producto.num_resenas,
            "peso_kg": producto.peso_kg,
            "dimensiones_cm": {
                "largo": producto.largo_cm,
                "ancho": producto.ancho_cm,
                "alto": producto.alto_cm,
            },
        }

    def buscar(self, filtros):
        """Devuelve (productos, facetas) según los filtros ya validados.

        `filtros` puede traer q, categoria, marca, precio_min, precio_max, peso_max,
        solo_disponibles y orden. Las facetas (marcas y rango de precios) se calculan sobre
        los productos de la categoría y la búsqueda, antes de filtrar por marca y precio,
        para que el cliente pueda armar los filtros sin perder opciones.
        """
        productos = list(Producto.objects.select_related("categoria"))

        if filtros.get("categoria"):
            productos = [p for p in productos if p.categoria.clave == filtros["categoria"]]
        if filtros.get("q"):
            buscado = normalizar(filtros["q"])
            productos = [
                p for p in productos
                if any(buscado in normalizar(texto)
                       for texto in (p.nombre, p.descripcion, p.marca, p.categoria.nombre))
            ]

        facetas = {
            "marcas": sorted({p.marca for p in productos}, key=normalizar),
            "precio_min": _redondear(min((p.precio for p in productos), default=0)),
            "precio_max": _redondear(max((p.precio for p in productos), default=0)),
        }

        if filtros.get("marca"):
            marca = normalizar(filtros["marca"])
            productos = [p for p in productos if normalizar(p.marca) == marca]
        if filtros.get("precio_min") is not None:
            productos = [p for p in productos if p.precio >= Decimal(str(filtros["precio_min"]))]
        if filtros.get("precio_max") is not None:
            productos = [p for p in productos if p.precio <= Decimal(str(filtros["precio_max"]))]
        if filtros.get("peso_max") is not None:
            productos = [p for p in productos if p.peso_kg <= filtros["peso_max"]]
        if filtros.get("solo_disponibles"):
            productos = [p for p in productos if p.stock > 0]

        clave_orden = ORDENES.get(filtros.get("orden") or "relevancia")
        if clave_orden:
            productos.sort(key=clave_orden)
        return [self._a_dict(p) for p in productos], facetas

    def obtener(self, sku):
        """Devuelve el producto con ese SKU, o None si no existe."""
        producto = Producto.objects.select_related("categoria").filter(sku=sku).first()
        return self._a_dict(producto) if producto else None

    def obtener_varios(self, skus):
        """{sku: producto} de los SKU que existen."""
        productos = Producto.objects.select_related("categoria").filter(sku__in=list(skus))
        return {p.sku: self._a_dict(p) for p in productos}


# ---------------------------------------------------------------------------------------------
# Ubicaciones y distancia
# ---------------------------------------------------------------------------------------------

# Punto de salida de todos los envíos.
ALMACEN = {
    "nombre": "Almacén central",
    "direccion": "Centro Histórico, Ciudad de México",
    "latitud": 19.4326,
    "longitud": -99.1332,
}

RADIO_TIERRA_KM = 6371.0
# La distancia en calle es mayor que en línea recta; 1.3 es un factor común para ciudad.
FACTOR_RUTA = 1.3


def distancia_km(lat1, lon1, lat2, lon2):
    """Distancia estimada por calle: fórmula de Haversine por FACTOR_RUTA, con 1 decimal.

    Nunca devuelve 0: una entrega en la misma zona cuenta al menos 0.5 km.
    """
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = p2 - p1
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    recta = 2 * RADIO_TIERRA_KM * math.asin(math.sqrt(a))
    return max(round(recta * FACTOR_RUTA, 1), 0.5)


class UbicacionRepositorio:
    """Consulta las zonas de entrega y su distancia al almacén."""

    @staticmethod
    def _a_dict(ubicacion):
        return {
            "clave": ubicacion.clave,
            "nombre": ubicacion.nombre,
            "estado": ubicacion.estado,
            "distancia_km": distancia_km(
                ALMACEN["latitud"], ALMACEN["longitud"], ubicacion.latitud, ubicacion.longitud
            ),
        }

    def listar(self):
        return [self._a_dict(u) for u in Ubicacion.objects.all()]

    def obtener(self, clave):
        ubicacion = Ubicacion.objects.filter(clave=clave).first()
        return self._a_dict(ubicacion) if ubicacion else None
