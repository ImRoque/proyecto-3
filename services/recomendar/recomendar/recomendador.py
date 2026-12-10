"""Recomendador de medios con las reglas de negocio integradas en el modelo.

Las reglas R1 a R4 (reglas.py) no se aplican después de los porcentajes: son parte del
recomendador y lo usan de dos formas al calcularlos.

1. Como entradas del árbol de decisión. A los 6 datos del paquete se agregan 4 columnas,
   `apto_<medio>`, con 1 si el medio cumple todas las reglas y 0 si alguna lo descarta. El
   árbol aprende con ellas desde el entrenamiento.
2. Como restricción de las probabilidades. `predict_proba` deja en 0 la probabilidad de cada
   medio que una regla descarta y reparte el 100 % entre los medios aptos. Por eso el
   recomendador nunca puede proponer un medio que no cumple las reglas.

La clase es un estimador de scikit-learn (fit / predict_proba / predict), se entrena con
entrenamiento/entrenar.py y se guarda completa en modelos/recomendador.joblib: el árbol y las
reglas viajan juntos. No depende de Django para que el script de entrenamiento la pueda usar.
"""
from dataclasses import dataclass

import numpy as np
from sklearn.base import BaseEstimator, ClassifierMixin
from sklearn.tree import DecisionTreeClassifier

from .reglas import MEDIOS, REGLAS, primera_regla_que_descarta

# Lo que recibe el recomendador, en este orden (las columnas del dataset).
FEATURES = ["peso_kg", "distancia_km", "urgente", "largo_cm", "ancho_cm", "alto_cm"]
# Lo que ve el árbol por dentro: los datos del paquete más el resultado de las reglas.
FEATURES_REGLAS = [f"apto_{medio}" for medio in MEDIOS]
FEATURES_INTERNAS = FEATURES + FEATURES_REGLAS


@dataclass(frozen=True)
class Paquete:
    """Los datos de una fila, con la misma interfaz que usan las reglas."""

    peso_kg: float
    distancia_km: float
    urgente: bool
    largo_cm: float
    ancho_cm: float
    alto_cm: float

    @property
    def lado_max_cm(self):
        return max(self.largo_cm, self.ancho_cm, self.alto_cm)

    @classmethod
    def desde_fila(cls, fila):
        peso, distancia, urgente, largo, ancho, alto = (float(v) for v in fila)
        return cls(peso, distancia, bool(urgente), largo, ancho, alto)


def aptitud(X, medios=MEDIOS, reglas=REGLAS):
    """Matriz (filas × medios) con 1 si el medio cumple todas las reglas y 0 si no."""
    X = np.asarray(X, dtype=float)
    resultado = np.zeros((len(X), len(medios)))
    for i, fila in enumerate(X):
        paquete = Paquete.desde_fila(fila)
        for j, medio in enumerate(medios):
            regla, _ = primera_regla_que_descarta(paquete, medio, reglas)
            resultado[i, j] = 0.0 if regla else 1.0
    return resultado


class RecomendadorConReglas(ClassifierMixin, BaseEstimator):
    """Árbol de decisión que calcula los porcentajes con las reglas de negocio incluidas."""

    def __init__(self, max_depth=8, min_samples_leaf=5, random_state=None):
        self.max_depth = max_depth
        self.min_samples_leaf = min_samples_leaf
        self.random_state = random_state

    def _con_reglas(self, X):
        """Los 6 datos del paquete más las 4 columnas apto_<medio>."""
        X = np.asarray(X, dtype=float)
        if X.ndim != 2 or X.shape[1] != len(FEATURES):
            raise ValueError(f"Se esperaban {len(FEATURES)} columnas: {', '.join(FEATURES)}")
        return np.hstack([X, aptitud(X)])

    def fit(self, X, y):
        self.arbol_ = DecisionTreeClassifier(
            max_depth=self.max_depth,
            min_samples_leaf=self.min_samples_leaf,
            random_state=self.random_state,
        )
        self.arbol_.fit(self._con_reglas(X), y)
        self.classes_ = self.arbol_.classes_
        return self

    def _probabilidades(self, X):
        """(probabilidades con reglas, aptitud por clase, filas repartidas en partes iguales)."""
        X = np.asarray(X, dtype=float)
        internas = self._con_reglas(X)
        probabilidades = self.arbol_.predict_proba(internas)
        # Las columnas apto_<medio> siguen el orden de MEDIOS; las clases, el del árbol.
        indice = {medio: j for j, medio in enumerate(MEDIOS)}
        aptos = internas[:, len(FEATURES):][:, [indice[str(c)] for c in self.classes_]]

        probabilidades = probabilidades * aptos
        sumas = probabilidades.sum(axis=1)
        # Si el árbol no le dio probabilidad a ningún medio apto, se reparte entre los aptos.
        repartidas = (sumas == 0) & (aptos.sum(axis=1) > 0)
        probabilidades[repartidas] = aptos[repartidas]
        sumas = probabilidades.sum(axis=1, keepdims=True)
        probabilidades = np.divide(probabilidades, sumas, out=np.zeros_like(probabilidades),
                                   where=sumas > 0)
        return probabilidades, aptos, repartidas

    def predict_proba(self, X):
        """Probabilidad de cada clase (en el orden de classes_). Los medios que una regla
        descarta valen 0; si ningún medio es apto, la fila es toda 0."""
        return self._probabilidades(X)[0]

    def predict(self, X):
        """Medio con mayor probabilidad entre los aptos; "" si ningún medio es apto."""
        probabilidades, aptos, _ = self._probabilidades(X)
        elegidos = self.classes_[probabilidades.argmax(axis=1)].astype(object)
        elegidos[aptos.sum(axis=1) == 0] = ""
        return elegidos

    def probabilidades(self, fila):
        """Una sola fila: ({medio: probabilidad}, si se repartió en partes iguales)."""
        probabilidades, _, repartidas = self._probabilidades([fila])
        return (
            {str(c): float(p) for c, p in zip(self.classes_, probabilidades[0])},
            bool(repartidas[0]),
        )

    @property
    def descripcion(self):
        arbol = getattr(self, "arbol_", None)
        if arbol is None:
            return "recomendador con reglas"
        return (f"recomendador con reglas integradas (árbol de decisión de profundidad "
                f"{arbol.get_depth()}, {arbol.get_n_leaves()} hojas)")
