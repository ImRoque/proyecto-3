"""Vistas del catálogo (docs/api.md, sección "Catálogo").

Las vistas validan la petición y arman la respuesta; los datos los piden al repositorio.
"""
import json
import math

from .errores import respuesta_error, respuesta_json, ruta_no_encontrada
from .paquete import PaqueteInvalido, armar_paquete
from .repositorio import (
    ORDENES, CategoriaRepositorio, MedioRepositorio, ProductoRepositorio,
    TipoServicioRepositorio, UbicacionRepositorio,
)

SERVICIO = "catalogo"
Q_MAX_CARACTERES = 100


def solo(metodo):
    """Solo acepta `metodo`. Otro método responde 404 ruta_no_encontrada (no hay 405)."""
    def decorador(vista):
        def envoltura(request, *args, **kwargs):
            if request.method != metodo:
                return ruta_no_encontrada(request)
            return vista(request, *args, **kwargs)

        envoltura.__name__ = vista.__name__
        envoltura.__doc__ = vista.__doc__
        return envoltura

    return decorador


def solo_get(vista):
    """Solo acepta GET. Otro método responde 404 ruta_no_encontrada.

    El contrato no admite 405, así que una combinación ruta + método que no existe se trata
    como ruta inexistente.
    """
    def envoltura(request, *args, **kwargs):
        if request.method != "GET":
            return ruta_no_encontrada(request)
        return vista(request, *args, **kwargs)

    envoltura.__name__ = vista.__name__
    envoltura.__doc__ = vista.__doc__
    return envoltura


@solo_get
def health(request):
    """GET /api/catalogo/health/ (docs/api.md, "Ruta de salud").

    Responde 200 sin consultar otros servicios ni la base de datos.
    """
    return respuesta_json({"servicio": SERVICIO, "ok": True})


@solo_get
def listar_medios(request):
    """GET /api/catalogo/medios/?q=<texto>"""
    q = request.GET.get("q", "").strip()
    if len(q) > Q_MAX_CARACTERES:
        return respuesta_error(
            "datos_invalidos", f"q no puede tener más de {Q_MAX_CARACTERES} caracteres", 400
        )
    medios = MedioRepositorio().listar(q or None)
    return respuesta_json({"medios": medios, "total": len(medios)})


@solo_get
def detalle_medio(request, clave):
    """GET /api/catalogo/medios/<clave>/"""
    medio = MedioRepositorio().obtener(clave)
    if medio is None:
        return respuesta_error("no_encontrado", f"No existe el medio con clave {clave}", 404)
    return respuesta_json(medio)


@solo_get
def listar_tipos_servicio(request):
    """GET /api/catalogo/tipos-servicio/"""
    tipos = TipoServicioRepositorio().listar()
    return respuesta_json({"tipos_servicio": tipos, "total": len(tipos)})


# ---------------------------------------------------------------------------------------------
# Productos, categorías y ubicaciones
# ---------------------------------------------------------------------------------------------

class _FiltroInvalido(Exception):
    pass


def _numero_no_negativo(texto, nombre):
    try:
        valor = float(texto)
    except ValueError:
        raise _FiltroInvalido(f"{nombre} debe ser un número")
    if not math.isfinite(valor) or valor < 0:
        raise _FiltroInvalido(f"{nombre} debe ser un número mayor o igual que 0")
    return valor


def _leer_filtros(parametros):
    """Valida los parámetros de búsqueda de productos y devuelve un diccionario limpio."""
    filtros = {}
    for campo in ("q", "categoria", "marca"):
        valor = parametros.get(campo, "").strip()
        if len(valor) > Q_MAX_CARACTERES:
            raise _FiltroInvalido(f"{campo} no puede tener más de {Q_MAX_CARACTERES} caracteres")
        filtros[campo] = valor or None

    for campo in ("precio_min", "precio_max", "peso_max"):
        texto = parametros.get(campo, "").strip()
        filtros[campo] = _numero_no_negativo(texto, campo) if texto else None
    if (filtros["precio_min"] is not None and filtros["precio_max"] is not None
            and filtros["precio_min"] > filtros["precio_max"]):
        raise _FiltroInvalido("precio_min no puede ser mayor que precio_max")

    disponibles = parametros.get("solo_disponibles", "").strip().lower()
    if disponibles not in ("", "true", "false", "1", "0"):
        raise _FiltroInvalido("solo_disponibles debe ser true o false")
    filtros["solo_disponibles"] = disponibles in ("true", "1")

    orden = parametros.get("orden", "").strip() or "relevancia"
    if orden not in ORDENES:
        raise _FiltroInvalido(f"orden debe ser uno de: {', '.join(ORDENES)}")
    filtros["orden"] = orden
    return filtros


@solo_get
def listar_productos(request):
    """GET /api/catalogo/productos/?q=&categoria=&marca=&precio_min=&precio_max=&peso_max=
    &solo_disponibles=&orden="""
    try:
        filtros = _leer_filtros(request.GET)
    except _FiltroInvalido as error:
        return respuesta_error("datos_invalidos", str(error), 400)
    if filtros["categoria"] and not CategoriaRepositorio().existe(filtros["categoria"]):
        return respuesta_error(
            "no_encontrado", f"No existe la categoría {filtros['categoria']}", 404
        )
    productos, facetas = ProductoRepositorio().buscar(filtros)
    return respuesta_json({"productos": productos, "total": len(productos), "facetas": facetas})


@solo_get
def detalle_producto(request, sku):
    """GET /api/catalogo/productos/<sku>/"""
    producto = ProductoRepositorio().obtener(sku.upper())
    if producto is None:
        return respuesta_error("no_encontrado", f"No existe el producto {sku}", 404)
    return respuesta_json(producto)


@solo_get
def listar_categorias(request):
    """GET /api/catalogo/categorias/"""
    categorias = CategoriaRepositorio().listar()
    return respuesta_json({"categorias": categorias, "total": len(categorias)})


@solo_get
def listar_ubicaciones(request):
    """GET /api/catalogo/ubicaciones/"""
    ubicaciones = UbicacionRepositorio().listar()
    return respuesta_json({"ubicaciones": ubicaciones, "total": len(ubicaciones)})


@solo("POST")
def paquete(request):
    """POST /api/catalogo/paquete/ con {"productos": [{"sku", "cantidad"}], "ubicacion"}.

    Devuelve peso, medidas de la caja y distancia: lo que necesita el recomendador.
    """
    try:
        datos = json.loads(request.body.decode("utf-8"))
    except (UnicodeDecodeError, ValueError):
        return respuesta_error("datos_invalidos", "El cuerpo no es JSON válido", 400)
    if not isinstance(datos, dict):
        return respuesta_error("datos_invalidos", "El cuerpo debe ser un objeto JSON", 400)
    try:
        resultado = armar_paquete(datos.get("productos"), datos.get("ubicacion"))
    except PaqueteInvalido as error:
        return respuesta_error(error.codigo, error.detalle, error.status)
    return respuesta_json(resultado)
