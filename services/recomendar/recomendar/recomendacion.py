"""Arma la respuesta de la recomendación a partir de lo que calculó el recomendador.

La decisión NO se toma aquí: el RecomendadorConReglas (recomendador.py) ya calculó los
porcentajes con las reglas de negocio incluidas, así que los medios que una regla descarta
llegan con probabilidad 0. Este módulo solo:

- ordena los medios por probabilidad y elige el primero;
- explica, con las mismas reglas, por qué cada medio quedó apto o en 0 % (`ranking`);
- describe el cálculo paso a paso (`pasos`).

`medio_modelo` y `corregido_por_reglas` se mantienen por compatibilidad con los clientes:
como las reglas son parte del modelo, ya no hay corrección posterior, así que `medio_modelo`
es siempre igual a `medio_final` y `corregido_por_reglas` es siempre `false`.
"""
from .errores import ErrorApi
from .reglas import MEDIOS, REGLAS, evaluar_todas

DECIMALES_CONFIANZA = 4


def _porcentaje(valor):
    return f"{valor * 100:.1f} %"


def _numero(valor):
    return f"{valor:g}"


def _si_no(valor):
    return "sí" if valor else "no"


def _armar_ranking(envio, probabilidades, reglas):
    """Medios ordenados por probabilidad (mayor primero; a igual probabilidad, el orden de
    MEDIOS), cada uno con el resultado de todas las reglas."""
    ordenados = sorted(MEDIOS, key=lambda m: (-probabilidades.get(m, 0.0), MEDIOS.index(m)))
    ranking = []
    for posicion, medio in enumerate(ordenados, 1):
        evaluaciones = evaluar_todas(envio, medio, reglas)
        # La regla que se muestra es la primera que lo descarta, en el orden de REGLAS.
        primera = next((e for e in evaluaciones if not e["cumple"]), None)
        ranking.append({
            "posicion": posicion,
            "medio": medio,
            "confianza": round(probabilidades.get(medio, 0.0), DECIMALES_CONFIANZA),
            "apto": primera is None,
            "elegido": False,
            "descartado_por": None if primera is None else {
                "codigo": primera["codigo"],
                "nombre": primera["nombre"],
                "motivo": primera["detalle"],
            },
            "reglas": evaluaciones,
        })
    return ranking


def _lista_descartados(ranking):
    return ", ".join(
        f"{item['medio']} ({item['descartado_por']['codigo']}. "
        f"{item['descartado_por']['nombre']})"
        for item in ranking if not item["apto"]
    )


def _armar_pasos(envio, ranking, medio_final, reparto_uniforme, descripcion_modelo, reglas):
    codigos = ", ".join(f"{r.codigo} ({r.nombre})" for r in reglas)
    pasos = [
        {
            "titulo": "Datos del paquete",
            "tipo": "entrada",
            "detalle": (
                f"Peso {_numero(envio.peso_kg)} kg, distancia {_numero(envio.distancia_km)} km, "
                f"medidas {_numero(envio.largo_cm)} × {_numero(envio.ancho_cm)} × "
                f"{_numero(envio.alto_cm)} cm (lado más largo {_numero(envio.lado_max_cm)} cm), "
                f"urgente: {_si_no(envio.urgente)}."
            ),
        },
        {
            "titulo": "Reglas de negocio",
            "tipo": "reglas",
            "detalle": (
                f"Las reglas {codigos} son parte del recomendador: para cada medio calcula si "
                "es apto y le pasa ese resultado al modelo junto con los datos del paquete. "
                "Un medio que no cumple alguna regla recibe 0 %."
            ),
        },
        {
            "titulo": "Probabilidades del recomendador",
            "tipo": "modelo",
            "detalle": (
                f"El {descripcion_modelo} calculó la probabilidad de cada medio con las reglas "
                "incluidas: "
                + ", ".join(f"{p['medio']} {_porcentaje(p['confianza'])}" for p in ranking)
                + "."
            ),
        },
    ]
    for item in ranking:
        if item["apto"]:
            detalle = f"Cumple las {len(item['reglas'])} reglas: es apto."
        else:
            regla = item["descartado_por"]
            detalle = (f"No cumple {regla['codigo']} ({regla['nombre']}): {regla['motivo']}. "
                       "Por eso su probabilidad es 0 %.")
        pasos.append({
            "titulo": f"{item['posicion']}. {item['medio'].capitalize()} "
                      f"({_porcentaje(item['confianza'])})",
            "tipo": "evaluacion",
            "medio": item["medio"],
            "apto": item["apto"],
            "detalle": detalle,
        })

    decision = f"Se elige {medio_final}, el medio con mayor probabilidad."
    if reparto_uniforme:
        decision += (" El modelo no le dio probabilidad a ningún medio apto, así que se "
                     "repartió en partes iguales entre los aptos.")
    pasos.append({"titulo": "Decisión final", "tipo": "decision", "detalle": decision})

    for numero, paso in enumerate(pasos, 1):
        paso["numero"] = numero
    return pasos


def recomendar(envio, prediccion, reglas=REGLAS, descripcion_modelo="recomendador"):
    """Arma la respuesta del contrato a partir de la Prediccion del recomendador."""
    ranking = _armar_ranking(envio, prediccion.probabilidades, reglas)
    aptos = [item for item in ranking if item["apto"]]

    if not aptos:
        raise ErrorApi(
            "sin_medio_apto",
            "Ningún medio cumple las reglas de negocio: "
            + "; ".join(item["descartado_por"]["motivo"] for item in ranking),
            400,
        )
    # Las reglas viven dentro del modelo: un medio no apto con probabilidad mayor que 0
    # significaría que el modelo cargado no las está aplicando.
    if any(item["confianza"] > 0 for item in ranking if not item["apto"]):
        raise RuntimeError("El modelo dio probabilidad a un medio que no cumple las reglas")

    elegido = ranking[0]
    elegido["elegido"] = True
    medio_final = elegido["medio"]

    motivo = (f"{medio_final.capitalize()} tiene la mayor probabilidad "
              f"({_porcentaje(elegido['confianza'])}); el recomendador calcula los porcentajes "
              "con las reglas de negocio incluidas.")
    descartados = _lista_descartados(ranking)
    if descartados:
        motivo += f" Quedaron en 0 % por no cumplir las reglas: {descartados}."

    return {
        # Se mantienen por compatibilidad: ya no hay una corrección posterior al modelo.
        "medio_modelo": medio_final,
        "confianza": elegido["confianza"],
        "medio_final": medio_final,
        "confianza_final": elegido["confianza"],
        "corregido_por_reglas": False,
        "motivo": motivo,
        "alternativas": [
            {"medio": item["medio"], "confianza": item["confianza"]} for item in aptos[1:]
        ],
        "ranking": ranking,
        "pasos": _armar_pasos(envio, ranking, medio_final, prediccion.reparto_uniforme,
                              descripcion_modelo, reglas),
    }
