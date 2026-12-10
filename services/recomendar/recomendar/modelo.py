"""Carga del modelo entrenado (modelos/recomendador.joblib).

El archivo guarda un RecomendadorConReglas (recomendador.py): el árbol de decisión y las
reglas de negocio juntos, así que las probabilidades que da ya consideran las reglas.

El modelo se carga UNA vez, al iniciar el servicio (RecomendarConfig.ready). Las peticiones
solo leen el modelo ya cargado; nunca se entrena ni se vuelve a leer el archivo en una
petición. Si el archivo falta o no se puede leer, el servicio arranca igual y la ruta de
recomendación responde 503 modelo_no_disponible.
"""
import logging
import os
from dataclasses import dataclass
from pathlib import Path

import joblib
import sklearn

from .recomendador import FEATURES, RecomendadorConReglas

logger = logging.getLogger(__name__)

RUTA_POR_DEFECTO = Path(__file__).resolve().parent.parent / "modelos" / "recomendador.joblib"
FEATURES_ESPERADAS = FEATURES


@dataclass(frozen=True)
class Prediccion:
    """Probabilidad por medio, ya con las reglas aplicadas por el propio recomendador."""

    probabilidades: dict
    # True si el árbol no dio probabilidad a ningún medio apto y se repartió en partes iguales.
    reparto_uniforme: bool = False


class ModeloRecomendador:
    """Envuelve el RecomendadorConReglas cargado y el orden de sus entradas."""

    def __init__(self, recomendador, features):
        if not isinstance(recomendador, RecomendadorConReglas):
            raise ValueError("El modelo no integra las reglas de negocio; vuelve a entrenarlo")
        if list(features) != FEATURES_ESPERADAS:
            raise ValueError(f"Features inesperadas en el modelo: {features}")
        self.recomendador = recomendador
        self.features = list(features)

    @property
    def descripcion(self):
        """Nombre legible del modelo, para explicar la recomendación."""
        return self.recomendador.descripcion

    def prediccion(self, envio):
        """Prediccion con la probabilidad de cada medio; los que una regla descarta valen 0."""
        valores = envio.como_features()
        fila = [valores[nombre] for nombre in self.features]
        probabilidades, repartida = self.recomendador.probabilidades(fila)
        return Prediccion(probabilidades, repartida)


_modelo = None
_error_carga = "El modelo no se ha cargado"


def ruta_configurada():
    return Path(os.environ.get("MODELO_RUTA") or RUTA_POR_DEFECTO)


def cargar(ruta=None):
    """Lee el .joblib y lo deja listo para las peticiones. Devuelve True si se cargó."""
    global _modelo, _error_carga
    ruta = Path(ruta) if ruta else ruta_configurada()
    try:
        artefacto = joblib.load(ruta)
        recomendador, features = artefacto["modelo"], artefacto["features"]
    except FileNotFoundError:
        _modelo, _error_carga = None, f"No existe el archivo del modelo {ruta.name}"
        logger.warning("Modelo no disponible: no existe %s", ruta)
        return False
    except Exception as error:  # archivo dañado, formato distinto, versión incompatible
        _modelo, _error_carga = None, "No se pudo leer el archivo del modelo"
        logger.error("Modelo no disponible: no se pudo cargar %s (%s)", ruta, error)
        return False

    try:
        modelo = ModeloRecomendador(recomendador, features)
    except ValueError as error:  # p. ej. un .joblib viejo, con el árbol sin las reglas
        _modelo, _error_carga = None, str(error)
        logger.error("Modelo no disponible: %s (%s)", error, ruta)
        return False

    version = artefacto.get("sklearn_version")
    if version and version != sklearn.__version__:
        logger.warning("El modelo se entrenó con scikit-learn %s y se cargó con %s",
                       version, sklearn.__version__)
    _modelo, _error_carga = modelo, None
    logger.info("Modelo cargado desde %s", ruta)
    return True


def obtener():
    """Modelo cargado, o None si no está disponible."""
    return _modelo


def error_carga():
    return _error_carga


def usar(modelo):
    """Reemplaza el modelo cargado (para pruebas). Devuelve el anterior."""
    global _modelo, _error_carga
    anterior = _modelo
    _modelo = modelo
    _error_carga = None if modelo else "El modelo no se ha cargado"
    return anterior
