import json
import tempfile
from pathlib import Path
from unittest import mock, skipUnless

import joblib
import numpy as np
from django.test import SimpleTestCase
from sklearn.tree import DecisionTreeClassifier

from . import modelo
from .modelo import ModeloRecomendador, Prediccion
from .recomendador import FEATURES, RecomendadorConReglas
from .reglas import (ReglaDistanciaMaxima, ReglaPesoMaximo, ReglaTamanoPaquete,
                     ReglaUrgencia)
from .validacion import Envio

URL = "/api/recomendar/"


class ArbolFijo:
    """Sustituye al árbol entrenado: siempre da las mismas probabilidades ANTES de las reglas.

    Las reglas las sigue aplicando el RecomendadorConReglas real, que es lo que se prueba.
    """

    def __init__(self, probabilidades):
        self.classes_ = np.array(list(probabilidades))
        self._fila = np.array(list(probabilidades.values()), dtype=float)

    def predict_proba(self, X):
        return np.tile(self._fila, (len(X), 1))

    def get_depth(self):
        return 3

    def get_n_leaves(self):
        return 5


def modelo_con_arbol(probabilidades):
    recomendador = RecomendadorConReglas()
    recomendador.arbol_ = ArbolFijo(probabilidades)
    recomendador.classes_ = recomendador.arbol_.classes_
    return ModeloRecomendador(recomendador, FEATURES)


class ModeloRoto:
    def prediccion(self, envio):
        raise RuntimeError("falla interna")


class ModeloSinReglas:
    """Un modelo que, por error, no aplica las reglas: da 100 % al dron."""

    def prediccion(self, envio):
        return Prediccion({"dron": 1.0, "motocicleta": 0.0, "bicicleta": 0.0,
                           "camioneta": 0.0})


def cuerpo(peso=3.5, distancia=6.0, urgente=False, largo=30, ancho=20, alto=15):
    return {
        "peso_kg": peso,
        "distancia_km": distancia,
        "urgente": urgente,
        "dimensiones_cm": {"largo": largo, "ancho": ancho, "alto": alto},
    }


class ConModeloDePrueba(SimpleTestCase):
    """Cambia el modelo cargado por uno con árbol fijo y lo restaura al terminar."""

    probabilidades = None

    def setUp(self):
        prueba = modelo_con_arbol(self.probabilidades) if self.probabilidades else None
        anterior = modelo.usar(prueba)
        self.addCleanup(modelo.usar, anterior)

    def post(self, datos, crudo=None):
        return self.client.post(
            URL, data=crudo if crudo is not None else json.dumps(datos),
            content_type="application/json",
        )


class HealthTests(SimpleTestCase):
    def test_health_responde_200_con_json_acordado(self):
        respuesta = self.client.get("/api/recomendar/health/")

        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta["Content-Type"], "application/json; charset=utf-8")
        self.assertEqual(respuesta.json(), {"servicio": "recomendar", "ok": True})


class TodosAptosMenosUnoTests(ConModeloDePrueba):
    probabilidades = {"dron": 0.7, "motocicleta": 0.2, "bicicleta": 0.06, "camioneta": 0.04}

    def test_el_porcentaje_ya_excluye_al_medio_que_descarta_una_regla(self):
        # 1 kg, 5 km, urgente, 20 cm: R4 descarta la bicicleta; su 6 % se reparte.
        respuesta = self.post(cuerpo(peso=1, distancia=5, urgente=True, largo=20, ancho=15,
                                     alto=10))

        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta["Content-Type"], "application/json; charset=utf-8")
        datos = respuesta.json()
        self.assertEqual(datos["medio_final"], "dron")
        self.assertEqual(datos["confianza"], 0.7447)  # 0.70 / 0.94
        self.assertEqual(datos["alternativas"], [
            {"medio": "motocicleta", "confianza": 0.2128},
            {"medio": "camioneta", "confianza": 0.0426},
        ])
        bici = next(r for r in datos["ranking"] if r["medio"] == "bicicleta")
        self.assertEqual(bici["confianza"], 0.0)
        self.assertEqual(bici["descartado_por"]["codigo"], "R4")
        self.assertAlmostEqual(sum(r["confianza"] for r in datos["ranking"]), 1.0, places=3)

    def test_respuesta_trae_todos_los_campos_del_contrato(self):
        datos = self.post(cuerpo(peso=1, distancia=5, urgente=True, largo=20)).json()
        self.assertEqual(set(datos), {"medio_modelo", "confianza", "medio_final",
                                      "confianza_final", "corregido_por_reglas", "motivo",
                                      "alternativas", "ranking", "pasos"})

    def test_campos_de_compatibilidad(self):
        # Ya no hay corrección después del modelo: medio_modelo es el final.
        datos = self.post(cuerpo(peso=1, distancia=5, urgente=True, largo=20)).json()
        self.assertEqual(datos["medio_modelo"], datos["medio_final"])
        self.assertIs(datos["corregido_por_reglas"], False)
        self.assertEqual(datos["confianza"], datos["confianza_final"])

    def test_el_modelo_no_se_vuelve_a_leer_en_la_peticion(self):
        with mock.patch("recomendar.modelo.joblib.load") as carga:
            self.post(cuerpo(peso=1, distancia=5, urgente=True, largo=20))
            self.post(cuerpo(peso=1, distancia=5, urgente=True, largo=20))
        carga.assert_not_called()


class ReglasEnLosPorcentajesTests(ConModeloDePrueba):
    # El árbol preferiría el dron con 62 %, pero el paquete pesa 3.5 kg (R1).
    probabilidades = {"dron": 0.62, "motocicleta": 0.25, "bicicleta": 0.08, "camioneta": 0.05}

    def test_el_medio_descartado_queda_en_cero_y_nunca_se_propone(self):
        respuesta = self.post(cuerpo(peso=3.5, distancia=6.0, urgente=False))

        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertEqual(datos["medio_final"], "motocicleta")
        self.assertEqual(datos["medio_modelo"], "motocicleta")
        self.assertIs(datos["corregido_por_reglas"], False)
        self.assertEqual(datos["confianza"], 0.6579)  # 0.25 / 0.38
        self.assertIn("dron (R1. Peso máximo)", datos["motivo"])
        self.assertEqual(datos["alternativas"], [
            {"medio": "bicicleta", "confianza": 0.2105},
            {"medio": "camioneta", "confianza": 0.1316},
        ])

    def test_ranking_pone_al_final_los_medios_en_cero(self):
        datos = self.post(cuerpo(peso=3.5, distancia=6.0, urgente=False)).json()

        ranking = datos["ranking"]
        self.assertEqual([r["medio"] for r in ranking],
                         ["motocicleta", "bicicleta", "camioneta", "dron"])
        self.assertEqual([r["posicion"] for r in ranking], [1, 2, 3, 4])
        moto, bici, camioneta, dron = ranking
        self.assertIs(dron["apto"], False)
        self.assertEqual(dron["confianza"], 0.0)
        self.assertEqual(dron["descartado_por"]["codigo"], "R1")
        self.assertIn("2 kg", dron["descartado_por"]["motivo"])
        self.assertIs(moto["elegido"], True)
        self.assertIsNone(moto["descartado_por"])
        self.assertEqual([r["elegido"] for r in ranking], [True, False, False, False])
        self.assertEqual([e["codigo"] for e in bici["reglas"]], ["R1", "R2", "R3", "R4"])
        self.assertTrue(all(e["cumple"] for e in camioneta["reglas"]))
        self.assertEqual(datos["confianza_final"], 0.6579)

    def test_pasos_explican_que_las_reglas_estan_dentro(self):
        datos = self.post(cuerpo(peso=3.5, distancia=6.0, urgente=False)).json()

        pasos = datos["pasos"]
        self.assertEqual([p["numero"] for p in pasos], list(range(1, len(pasos) + 1)))
        self.assertEqual([p["tipo"] for p in pasos[:3]], ["entrada", "reglas", "modelo"])
        self.assertIn("3.5 kg", pasos[0]["detalle"])
        self.assertIn("parte del recomendador", pasos[1]["detalle"])
        self.assertIn("dron 0.0 %", pasos[2]["detalle"])
        self.assertIn("motocicleta 65.8 %", pasos[2]["detalle"])
        evaluaciones = [p for p in pasos if p["tipo"] == "evaluacion"]
        self.assertEqual(len(evaluaciones), 4)
        self.assertIn("No cumple R1", evaluaciones[-1]["detalle"])
        self.assertEqual(pasos[-1]["tipo"], "decision")
        self.assertIn("motocicleta", pasos[-1]["detalle"])

    def test_regla_de_tamano_tambien_deja_al_dron_en_cero(self):
        # 1 kg y 3 km, pero 45 cm de lado: R3 descarta el dron.
        datos = self.post(cuerpo(peso=1, distancia=3, largo=45, ancho=10, alto=10)).json()
        self.assertEqual(datos["medio_final"], "motocicleta")
        dron = next(r for r in datos["ranking"] if r["medio"] == "dron")
        self.assertEqual(dron["confianza"], 0.0)
        self.assertEqual(dron["descartado_por"]["codigo"], "R3")

    def test_sin_medio_apto_responde_400(self):
        respuesta = self.post(cuerpo(peso=2000, distancia=6))

        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta.json()["error"], "sin_medio_apto")


class RepartoUniformeTests(ConModeloDePrueba):
    # El árbol solo le da probabilidad al dron, que con 5 kg no es apto.
    probabilidades = {"dron": 1.0, "motocicleta": 0.0, "bicicleta": 0.0, "camioneta": 0.0}

    def test_si_ningun_apto_tiene_probabilidad_se_reparte_entre_los_aptos(self):
        datos = self.post(cuerpo(peso=5, distancia=4, urgente=False)).json()

        confianzas = {r["medio"]: r["confianza"] for r in datos["ranking"]}
        self.assertEqual(confianzas["dron"], 0.0)
        self.assertEqual(confianzas["motocicleta"], confianzas["bicicleta"])
        self.assertEqual(confianzas["camioneta"], confianzas["bicicleta"])
        self.assertEqual(datos["medio_final"], "camioneta")  # empate: orden de MEDIOS
        self.assertIn("partes iguales", datos["pasos"][-1]["detalle"])


class ModeloQueNoAplicaReglasTests(SimpleTestCase):
    def test_un_modelo_que_ignora_las_reglas_responde_503(self):
        anterior = modelo.usar(ModeloSinReglas())
        self.addCleanup(modelo.usar, anterior)
        respuesta = self.client.post(URL, data=json.dumps(cuerpo(peso=5)),
                                     content_type="application/json")

        self.assertEqual(respuesta.status_code, 503)
        self.assertEqual(respuesta.json()["error"], "modelo_no_disponible")


class DatosInvalidosTests(ConModeloDePrueba):
    probabilidades = {"dron": 0.62, "motocicleta": 0.25, "bicicleta": 0.08, "camioneta": 0.05}

    def assertDatosInvalidos(self, respuesta):
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta["Content-Type"], "application/json; charset=utf-8")
        self.assertEqual(respuesta.json()["error"], "datos_invalidos")
        self.assertTrue(respuesta.json()["detalle"])

    def test_faltan_campos(self):
        for campo in ("peso_kg", "distancia_km", "urgente", "dimensiones_cm"):
            with self.subTest(campo=campo):
                datos = cuerpo()
                del datos[campo]
                self.assertDatosInvalidos(self.post(datos))

    def test_falta_una_medida(self):
        datos = cuerpo()
        del datos["dimensiones_cm"]["alto"]
        self.assertDatosInvalidos(self.post(datos))

    def test_valores_invalidos(self):
        casos = {
            "peso negativo": cuerpo(peso=-1),
            "peso cero": cuerpo(peso=0),
            "peso como texto": cuerpo(peso="3"),
            "peso booleano": cuerpo(peso=True),
            "distancia nula": {**cuerpo(), "distancia_km": None},
            "urgente como texto": cuerpo(urgente="si"),
            "urgente como número": cuerpo(urgente=1),
            "medida negativa": cuerpo(alto=-5),
            "dimensiones como lista": {**cuerpo(), "dimensiones_cm": [30, 20, 15]},
        }
        for nombre, datos in casos.items():
            with self.subTest(nombre):
                self.assertDatosInvalidos(self.post(datos))

    def test_cuerpo_que_no_es_json(self):
        self.assertDatosInvalidos(self.post(None, crudo="esto no es json"))

    def test_cuerpo_que_no_es_objeto(self):
        self.assertDatosInvalidos(self.post(None, crudo="[1, 2, 3]"))


class ModeloNoDisponibleTests(ConModeloDePrueba):
    probabilidades = None

    def test_sin_modelo_responde_503_modelo_no_disponible(self):
        respuesta = self.post(cuerpo())

        self.assertEqual(respuesta.status_code, 503)
        self.assertEqual(respuesta.json()["error"], "modelo_no_disponible")

    def test_archivo_inexistente_deja_el_servicio_en_503(self):
        with tempfile.TemporaryDirectory() as carpeta:
            self.assertFalse(modelo.cargar(Path(carpeta) / "no-existe.joblib"))
        respuesta = self.post(cuerpo())

        self.assertEqual(respuesta.status_code, 503)
        self.assertEqual(respuesta.json()["error"], "modelo_no_disponible")
        self.assertIn("no-existe.joblib", respuesta.json()["detalle"])

    def test_archivo_danado_deja_el_servicio_en_503(self):
        with tempfile.TemporaryDirectory() as carpeta:
            ruta = Path(carpeta) / "danado.joblib"
            ruta.write_bytes(b"no es un modelo")
            self.assertFalse(modelo.cargar(ruta))
        self.assertEqual(self.post(cuerpo()).status_code, 503)

    def test_joblib_viejo_sin_reglas_integradas_deja_el_servicio_en_503(self):
        arbol = DecisionTreeClassifier().fit([[1, 1, 0, 1, 1, 1], [9, 9, 1, 9, 9, 9]],
                                             ["dron", "camioneta"])
        with tempfile.TemporaryDirectory() as carpeta:
            ruta = Path(carpeta) / "viejo.joblib"
            joblib.dump({"modelo": arbol, "features": FEATURES}, ruta)
            self.assertFalse(modelo.cargar(ruta))
        respuesta = self.post(cuerpo())

        self.assertEqual(respuesta.status_code, 503)
        self.assertIn("no integra las reglas", respuesta.json()["detalle"])

    def test_falla_al_predecir_responde_503(self):
        modelo.usar(ModeloRoto())
        respuesta = self.post(cuerpo())

        self.assertEqual(respuesta.status_code, 503)
        self.assertEqual(respuesta.json()["error"], "modelo_no_disponible")

    def test_datos_invalidos_se_revisan_antes_que_el_modelo(self):
        self.assertEqual(self.post(cuerpo(peso=-1)).status_code, 400)


class RutasTests(SimpleTestCase):
    def test_get_en_la_ruta_de_recomendar_responde_404_json(self):
        respuesta = self.client.get(URL)
        self.assertEqual(respuesta.status_code, 404)
        self.assertEqual(respuesta.json()["error"], "ruta_no_encontrada")

    def test_ruta_inexistente_responde_404_json(self):
        respuesta = self.client.get("/api/recomendar/no-existe/")
        self.assertEqual(respuesta.status_code, 404)
        self.assertEqual(respuesta.json()["error"], "ruta_no_encontrada")


class ReglasEvaluarTests(SimpleTestCase):
    def test_evaluar_explica_tambien_cuando_cumple(self):
        envio = Envio(1.0, 2.0, False, 20.0, 10.0, 10.0)
        cumple, detalle = ReglaPesoMaximo().evaluar(envio, "dron")
        self.assertIs(cumple, True)
        self.assertIn("1 kg", detalle)
        cumple, detalle = ReglaUrgencia().evaluar(envio, "dron")
        self.assertIs(cumple, True)
        self.assertIn("bicicleta", detalle)


class ReglasTests(SimpleTestCase):
    """Cada estrategia por separado, con la misma interfaz `descarta(envio, medio)`."""

    def envio(self, peso=1.0, distancia=2.0, urgente=False, largo=20.0):
        return Envio(peso, distancia, urgente, largo, 10.0, 10.0)

    def test_peso_maximo(self):
        regla = ReglaPesoMaximo()
        self.assertIsNone(regla.descarta(self.envio(peso=2.0), "dron"))
        self.assertIn("2 kg", regla.descarta(self.envio(peso=2.1), "dron"))
        self.assertIsNone(regla.descarta(self.envio(peso=2.1), "motocicleta"))

    def test_distancia_maxima(self):
        regla = ReglaDistanciaMaxima()
        self.assertIsNone(regla.descarta(self.envio(distancia=8), "bicicleta"))
        self.assertIn("8 km", regla.descarta(self.envio(distancia=8.5), "bicicleta"))

    def test_tamano_del_paquete(self):
        regla = ReglaTamanoPaquete()
        self.assertIsNone(regla.descarta(self.envio(largo=40), "dron"))
        self.assertIn("40 cm", regla.descarta(self.envio(largo=41), "dron"))

    def test_urgencia(self):
        regla = ReglaUrgencia()
        self.assertIsNone(regla.descarta(self.envio(urgente=True, distancia=3), "bicicleta"))
        self.assertIsNotNone(regla.descarta(self.envio(urgente=True, distancia=4), "bicicleta"))
        self.assertIsNone(regla.descarta(self.envio(urgente=False, distancia=4), "bicicleta"))
        self.assertIsNone(regla.descarta(self.envio(urgente=True, distancia=4), "motocicleta"))


@skipUnless(modelo.ruta_configurada().exists(), "No hay modelos/recomendador.joblib")
class ModeloRealTests(SimpleTestCase):
    """Con el .joblib real, si existe en esta copia del repositorio."""

    def setUp(self):
        anterior = modelo.obtener()
        self.addCleanup(modelo.usar, anterior)
        self.assertTrue(modelo.cargar())

    def test_modelo_real_responde_con_el_contrato(self):
        respuesta = self.client.post(URL, data=json.dumps(cuerpo()),
                                     content_type="application/json")
        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertIn(datos["medio_final"], ("camioneta", "motocicleta", "bicicleta", "dron"))
        self.assertGreaterEqual(datos["confianza"], 0)
        self.assertLessEqual(datos["confianza"], 1)

    def test_modelo_real_deja_en_cero_lo_que_las_reglas_descartan(self):
        # 5 kg, 4 km, urgente: R1 descarta el dron y R4 la bicicleta.
        respuesta = self.client.post(URL, data=json.dumps(cuerpo(peso=5, distancia=4,
                                                                 urgente=True)),
                                     content_type="application/json")
        datos = respuesta.json()
        confianzas = {r["medio"]: r["confianza"] for r in datos["ranking"]}
        self.assertEqual(confianzas["dron"], 0.0)
        self.assertEqual(confianzas["bicicleta"], 0.0)
        self.assertIn(datos["medio_final"], ("motocicleta", "camioneta"))
