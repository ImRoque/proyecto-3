"""Decide el medio final a partir de las probabilidades del modelo y las reglas de negocio.

docs/api.md, "Cómo se decide el medio_final":
1. Si el medio del modelo cumple todas las reglas, es el final (corregido_por_reglas false).
2. Si no, el final es el medio apto con mayor probabilidad del modelo (corregido true).
3. Si ningún medio es apto, error 400 sin_medio_apto.

Además de la decisión, la respuesta trae:
- `ranking`: los cuatro medios en el orden del modelo, con su probabilidad, si quedaron aptos
  y, si no, qué regla los descartó y por qué;
- `pasos`: la explicación, paso por paso, de cómo se llegó al medio final.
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
        # Gana la primera regla que lo descarta, en el orden de REGLAS.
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


def _armar_pasos(envio, ranking, medio_final, corregido, descripcion_modelo, reglas):
    medio_modelo = ranking[0]["medio"]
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
            "titulo": "Predicción del modelo",
            "tipo": "modelo",
            "detalle": (
                f"El {descripcion_modelo} calculó la probabilidad de cada medio: "
                + ", ".join(f"{p['medio']} {_porcentaje(p['confianza'])}" for p in ranking)
                + f". Su primera opción es {medio_modelo}."
            ),
        },
        {
            "titulo": "Reglas de negocio",
            "tipo": "reglas",
            "detalle": (
                "Cada medio se revisa, en el orden del modelo, contra las reglas "
                + ", ".join(f"{r.codigo} ({r.nombre})" for r in reglas)
                + ". Un medio queda descartado con la primera regla que no cumple."
            ),
        },
    ]
    for item in ranking:
        if item["apto"]:
            detalle = f"Cumple las {len(item['reglas'])} reglas: es apto."
        else:
            regla = item["descartado_por"]
            detalle = f"Descartado por {regla['codigo']} ({regla['nombre']}): {regla['motivo']}."
        pasos.append({
            "titulo": f"{item['posicion']}. {item['medio'].capitalize()} "
                      f"({_porcentaje(item['confianza'])})",
            "tipo": "evaluacion",
            "medio": item["medio"],
            "apto": item["apto"],
            "detalle": detalle,
        })

    if corregido:
        decision = (f"El modelo propuso {medio_modelo}, pero las reglas lo descartaron. Se eligió "
                    f"{medio_final}, el medio apto con mayor probabilidad.")
    else:
        decision = f"El modelo propuso {medio_modelo} y cumple todas las reglas: es el elegido."
    pasos.append({"titulo": "Decisión final", "tipo": "decision", "detalle": decision})

    for numero, paso in enumerate(pasos, 1):
        paso["numero"] = numero
    return pasos


def recomendar(envio, probabilidades, reglas=REGLAS, descripcion_modelo="modelo"):
    """Arma la respuesta del contrato. `probabilidades` es {medio: probabilidad}."""
    ranking = _armar_ranking(envio, probabilidades, reglas)
    medio_modelo = ranking[0]["medio"]
    aptos = [item for item in ranking if item["apto"]]

    if not aptos:
        raise ErrorApi(
            "sin_medio_apto",
            "Ningún medio cumple las reglas de negocio: "
            + "; ".join(item["descartado_por"]["motivo"] for item in ranking),
            400,
        )

    medio_final = aptos[0]["medio"]
    aptos[0]["elegido"] = True
    corregido = medio_final != medio_modelo
    if corregido:
        regla = ranking[0]["descartado_por"]
        motivo = (f"{regla['motivo']} [{regla['codigo']}. {regla['nombre']}]; "
                  f"se eligió {medio_final}, el siguiente medio apto según el modelo.")
    else:
        motivo = f"El modelo propuso {medio_modelo} y cumple todas las reglas de negocio."

    return {
        "medio_modelo": medio_modelo,
        "confianza": ranking[0]["confianza"],
        "medio_final": medio_final,
        "confianza_final": aptos[0]["confianza"],
        "corregido_por_reglas": corregido,
        "motivo": motivo,
        "alternativas": [
            {"medio": item["medio"], "confianza": item["confianza"]} for item in aptos[1:]
        ],
        "ranking": ranking,
        "pasos": _armar_pasos(envio, ranking, medio_final, corregido, descripcion_modelo, reglas),
    }
