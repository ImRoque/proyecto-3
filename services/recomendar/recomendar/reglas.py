"""Reglas de negocio del recomendador (docs/api.md, "Reglas de negocio").

Las reglas son parte del modelo, no un paso posterior: RecomendadorConReglas
(recomendador.py) las usa como entradas del árbol (`apto_<medio>`) y para dejar en 0 % la
probabilidad de los medios que descartan.

Patrón Strategy: cada regla es una clase con la misma interfaz, `evaluar(envio, medio)`, que
devuelve si el medio cumple y la explicación; `descarta(envio, medio)` devuelve solo el motivo
cuando el medio no puede hacer el envío, o None si la regla no lo descarta.
El recomendador recorre REGLAS en orden sin saber qué revisa cada una; agregar o quitar una
regla no cambia el resto del código.
"""

MEDIOS = ("camioneta", "motocicleta", "bicicleta", "dron")

# Límites por medio. Deben coincidir con peso_max_kg y distancia_max_km del catálogo.
PESO_MAX_KG = {"dron": 2, "bicicleta": 8, "motocicleta": 20, "camioneta": 1000}
DISTANCIA_MAX_KM = {"dron": 10, "bicicleta": 8, "motocicleta": 40, "camioneta": 300}
LADO_MAX_CM = {"dron": 40, "bicicleta": 50, "motocicleta": 60, "camioneta": 200}
DISTANCIA_URGENTE_BICICLETA_KM = 3


CON_ARTICULO = {
    "camioneta": "La camioneta",
    "motocicleta": "La motocicleta",
    "bicicleta": "La bicicleta",
    "dron": "El dron",
}


def _numero(valor):
    """3.0 -> "3", 3.5 -> "3.5" para los mensajes."""
    return f"{valor:g}"


class Regla:
    """Interfaz común de las reglas.

    Cada regla implementa `evaluar(envio, medio)`, que devuelve (cumple, detalle): el detalle
    explica el resultado en los dos casos, para mostrar los pasos de la recomendación.
    """

    codigo = ""
    nombre = ""

    def evaluar(self, envio, medio):
        """(True, explicación) si `medio` pasa esta regla; (False, motivo) si la descarta."""
        raise NotImplementedError

    def descarta(self, envio, medio):
        """Motivo (texto) si `medio` no puede hacer `envio`; None si esta regla lo permite."""
        cumple, detalle = self.evaluar(envio, medio)
        return None if cumple else detalle


class ReglaPesoMaximo(Regla):
    codigo = "R1"
    nombre = "Peso máximo"

    def evaluar(self, envio, medio):
        limite = PESO_MAX_KG[medio]
        if envio.peso_kg > limite:
            return False, (f"{CON_ARTICULO[medio]} no lleva más de {_numero(limite)} kg "
                           f"(el paquete pesa {_numero(envio.peso_kg)} kg)")
        return True, (f"El paquete pesa {_numero(envio.peso_kg)} kg y el límite es "
                      f"{_numero(limite)} kg")


class ReglaDistanciaMaxima(Regla):
    codigo = "R2"
    nombre = "Distancia máxima"

    def evaluar(self, envio, medio):
        limite = DISTANCIA_MAX_KM[medio]
        if envio.distancia_km > limite:
            return False, (f"{CON_ARTICULO[medio]} no recorre más de {_numero(limite)} km "
                           f"(el envío es de {_numero(envio.distancia_km)} km)")
        return True, (f"El envío es de {_numero(envio.distancia_km)} km y el límite es "
                      f"{_numero(limite)} km")


class ReglaTamanoPaquete(Regla):
    codigo = "R3"
    nombre = "Tamaño del paquete"

    def evaluar(self, envio, medio):
        limite = LADO_MAX_CM[medio]
        if envio.lado_max_cm > limite:
            return False, (f"{CON_ARTICULO[medio]} no lleva paquetes con un lado de más de "
                           f"{_numero(limite)} cm "
                           f"(el lado más largo mide {_numero(envio.lado_max_cm)} cm)")
        return True, (f"El lado más largo mide {_numero(envio.lado_max_cm)} cm y el límite es "
                      f"{_numero(limite)} cm")


class ReglaUrgencia(Regla):
    codigo = "R4"
    nombre = "Urgencia"

    def evaluar(self, envio, medio):
        if medio != "bicicleta":
            return True, "Solo aplica a la bicicleta"
        if not envio.urgente:
            return True, "El envío no es urgente"
        if envio.distancia_km > DISTANCIA_URGENTE_BICICLETA_KM:
            return False, (f"Un envío urgente de más de "
                           f"{_numero(DISTANCIA_URGENTE_BICICLETA_KM)} km no va en bicicleta")
        return True, (f"Es urgente, pero son {_numero(envio.distancia_km)} km (máximo "
                      f"{_numero(DISTANCIA_URGENTE_BICICLETA_KM)} km en bicicleta)")


# Orden en que se aplican. Para cada medio gana la primera regla que lo descarta.
REGLAS = (ReglaPesoMaximo(), ReglaDistanciaMaxima(), ReglaTamanoPaquete(), ReglaUrgencia())


def primera_regla_que_descarta(envio, medio, reglas=REGLAS):
    """Devuelve (regla, motivo) de la primera regla que descarta el medio, o (None, None)."""
    for regla in reglas:
        motivo = regla.descarta(envio, medio)
        if motivo:
            return regla, motivo
    return None, None


def evaluar_todas(envio, medio, reglas=REGLAS):
    """Resultado de cada regla para `medio`, en orden: [{codigo, nombre, cumple, detalle}]."""
    resultados = []
    for regla in reglas:
        cumple, detalle = regla.evaluar(envio, medio)
        resultados.append({
            "codigo": regla.codigo,
            "nombre": regla.nombre,
            "cumple": cumple,
            "detalle": detalle,
        })
    return resultados
